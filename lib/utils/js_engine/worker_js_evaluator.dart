/// worker isolate JS 求值 + 跨 isolate 桥转发。
///
/// ## 为什么需要它
///
/// 上游 `java.webView` 用 `runBlocking` 阻塞 Rhino 线程、让 UI 线程的
/// WebView 渲染，书源**单次同步调用**就拿到渲染后 HTML。本端 QuickJS 与
/// Flutter WebView 原本都在主 isolate，JS 一阻塞就把 WebView 的事件循环
/// 一起冻住（自锁）；`WebViewPrerender` 只能覆盖脚本里的字面量 URL，
/// 动态拼出来的地址、纯同步 `evalJS` 路径仍然拿不到渲染结果。
///
/// 这里把 JS 求值整体放进 worker isolate，并把 `JsBridge` 的整套桥回调
/// 转发回主 isolate：
///
/// ```text
/// worker isolate                      主 isolate
///   JS 求值 ── sendMessage ──────────▶ 桥回调（可 await WebView / 数据库）
///   FFI 回调阻塞在共享内存门闩上  ◀──── 写回结果
///   JS 继续，同步拿到返回值
/// ```
///
/// 对应上游「JS 线程阻塞、UI 线程自由」的语义：worker 阻塞时主 isolate
/// 的事件循环完全可用，因此动态 URL 的 `java.webView` 也能在**同一次**
/// 同步调用里拿到真实渲染 HTML。
///
/// ## 为什么 `JsBridge` 几乎不用改
///
/// `JsBridge` 在 `_engine` 不是 `JavascriptRuntime` 时走
/// `registerBridge(name, callback)` 降级分支，回调里没有任何 JS 注入副作用。
/// 用 [_BridgeCollector] 收集这张回调表，worker 侧按名字注入同步包装函数，
/// 即可复用那上百个 `java.*` 实现，不需要逐个改写。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io' show Platform;
import 'dart:isolate';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_qjs_next/flutter_qjs.dart';

import '../../helpers/js_bridge.dart';
import '../../helpers/js_extensions.dart';
import '../../helpers/js_packages.dart';
import '../../helpers/js_source_runtime.dart';
import '../../helpers/sync_webview.dart';
import 'isolate_gate.dart';
import 'js_polyfill.dart';

/// 与 `JsEngineManager.createRuntime()` 保持一致的引擎参数。
JavascriptRuntime createWorkerQuickJsRuntime() => getJavascriptRuntime(
  timeout: 60000,
  stackSize: 4 * 1024 * 1024,
  memoryLimit: 0,
  webApis: const JsWebApis.standard(fetch: JsFetchOptions()),
);

class _JsExtensionsWrapper with JsExtensions {
  _JsExtensionsWrapper(dynamic source) {
    this.source = source;
  }
}

/// 只收集桥回调，不注册到任何 JS 引擎。
class _BridgeCollector implements RemoteBridgeCollector {
  final Map<String, Function> bridges = <String, Function>{};
  final Set<String> asyncBridges = <String>{};

  @override
  void registerBridge(String name, dynamic Function(dynamic) callback) {
    bridges[name] = callback;
  }

  @override
  void unregisterBridge(String name) {
    bridges.remove(name);
    asyncBridges.remove(name);
  }

  @override
  void registerAsyncBridge(
    String name,
    Future<dynamic> Function(dynamic) callback,
  ) {
    bridges[name] = callback;
    asyncBridges.add(name);
  }

  /// `JsBridge.registerAllSync()` 不注入 console，但保留一个空实现，
  /// 避免将来注册逻辑变化时抛 NoSuchMethodError。
  JsEvalResult evaluate(String code, {String? sourceUrl}) =>
      JsEvalResult('', null);
}

/// 一次 worker 求值的结果：[value] 是主脚本结果，[postValue] 是附加脚本
/// （如 `JSON.stringify(infoMap)`）的结果，没有附加脚本时为 null。
class WorkerEvalResult {
  final dynamic value;
  final dynamic postValue;

  const WorkerEvalResult(this.value, this.postValue);
}

/// 主 isolate 侧的 worker 求值句柄。
///
/// 每个实例独占一个 worker isolate 与一份 [IsolateGate]，内部 QuickJS 引擎
/// 长驻，可跨多次 [evaluate] 复用 JS 全局状态（对齐 `SharedJsScope` 语义）。
class WorkerJsEvaluator {
  /// 全局回退开关（置 false 立即恢复原来的主 isolate 求值，不重启即可生效）。
  ///
  /// 目前接入的是 `AnalyzeRule.evalJSAsync` 里「含动态 URL 的
  /// `java.webView`」这一条：求值前预渲染覆盖不到它，而 worker 求值能让
  /// JS 线程阻塞、主 isolate 空闲渲染，从而严格等价于上游
  /// `runBlocking + WebView`。其余求值路径仍走主 isolate，避免一次性改动
  /// 所有公开同步 API（见 analyze_rule_tool.dart 的接入注释）。
  static bool enabled = true;

  /// 发现页持久作用域是否走 worker。
  ///
  /// 不再有设置项：按「仅删开关、保持开启」的要求，代码级默认开启。
  /// 置 false 可即时回落到主 isolate 求值（无需重启），用于对比排查。
  static bool exploreEnabled = true;

  /// 批量校验期间禁止失败回落主 isolate：同步 QuickJS 会冻结 UI，
  /// 宁可让当前书源快速失败，也不能拖住整批校验和页面响应。
  static bool avoidMainIsolateFallback = false;

  /// 所有作用域共用**一个** isolate。
  ///
  /// 实测慢机器上 Isolate.spawn + QuickJS 引擎创建要 16~17s，而桥包装/
  /// polyfill/Packages 加起来不到 0.1s。按书源各起一个 isolate 会让
  /// 每次切源都白等十几秒。现在 isolate 只建一次，isolate 内部按
  /// scopeKey 维护多份 QuickJS runtime（各自保留全局状态），切源只是
  /// 在已有 isolate 里新建/切换 runtime，不再付 isolate 建栈成本。
  static Future<WorkerJsEvaluator>? _shared;

  /// 已登记的作用域 key（诊断用；对应的 evaluator 都是同一个 [_shared]）。
  static final Map<String, Future<WorkerJsEvaluator>> _scopes =
      <String, Future<WorkerJsEvaluator>>{};

  /// 已被 LRU 淘汰、但仍在进行求值，等空闲后再销毁的实例。
  static final Set<WorkerJsEvaluator> _pendingDispose = <WorkerJsEvaluator>{};

  /// 启动失败的作用域。短时间内不再重试，避免每次求值都白等一轮启动
  /// 超时（表现为发现页反复长时间转圈）；调用方会回落主 isolate。
  static final Map<String, DateTime> _failedScopes = <String, DateTime>{};

  /// worker 内最多保留多少个 QuickJS runtime。
  ///
  /// 每个 scope 一份 runtime 才能保留书源持久全局状态，但 3923 个书源
  /// 批量校验时若每源都常驻，原生内存会持续增长直到进程被系统杀掉。
  /// 超出后按最近使用顺序淘汰，下次切回时重新注入 prelude/jsLib。
  static const int maxScopes = 8;

  /// 调用方等待 worker 就绪的最长时间（本端启动策略）
  ///
  /// 慢机器上 isolate 建栈 + QuickJS 引擎初始化本身就要几秒（实测 Windows
  /// 上单个 isolate 约 2.5s）。旧行为让第一笔求值白等 15s 再回落，回落
  /// 后的主 isolate 同步 HTTP 又会冻住界面。现在展开发现分类时已提前
  /// 后台预热，这段 grace 只兜底「冷启动后立刻点击」：等 8s 仍没就绪
  /// 才回落，[forScope] 的原始 Future 继续在后台启动，后续求值复用。
  static const Duration startGrace = Duration(seconds: 8);

  /// 在主 isolate 先加载 QuickJS 原生库，再 spawn worker。
  ///
  /// `flutter_qjs_next` 的 `_qjsLib` 是 isolate 级 lazy final；如果第一次
  /// 加载恰好发生在 worker 里，DLL 映射 + 符号校验会算进 worker 的
  /// 建栈时间。这里提前打开一次让 OS 加载器缓存住，后续 worker 直接
  /// 复用（Android/iOS 同名库同理；iOS 静态库本来就在进程里）。
  static void preloadNativeLibrary() {
    try {
      final explicit =
          Platform.environment['FLUTTER_QJS_NEXT_LIBRARY'] ??
          Platform.environment['FLUTTER_QJS_ES2023_LIBRARY'];
      if (explicit != null && explicit.isNotEmpty) {
        DynamicLibrary.open(explicit);
      } else if (Platform.isWindows) {
        DynamicLibrary.open('flutter_qjs_next_plugin.dll');
      } else if (Platform.isAndroid) {
        DynamicLibrary.open('libflutter_qjs_next.so');
      }
      // iOS/macOS：DynamicLibrary.process()，无需额外动作。
    } catch (_) {
      // 加载失败不阻断启动，worker 侧会给出更明确的错误
    }
  }

  /// 应用启动时后台预热唯一的 isolate（不注册业务 scope）。
  ///
  /// 慢机器上 spawn + 引擎创建要 16s 左右；从这里开始预热，用户从启动
  /// 走到发现页的这段时间可以重叠掉大部分成本。后续真实 scope 共用
  /// 同一个 isolate，只是在里面新建一个 runtime（毫秒级）。
  static void prewarm() {
    if (_shared != null) return;
    _shared = create(scopeKey: '__startup_prewarm__');
    unawaited(
      _shared!.then<void>(
        (_) {},
        onError: (Object _) {
          // 预热失败不留残值，让第一次真实求值可以重新尝试
          _shared = null;
        },
      ),
    );
  }

  /// 带启动 grace 的 [forScope]。超时抛 [TimeoutException]，调用方据此回落。
  static Future<WorkerJsEvaluator> forScopeWithGrace(
    String key, {
    dynamic source,
  }) => forScope(key, source: source).timeout(startGrace);

  /// 当前存活的 worker 作用域数（诊断 / 测试用）。
  static int get activeScopeCount => _scopes.length;

  static int _evalCount = 0;

  /// 累计完成的 worker 求值次数（诊断 / 测试用）。
  static int get totalEvalCount => _evalCount;

  static Future<WorkerJsEvaluator> forScope(String key, {dynamic source}) {
    final existing = _scopes[key];
    if (existing != null) return existing;
    final failedAt = _failedScopes[key];
    if (failedAt != null &&
        DateTime.now().difference(failedAt) < const Duration(minutes: 2)) {
      throw StateError('worker 作用域 $key 启动曾失败，直接回落主 isolate');
    }
    // 只建一次 isolate；后面的书源共用它，由 worker 内部按 scopeKey
    // 维护各自的 QuickJS runtime 与全局状态。
    final future = _shared ??= create(source: source, scopeKey: key);
    _scopes[key] = future;
    unawaited(
      future.then<void>(
        (_) => _failedScopes.remove(key),
        onError: (Object error, StackTrace stack) {
          _shared = null;
          _scopes.clear();
          _failedScopes[key] = DateTime.now();
        },
      ),
    );
    return future;
  }

  final IsolateGate _gate;
  final _BridgeCollector _collector;
  Isolate? _isolate;
  bool _closed = false;

  /// 本次求值的一次性结果通道（如 `AnalyzeRule` 的 async IIFE 结果回调）。
  /// 这类通道只需要把参数交回主 isolate，不需要桥回调返回值。
  Map<String, void Function(dynamic)> _channelHandlers =
      const <String, void Function(dynamic)>{};

  /// 正在进行的求值次数。QuickJS 求值 / FFI 桥回调期间不能 kill isolate
  /// 或释放共享槽，否则 native 栈仍会访问已 free 的内存——表现为没有
  /// Dart 异常、也没有崩溃日志的极小概率闪退。
  int _inFlight = 0;

  /// 正在主 isolate 执行的桥回调数。worker 侧桥等待超时后可能先结束求值，
  /// 此时慢桥回调仍持有门闩槽地址；必须等它结束才能释放共享内存。
  int _activeBridges = 0;

  /// 共享内存是否已释放；迟到的桥回调不得再写入。
  bool _gateReleased = false;

  /// 同一 evaluator 的求值队列（worker 串行处理命令）。
  Future<void> _evalQueue = Future.value();

  /// 求值请求编号。命令带 id、reply 回传 id，用于丢弃超时任务的迟到结果，
  /// 避免被下一次求值误消费（单 reply 槽下这是真实存在的串话风险）。
  int _nextRequestId = 0;

  /// 已下发过 setup 的作用域。多个书源共用同一个 isolate，但各有自己的
  /// QuickJS runtime / 全局状态，setup 必须按作用域记，不能全局只发一次。
  final Set<String> _setupSentScopes = <String>{};

  WorkerJsEvaluator._(this._gate, this._collector);

  /// 创建 worker。必须在主 isolate 调用（桥回调要用主 isolate 的服务）。
  static Future<WorkerJsEvaluator> create({
    dynamic source,
    String scopeKey = '',
  }) async {
    final collector = _BridgeCollector();
    final bridge = JsBridge(collector, jsExt: _JsExtensionsWrapper(source));
    bridge.registerAllSync();
    // Rhino 的 Packages.java.* 兼容层是**引擎级全局对象**：主 isolate 由
    // _ensureJsEngine() 注入 JsPackages.jsSource，worker 引擎也必须注入，
    // 否则用到 MessageDigest / Base64 / org.jsoup.Jsoup 的书源 jsLib
    // 会直接报 ReferenceError: 'Packages' is not defined。
    JsPackages.registerTo(bridge);
    // _wrapScriptForSyncResult 会在脚本末尾发一份规范化结果到这个通道。
    // worker 里它是空实现（主返回值已由 evaluate 给出），但通道必须存在，
    // 否则 sendMessage 打到未注册通道会让整段求值失败。
    collector.registerBridge('__legadoSyncOut', (dynamic args) => null);

    final gate = IsolateGate();
    final addresses = gate.addresses;
    final evaluator = WorkerJsEvaluator._(gate, collector);
    final spawnStartedAt = DateTime.now();
    final isolate = await Isolate.spawn(_workerMain, <String, dynamic>{
      'gate': addresses,
      'bridges': collector.bridges.keys.toList(growable: false),
      'polyfillScript': kJsPolyfillSource,
      'packagesScript': JsPackages.jsSource,
      'scopeKey': scopeKey,
      'maxScopes': maxScopes,
    }, errorsAreFatal: false);
    evaluator._isolate = isolate;

    // worker 创建 QuickJS 引擎后写 ready 槽。用**真实墙钟**计时：主
    // isolate 若正被同步桥（例如 pkgSyncAjax 的 HTTP）占住，
    // Future.delayed 的实际间隔会被拉长，按循环次数计时会误判。
    //
    // 这里放宽到 30s：调用方已经通过 [startGrace] 只等 6s 就回落，
    // 后台继续启动不影响当前求值；给慢机器留足时间，避免 15s 直接
    // 判死并在接下来 2 分钟都不再重试。
    final startedAt = spawnStartedAt;
    final deadline = startedAt.add(const Duration(seconds: 30));
    while (!gate.isReady &&
        !gate.isClosed &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    if (!gate.isReady) {
      // 带上墙钟耗时和 ready/closed，便于区分「引擎创建抛异常」与
      // 「isolate 启动太慢被别的 isolate 挤掉 deadline」。
      debugPrint(
        '[WorkerJsEvaluator] 启动失败：耗时 ${DateTime.now().difference(startedAt).inMilliseconds}ms'
        ' ready=${gate.isReady} closed=${gate.isClosed}',
      );
      await evaluator.dispose();
      throw StateError(
        'worker JS isolate 启动失败：ready=${gate.isReady} '
        'closed=${gate.isClosed}（30s 内未就绪）',
      );
    }
    return evaluator;
  }

  /// 在 worker 里求值 [script]，返回 JS 结果。
  ///
  /// [script] 需要自带绑定（`kJavaObjectScript` + 规则变量），与现有
  /// `AnalyzeRule` 拼装的脚本形态一致。
  ///
  /// [setup] 是该 worker 作用域需要先求值一次的脚本（书源 jsLib）。worker
  /// 长驻、全局状态保留，因此只在首次收到时注入。
  ///
  /// [bridgeOverrides] 是主 isolate 当前绑定的实例级桥（`java.getString`
  /// 等，见 `JsBridge.exportCallbacks`）。每次求值前刷新，保证共享作用域
  /// 下换规则、换 content 后桥回调仍指向正确的 AnalyzeRule 实例。
  ///
  /// 主 isolate 在等待期间**让出事件循环**，这是 [SyncWebView] 能做真实
  /// WebView 渲染的前提。
  Future<dynamic> evaluate(
    String script, {
    String? scopeKey,
    String? prelude,
    String? setup,
    Map<String, Function>? bridgeOverrides,
    Map<String, void Function(dynamic)>? channelHandlers,
  }) async {
    final result = await evaluateDetailed(
      script,
      scopeKey: scopeKey,
      prelude: prelude,
      setup: setup,
      bridgeOverrides: bridgeOverrides,
      channelHandlers: channelHandlers,
    );
    return result.value;
  }

  /// 与 [evaluate] 相同，但在主脚本求值完成后额外求值 [postScript]，
  /// 并把它的结果一并返回。
  ///
  /// 发现页的 `infoMap` 是 JS 侧的持久对象，脚本跑完需要再求一次
  /// `JSON.stringify(infoMap)` 才能回写 Dart 缓存（对应上游
  /// `InfoMap.saveNow()`）。这条附加脚本必须在同一个 worker、同一次求值
  /// 之后执行——另起求值会丢掉脚本刚改过的状态。
  Future<WorkerEvalResult> evaluateDetailed(
    String script, {
    String? scopeKey,
    String? prelude,
    String? setup,
    Map<String, Function>? bridgeOverrides,
    Map<String, void Function(dynamic)>? channelHandlers,
    String? postScript,
  }) async {
    final previous = _evalQueue;
    final done = Completer<void>();
    _evalQueue = done.future;
    await previous;
    try {
      return await _evaluateDetailedOnce(
        script,
        scopeKey: scopeKey,
        prelude: prelude,
        setup: setup,
        bridgeOverrides: bridgeOverrides,
        channelHandlers: channelHandlers,
        postScript: postScript,
      );
    } finally {
      done.complete();
    }
  }

  /// 只接收本次请求的 reply；其它请求的 reply（超时任务的迟到结果）丢弃。
  bool _acceptReply(String text, int requestId) {
    Map<dynamic, dynamic> data;
    try {
      data = jsonDecode(text) as Map;
    } catch (_) {
      return true; // 无法解析的旧格式 reply，按兼容处理
    }
    final id = data['requestId'];
    if (id is int) return id == requestId;
    return true; // 旧 worker 不发 id，兼容
  }

  Future<WorkerEvalResult> _evaluateDetailedOnce(
    String script, {
    String? scopeKey,
    String? prelude,
    String? setup,
    Map<String, Function>? bridgeOverrides,
    Map<String, void Function(dynamic)>? channelHandlers,
    String? postScript,
  }) async {
    if (_closed) throw StateError('WorkerJsEvaluator 已关闭');
    if (bridgeOverrides != null) _collector.bridges.addAll(bridgeOverrides);
    _channelHandlers =
        channelHandlers ?? const <String, void Function(dynamic)>{};
    _inFlight++;
    SyncWebView.blockingRenderDepth++;
    try {
      final scope = scopeKey ?? '';
      final sentSetup = _setupSentScopes.contains(scope);
      final setupToSend = sentSetup ? null : setup;
      if (!sentSetup && setup != null && setup.isNotEmpty) {
        _setupSentScopes.add(scope);
      }
      final requestId = ++_nextRequestId;
      _gate.sendCommand(
        jsonEncode(<String, dynamic>{
          'op': 'eval',
          'requestId': requestId,
          'scopeKey': scope,
          'script': script,
          'prelude': prelude,
          'setup': setupToSend,
          'postScript': postScript,
          // 实例级桥（javaGetElements 等）与一次性结果通道都是运行时才注册
          // 到主 isolate 引擎的，worker 需要按名字补装 JS 包装。
          'bridges': <String>{
            ...?bridgeOverrides?.keys,
            ...?channelHandlers?.keys,
          }.toList(growable: false),
        }),
      );
      final reply = await _gate.waitReplyAsync(
        onBridgeRequest: _handleBridge,
        accept: (text) => _acceptReply(text, requestId),
      );
      if (reply == null || reply.isEmpty) {
        // 本请求超时；worker 可能仍在跑，其迟到 reply 会被 _acceptReply 按
        // requestId 不匹配丢弃，不会串到下一次求值。
        throw StateError('worker JS 求值超时');
      }
      final data = jsonDecode(reply) as Map;
      final resetScopes = data['resetScopes'];
      if (resetScopes is List) {
        for (final key in resetScopes) {
          _setupSentScopes.remove(key?.toString());
        }
      }
      if (data['isError'] == true) {
        throw StateError(data['error']?.toString() ?? 'JS 求值失败');
      }
      _evalCount++;
      return WorkerEvalResult(data['value'], data['postValue']);
    } finally {
      // 一次性结果通道只在本次求值有效，清掉避免 3923 次校验后
      // collector / 引擎回调表无限增长。
      final channelNames = channelHandlers?.keys ?? const <String>[];
      for (final name in channelNames) {
        _collector.bridges.remove(name);
        _collector.asyncBridges.remove(name);
      }
      _channelHandlers = const <String, void Function(dynamic)>{};
      SyncWebView.blockingRenderDepth--;
      _inFlight--;
      _scheduleShutdownIfIdle();
    }
  }

  /// 主 isolate 执行 worker 发来的桥调用，并把结果写回门闩。
  ///
  /// `await` 桥回调是关键：异步桥（`java.ajax`）与阻塞渲染的
  /// `syncWebView` 都需要主 isolate 的事件循环才能完成。
  Future<void> _handleBridge(int index) async {
    final raw = _gate.takeBridgeRequest(index);
    if (raw == null || raw.isEmpty) return;
    Map<dynamic, dynamic> request;
    try {
      request = jsonDecode(raw) as Map;
    } catch (_) {
      return;
    }
    final name = request['name']?.toString() ?? '';
    final args = request['args'];
    _activeBridges++;
    var script = '_bridgeResult_$name = null;';
    try {
      // 一次性结果通道：只把参数交回主 isolate，不需要桥回调计算返回值。
      final channel = _channelHandlers[name];
      if (channel != null) {
        try {
          channel(args);
        } catch (_) {}
        script = '_bridgeResult_$name = null;';
      } else {
        try {
          final callback = _collector.bridges[name];
          if (callback == null) throw StateError('未注册的 JS 桥: $name');
          // 桥既有同步实现也有 async 实现，Future.sync 统一包装后再加墙钟超时。
          final result = await Future<dynamic>.sync(() => callback(args))
              .timeout(const Duration(seconds: 60));
          script =
              '_bridgeResult_$name = ${_toJsLiteral(result, forceString: _collector.asyncBridges.contains(name))};';
        } catch (e) {
          script = '_bridgeResult_$name = ${_jsLiteral('ERROR: $e')};';
        }
      }
    } finally {
      // 即使回调抛异常，也必须给 worker 一个确定的失败结果，否则
      // worker 会在 FFI 忙等里耗到墙钟超时，放大 Windows 卡顿。
      if (!_gateReleased) {
        _gate.publishBridgeResult(
          index,
          jsonEncode(<String, dynamic>{'script': script}),
        );
      }
      _activeBridges--;
      _scheduleShutdownIfIdle();
    }
  }

  void _scheduleShutdownIfIdle() {
    if (_inFlight == 0 && _activeBridges == 0 && _pendingDispose.remove(this)) {
      unawaited(_shutdown());
    }
  }

  /// 与 `JsBridge._register` / `_registerAsync` 的序列化规则保持一致：
  /// - 同步桥的 Map/List → JS 对象/数组字面量（书源可直接 `.length` / `[0]`）
  /// - 异步桥的 Map/List → JSON **字符串**（JS 包装层会 `JSON.parse`）
  static String _toJsLiteral(dynamic value, {required bool forceString}) {
    if (value is Map || value is List) {
      final encoded = jsonEncode(value);
      return forceString ? _jsLiteral(encoded) : encoded;
    }
    if (value == null) return 'null';
    if (value is bool) return value ? 'true' : 'false';
    if (value is num) return value.toString();
    return _jsLiteral(value.toString());
  }

  static String _jsLiteral(String value) =>
      "'${value.replaceAll('\\', '\\\\').replaceAll("'", "\\'").replaceAll('\n', '\\n').replaceAll('\r', '\\r')}'";

  Future<void> dispose() async {
    if (_closed) return;
    _closed = true;
    // 求值还在飞：此刻 kill / free 会让 worker 的 native 栈访问已释放的
    // 槽。等 evaluateDetailed 的 finally 把在途计数归零后再真正销毁。
    if (_inFlight > 0 || _activeBridges > 0) {
      _pendingDispose.add(this);
      return;
    }
    await _shutdown();
  }

  /// 真正销毁：先让 worker 自己退出并确认，再释放共享内存。
  Future<void> _shutdown() async {
    if (_gateReleased) return;
    _gate.sendCommand(jsonEncode(<String, dynamic>{'op': 'close'}));
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while ((!_gate.isClosed || _activeBridges > 0) &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    if (!_gate.isClosed || _activeBridges > 0) {
      // worker 没确认退出，或主 isolate 还有桥回调持有槽地址。
      // 只杀 isolate、**不释放共享内存**：泄漏几百字节远好于 native UAF。
      _isolate?.kill(priority: Isolate.immediate);
      return;
    }
    _isolate?.kill(priority: Isolate.immediate);
    _gateReleased = true;
    _gate.dispose();
  }
}

/// worker 侧注入的同步桥包装。
///
/// 结构与 `JsBridge._register` 一致，超时放大到 60s：跨 isolate 的桥调用
/// 可能真的在等一次 WebView 渲染或网络请求。
String _bridgeWrapper(String name) =>
    '''
var _bridgeResult_$name;
var $name = function() {
  var args = Array.prototype.slice.call(arguments);
  _bridgeResult_$name = undefined;
  sendMessage('$name', JSON.stringify(args));
  var t = Date.now();
  while (_bridgeResult_$name === undefined) {
    if (Date.now() - t > 60000) return null;
  }
  return _bridgeResult_$name;
};
''';

/// 把不可 JSON 化的 JS 值退化成字符串。
dynamic _serializable(dynamic value) {
  try {
    jsonEncode(value);
    return value;
  } catch (_) {
    return value?.toString();
  }
}

/// worker isolate 入口（必须是顶层函数）。
void _workerMain(Map<String, dynamic> init) {
  final addresses = (init['gate'] as Map).cast<String, int>();
  final names = (init['bridges'] as List).cast<String>();
  final commandAddress = addresses['command']!;
  final replyAddress = addresses['reply']!;
  final readyAddress = addresses['ready']!;
  final requestsAddress = addresses['requests']!;
  final resultsAddress = addresses['results']!;
  final polyfillScript = init['polyfillScript']?.toString();
  final packagesScript = init['packagesScript']?.toString();
  final firstScope = init['scopeKey'] as String? ?? '';
  final maxScopes = (init['maxScopes'] as int?) ?? 8;

  // 一个 isolate 内按 scopeKey 维护多份 QuickJS runtime：各自保留全局
  // 状态，切换书源不再重新 spawn isolate。最多保留 maxScopes 份，
  // 超出后淘汰最久未使用的 runtime，避免批量校验时原生内存耗尽。
  final runtimes = <String, JavascriptRuntime>{};
  final installedByScope = <String, Set<String>>{};
  final setupDoneByScope = <String, bool>{};
  final preludeDoneByScope = <String, bool>{};
  final usageOrder = <String>[];
  var nextSlot = 0;

  /// 安装一个桥：注册 FFI 通道 + 注入 JS 同步包装。
  void installBridge(String scopeKey, String name, {StringBuffer? batch}) {
    final runtime = runtimes[scopeKey]!;
    final installed = installedByScope[scopeKey]!;
    if (!installed.add(name)) return;
    runtime.onMessage(name, (dynamic args) {
      final index = nextSlot++ % IsolateGate.slotCount;
      String request;
      try {
        request = jsonEncode(<String, dynamic>{
          'name': name,
          'args': _serializable(args),
        });
      } catch (_) {
        request = jsonEncode(<String, dynamic>{
          'name': name,
          'args': <dynamic>[],
        });
      }
      IsolateGate.publishBridgeRequest(
        requestsAddress,
        resultsAddress,
        index,
        request,
      );
      final response = IsolateGate.waitBridgeResult(
        resultsAddress,
        index: index,
      );
      var script = '_bridgeResult_$name = null;';
      if (response != null && response.isNotEmpty) {
        try {
          script =
              (jsonDecode(response) as Map)['script']?.toString() ?? script;
        } catch (_) {
          // 保持 null 兜底
        }
      }
      // 在 FFI 回调里重入 evaluate 写回全局变量，与 JsBridge._register
      // 现有做法一致（QuickJS 支持同一调用栈内再次 jsEval）。
      try {
        runtime.evaluate(script);
      } catch (_) {
        try {
          runtime.evaluate('_bridgeResult_$name = null;');
        } catch (_) {}
      }
    });
    final wrapper = _bridgeWrapper(name);
    if (batch != null) {
      batch.writeln(wrapper);
    } else {
      try {
        runtime.evaluate(wrapper);
      } catch (_) {
        // 单个包装注入失败不应阻断其它桥
      }
    }
  }

  JavascriptRuntime ensureRuntime(
    String scopeKey, {
    void Function(String scope)? onEvicted,
  }) {
    final existing = runtimes[scopeKey];
    if (existing != null) {
      // Map 的插入顺序不因访问而改变，用 usageOrder 维护 LRU 顺序。
      usageOrder.remove(scopeKey);
      usageOrder.add(scopeKey);
      return existing;
    }

    final evicted = <String>[];
    while (runtimes.length >= maxScopes && usageOrder.isNotEmpty) {
      final oldest = usageOrder.removeAt(0);
      final oldRuntime = runtimes.remove(oldest);
      installedByScope.remove(oldest);
      setupDoneByScope.remove(oldest);
      preludeDoneByScope.remove(oldest);
      if (oldRuntime != null) {
        try {
          oldRuntime.dispose();
        } catch (_) {}
      }
      evicted.add(oldest);
      onEvicted?.call(oldest);
    }

    final runtime = createWorkerQuickJsRuntime();
    runtimes[scopeKey] = runtime;
    installedByScope[scopeKey] = <String>{};
    setupDoneByScope[scopeKey] = false;
    preludeDoneByScope[scopeKey] = false;
    usageOrder.add(scopeKey);

    // 数百个桥包装合并成一次 evaluate：逐个 evaluate 会反复冲刷微任务。
    final wrappers = StringBuffer();
    for (final name in names) {
      installBridge(scopeKey, name, batch: wrappers);
    }
    try {
      runtime.evaluate(wrappers.toString());
    } catch (_) {
      // 合并注入失败不阻断引擎启动；后续动态补装仍会逐个注入
    }

    try {
      runtime.evaluate('var __legadoWorkerIsolate = true;');
    } catch (_) {}

    if (polyfillScript != null && polyfillScript.isNotEmpty) {
      try {
        runtime.evaluate(polyfillScript);
      } catch (_) {
        // 幂等脚本，注入失败不该阻断引擎启动
      }
    }
    if (packagesScript != null && packagesScript.isNotEmpty) {
      try {
        runtime.evaluate(packagesScript);
      } catch (_) {
        // 兼容层注入失败会让用到 Packages 的规则报错，但不该阻断引擎启动
      }
    }
    return runtime;
  }

  // 首个 runtime 在 ready 前建好；后续作用域在首次求值时才建，
  // 但都复用同一个 isolate（不再付 16s 的 spawn 成本）。
  try {
    ensureRuntime(firstScope);
  } catch (e, st) {
    debugPrint('[WorkerJsEvaluator] QuickJS 引擎创建失败: $e\n$st');
    IsolateGate.signalClosed(readyAddress);
    return;
  }
  IsolateGate.signalReady(readyAddress);

  // Timer 轮询命令而不是同步 sleep 循环：worker 的 Dart 事件循环必须保持
  // 可用，否则 JsWebApis 的 fetch / setTimeout 会全部失效。
  //
  // 空闲时必须降频：1ms 常驻轮询 = 1000 wakeups/秒，iOS 上限 150/秒，
  // 真机实测触发 wakeups_resource 超限并拖慢主线程（表现为拖入卡死）。
  const fastPoll = Duration(milliseconds: 1);
  const idlePoll = Duration(milliseconds: 25);
  var idleTicks = 0;
  var pollInterval = fastPoll;
  late Timer pollTimer;
  late void Function() pollOnce;
  void setInterval(Duration next) {
    if (pollInterval == next) return;
    pollInterval = next;
    pollTimer.cancel();
    pollTimer = Timer.periodic(next, (_) => pollOnce());
  }

  pollOnce = () {
    final command = IsolateGate.takeCommand(commandAddress);
    if (command == null) {
      // 连续空轮询后降频；有命令时立刻恢复 1ms 保证求值响应。
      // Dart Timer 没有 change()，只能取消重建。
      if (++idleTicks > 20) setInterval(idlePoll);
      return;
    }
    idleTicks = 0;
    setInterval(fastPoll);
    Map<dynamic, dynamic> message;
    try {
      message = jsonDecode(command) as Map;
    } catch (_) {
      return;
    }
    if (message['op'] == 'close') {
      pollTimer.cancel();
      for (final runtime in runtimes.values) {
        try {
          runtime.dispose();
        } catch (_) {}
      }
      runtimes.clear();
      installedByScope.clear();
      setupDoneByScope.clear();
      preludeDoneByScope.clear();
      usageOrder.clear();
      IsolateGate.signalClosed(readyAddress);
      return;
    }
    if (message['op'] != 'eval') return;

    final scopeKey = message['scopeKey']?.toString() ?? '';
    final requestId = message['requestId'];
    final resetScopes = <String>[];
    JavascriptRuntime runtime;
    try {
      runtime = ensureRuntime(scopeKey, onEvicted: resetScopes.add);
    } catch (e) {
      IsolateGate.publishReply(
        replyAddress,
        jsonEncode(<String, dynamic>{
          'requestId': requestId,
          'value': null,
          'string': '',
          'isError': true,
          'error': e.toString(),
          'resetScopes': resetScopes,
        }),
      );
      return;
    }

    // 主 isolate 每次求值会下发当前绑定的桥名；新出现的实例级桥在这里
    // 补装，必须在用户脚本求值之前完成。
    final extraBridges = message['bridges'];
    if (extraBridges is List) {
      for (final name in extraBridges) {
        installBridge(scopeKey, name.toString());
      }
    }
    // jsLib 顶层会直接调用 java.* / source.* / Packages.*，必须先注入
    // 稳定 bindings，再求值 jsLib；否则函数定义在第一行就抛错，规则随后
    // 调用时得到 TypeError: not a function，并回落到主 isolate 重复跑。
    if (preludeDoneByScope[scopeKey] != true) {
      final prelude = message['prelude']?.toString();
      if (prelude != null && prelude.isNotEmpty) {
        try {
          final evaluated = runtime.evaluate(prelude);
          // QuickJS 的 JS 异常不抛 Dart 异常，而是写在 isError；旧代码
          // 无条件标记成功，导致 jsLib 再也不会重试，函数定义永久缺失。
          if (!evaluated.isError) {
            preludeDoneByScope[scopeKey] = true;
          } else {
            debugPrint(
              '[WorkerJsEvaluator] prelude 求值失败: ${evaluated.stringResult}',
            );
          }
        } catch (e) {
          debugPrint('[WorkerJsEvaluator] prelude 求值异常: $e');
        }
      }
    }
    if (setupDoneByScope[scopeKey] != true) {
      final setup = message['setup']?.toString();
      if (setup != null && setup.isNotEmpty) {
        try {
          // 与主 isolate 一致地处理 JSON 形式 jsLib 和已缓存远程 JS；
          // 直接 evaluate 会把 JSON 当脚本，导致函数定义全部丢失。
          // 这里不再依赖 evaluateInlineJsLib 的 void 返回，逐段检查 isError。
          final normalized = normalizeInlineJsLib(setup);
          if (normalized.isNotEmpty) {
            final evaluated = runtime.evaluate(normalized);
            if (!evaluated.isError) {
              setupDoneByScope[scopeKey] = true;
            } else {
              debugPrint(
                '[WorkerJsEvaluator] jsLib 求值失败: ${evaluated.stringResult}',
              );
            }
          }
        } catch (e) {
          debugPrint('[WorkerJsEvaluator] jsLib 求值异常: $e');
        }
      }
    }
    try {
      final result = runtime.evaluate(message['script']?.toString() ?? '');
      // async IIFE / await 的续体排在微任务队列里，必须在 publishReply
      // 之前冲刷：结果通道的 sendMessage 要在这个阶段触发并转发回主
      // isolate，否则主 isolate 的 completer 永远等不到结果。
      try {
        runtime.executePendingJobs();
      } catch (_) {}
      // 与主 isolate 的 JsEvalResult 语义严格对齐：调用方读的是
      // stringResult，并用 rawResult == null 判定 JS 的 null / undefined。
      var value = result.stringResult;
      var isNull = result.rawResult == null;
      if (isNull) {
        // _wrapScriptForSyncResult 会把规范化结果存进全局 __legadoNormResult：
        // 脚本内发生过同步桥调用时 evaluate 的完成值可能丢失，主 isolate
        // 原本靠再求值一次取回；worker 里必须做同样的兜底，否则列表规则
        //（Elements）会静默变空。
        try {
          final fallback = runtime.evaluate('__legadoNormResult');
          if (!fallback.isError && fallback.rawResult != null) {
            value = fallback.stringResult;
            isNull = false;
          }
        } catch (_) {}
      }
      // 附加脚本在同一 worker、主脚本求值之后执行，能看到脚本刚改过的
      // 全局状态（infoMap）。它的结果单独回传，不覆盖主结果。
      dynamic postValue;
      final postScript = message['postScript']?.toString();
      if (postScript != null && postScript.isNotEmpty) {
        try {
          final post = runtime.evaluate(postScript);
          if (!post.isError && post.rawResult != null) {
            postValue = post.stringResult;
          }
        } catch (_) {}
      }
      IsolateGate.publishReply(
        replyAddress,
        jsonEncode(<String, dynamic>{
          'requestId': requestId,
          'value': isNull ? null : value,
          'postValue': postValue,
          'string': result.stringResult,
          'isError': result.isError,
          'error': result.isError ? result.rawResult?.toString() : null,
          'resetScopes': resetScopes,
        }),
      );
    } catch (e) {
      IsolateGate.publishReply(
        replyAddress,
        jsonEncode(<String, dynamic>{
          'requestId': requestId,
          'value': null,
          'string': '',
          'isError': true,
          'error': e.toString(),
          'resetScopes': resetScopes,
        }),
      );
    }
  };

  pollTimer = Timer.periodic(fastPoll, (_) => pollOnce());
}
