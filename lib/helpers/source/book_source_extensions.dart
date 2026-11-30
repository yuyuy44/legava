/// BookSource 扩展方法 - 对应原 Android 项目的 BookSourceExtensions.kt
///
/// 提供发现页分类解析等辅助功能
library;

import 'dart:async'; // Completer
import 'dart:convert';

import 'package:flutter/foundation.dart'; // VoidCallback
import 'package:crypto/crypto.dart'; // MD5

import '../../data/entities/book_source.dart';
import '../../data/entities/book_source_part.dart';
import '../../data/entities/rule/explore_kind.dart';
import '../../utils/a_cache.dart'; // ACache
import '../../utils/js_engine/js_engine_manager.dart'; // JsEngineManager
import '../../utils/js_engine/worker_js_evaluator.dart'; // WorkerJsEvaluator
import '../../helpers/js_bridge.dart'; // JsBridge
import '../../helpers/js_packages.dart'; // JsPackages（Packages.java.* 兼容层）
import '../../constants/app_log.dart'; // AppLog
import '../../constants/app_pattern.dart'; // AppPattern
import '../cache_js_binding.dart'; // cacheObjectScript（共享 cache 绑定）
import '../cookie_js_binding.dart'; // registerCookieBindings / cookieObjectScript
import '../cache_manager.dart'; // cachePutSync
import '../js_source_runtime.dart'; // registerSourceApiBindings / buildSourceObjectScript
import '../js_syntax_compat.dart'; // normalizeArrowParams（Rhino 宽松语法兼容）
import '../webview_prerender.dart'; // 求值前预渲染 java.webView 页面
import '../rule_context_stubs.dart'; // registerRuleContextStubs
import '../loose_json.dart'; // LooseJson（Gson lenient 兼容）
import '../http/cookie_store.dart'; // cookieStore

import 'package:flutter_qjs_next/flutter_qjs.dart'; // JavascriptRuntime

import '../../models/analyze_rule/java_bindings.dart'; // kJavaObjectScript

/// 书源的持久 JS 作用域（对应原项目 Rhino 的 source.getShareScope()）
///
/// 发现页脚本与按钮 action 共用同一引擎，脚本定义的全局变量得以留存。
class _ExploreScope {
  final JsEngineManager manager;
  final JavascriptRuntime engine;
  final JsBridge bridge;

  /// java.refreshExplore() 的回调
  ///
  /// 桥接方法用引擎的 onMessage 注册，重复注册同名方法不一定生效，
  /// 故只在创建作用域时注册一次，回调内容通过此字段替换。
  VoidCallback? onRefreshExplore;

  /// 作用域完整初始化脚本（jsLib / java / source / infoMap 等）。
  /// 主 isolate 上逐段 evaluate；worker 路径把它一次性作为 setup 注入，
  /// 两边得到相同的全局状态。
  String setupScript = '';

  _ExploreScope(this.manager, this.engine, this.bridge);
}

/// BookSource 扩展
extension BookSourceExtensions on BookSource {
  /// 发现页分类缓存（对应原项目 exploreKindsMap）
  static final _exploreKindsCache = <String, List<ExploreKind>>{};

  /// per-source Mutex（对应原项目 mutexMap）
  /// 使用 Completer 实现简单的异步锁，防止同一书源并发执行 JS 脚本
  static final _mutexMap = <String, Completer<void>>{};

  /// ACache 实例（对应原项目 aCache）- 延迟初始化
  static ACache? _aCache;

  /// 每个书源的持久 JS 作用域（对应原项目 source.getShareScope()）
  ///
  /// 原项目用 Rhino 的共享作用域：**发现页脚本与按钮 action 在同一作用域
  /// 中执行**，脚本定义的全局变量（如控制频道的 `c`）会一直留存；按钮的
  /// action 修改它，再次执行脚本就按新状态产出不同结果（例如只列当前频道的
  /// 标签），这正是发现页「分层」交互的基础。
  ///
  /// 原先每次执行都新建引擎并在结束后 dispose，全局变量全部丢失，
  /// 于是点击按钮后重新生成的分类与之前完全一样。
  ///
  /// 按书源缓存，保留最近 8 个，避免引擎无限堆积。
  static final Map<String, _ExploreScope> _exploreScopes = {};

  /// 上一次求值使用的通道。设置页切换开关后，主 isolate 作用域里的 JS
  /// 全局状态属于另一条求值路径，直接复用会让分类脚本读到过期变量
  ///（例如切换频道用的 c），检测到变化时重建作用域。
  static bool _lastWorkerEnabled = WorkerJsEvaluator.exploreEnabled;

  /// 获取（必要时创建）本书源的持久 JS 作用域
  Future<_ExploreScope> _getExploreScope() async {
    final workerEnabled = WorkerJsEvaluator.exploreEnabled;
    if (workerEnabled != _lastWorkerEnabled) {
      _lastWorkerEnabled = workerEnabled;
      for (final old in _exploreScopes.values) {
        unawaited(old.manager.dispose());
      }
      _exploreScopes.clear();
    }
    final cached = _exploreScopes[bookSourceUrl];
    if (cached != null) {
      // 刷新 JsExtensions 的 source 引用：书源可能刚被编辑（headers / 并发率），
      // 而作用域按 URL 缓存、会长期存活。不刷新时 java.ajax / java.getTag /
      // Debug.log 仍指向旧的 BookSource 实例。
      cached.bridge.jsExt.source = this;
      return cached;
    }

    while (_exploreScopes.length >= 8) {
      final oldestKey = _exploreScopes.keys.first;
      final old = _exploreScopes.remove(oldestKey);
      if (old != null) {
        await old.manager.dispose();
      }
    }

    // 让 JsExtensions 知道「当前书源」。
    //
    // `source` 是 JsExtensions 的运行时字段，默认 null。不赋值时：
    // - java.toast / java.longToast 的 tag 取不到 → 提示变成「: 消息」或兜底「js」
    // - java.ajax 构造 AnalyzeUrl 时 source 为 null → 不带书源 headers / Cookie
    // - Debug.log 的来源书源为空
    // 上游 Rhino 里 JsExtensions 就是书源实例本身（getSource() 返回 this），
    // 故这里绑定到自身。
    source = this;
    final manager = await JsEngineManager.create();
    final engine = manager.createEngine('explore_$bookSourceUrl', source: this);
    final bridge = JsBridge(engine, jsExt: this);
    bridge.registerAllSync();
    // 七猫等书源的 jsLib 用到 Packages.java.*（如 MessageDigest）
    JsPackages.registerTo(bridge);

    // 补齐 source 的全部桥（getTag/getLoginInfo/getLoginInfoMap/...）。
    // 下面还有 4 个发现页专用的同步注册，会覆盖同名项，保留原有语义。
    // 这样发现页与 evalJS / 规则 / JS 单文件源用的是同一套桥名。
    registerSourceApiBindings(bridge, this);

    // 自定义变量必须**实时**读取：作用域是长期存活的，
    // 若把当前值内联进脚本，之后变量变化脚本永远看不到。
    bridge.register('sourceGetVariable', (args) => getVariable());
    bridge.register('sourceSetVariable', (args) {
      try {
        if (args is List && args.isNotEmpty) {
          final v = args[0]?.toString();
          if (v != null) {
            cachePutSync('sourceVariable_${getKey()}', v);
          }
        }
      } catch (_) {
        // 写入失败不阻断脚本
      }
      return true;
    });
    final scope = _ExploreScope(manager, engine, bridge);

    // 同一段脚本在主 isolate 求值（保持开关关闭时的原行为），同时攒成一份
    // setup 供 worker 首次注入，两边得到相同的全局状态。
    final setup = StringBuffer();
    void inject(String code) {
      setup.writeln(code);
      engine.evaluate(code);
    }

    bridge.register('javaRefreshExplore', (args) {
      try {
        scope.onRefreshExplore?.call();
      } catch (_) {
        // 回调异常不应中断脚本
      }
      return true;
    });
    // java.put / java.get：书源用它们保存跨次执行的状态（如当前频道）。
    // AnalyzeUrl 与 AnalyzeRule 的作用域都提供了这两个方法，
    // 发现页作用域原先只有 refreshExplore，脚本调用会报 not a function。
    bridge.register('javaPut', (args) {
      if (args is List && args.length >= 2) {
        try {
          return put(args[0].toString(), args[1].toString());
        } catch (_) {
          return '';
        }
      }
      return '';
    });
    bridge.register('javaGet', (args) {
      if (args is List && args.isNotEmpty) {
        try {
          return get(args[0].toString());
        } catch (_) {
          return '';
        }
      }
      return '';
    });

    // 规则上下文方法的兜底（带诊断日志 + 真实刷新事件）。
    //
    // 注意这里**不再**注册 webView / webViewAsync 的空串兜底：
    // 之前会把 JsBridge 全局注册的真实 WebView 桥覆盖掉，脚本调用时
    // 静默拿到 ''，比「不支持」更难排查。webView 改由下面的
    // java.webView 同步取页面实现。
    registerRuleContextStubs(
      bridge,
      scopeLabel: '发现页',
      sourceUrl: bookSourceUrl,
    );
    bridge.register('cookieGetCookie', (args) {
      if (args is List && args.isNotEmpty) {
        return cookieStore.getCookie(args[0].toString()) ?? '';
      }
      return '';
    });
    bridge.register('cookieSetCookie', (args) {
      if (args is List && args.length >= 2) {
        cookieStore.setCookie(args[0].toString(), args[1].toString());
      }
      return true;
    });
    // cookie.getKey(url, name)：取单个 Cookie 的值（对应上游 CookieStore.getKey）
    bridge.register('cookieGetKey', (args) {
      if (args is List && args.length >= 2) {
        return cookieStore.getKey(args[0].toString(), args[1].toString());
      }
      return '';
    });
    // cache.put / cache.get：上游 bindings 里有 `cache`（CacheManager），
    // 发现页脚本会用它做短时缓存（选项状态、接口列表等）。
    // 缺少这两个桥时脚本抛 "cache.put is not a function"，整段分类中断。
    bridge.register('cachePut', (args) {
      if (args is List && args.length >= 2) {
        final saveTime = args.length > 2
            ? int.tryParse(args[2].toString()) ?? 0
            : 0;
        cachePutSync(
          args[0].toString(),
          args[1].toString(),
          saveTime: saveTime,
        );
        return true;
      }
      return false;
    });
    bridge.register('cacheGet', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        final onlyDisk = args.length >= 2 && args[1] == true;
        if (!onlyDisk) {
          final memoryValue = cacheGetFromMemory(key);
          if (memoryValue != null) return memoryValue.toString();
        }
        // 磁盘读取是异步的：未命中先返回 null（对齐上游 CacheManager.get），
        // 同时回填内存，下一次调用即可命中。
        unawaited(
          cacheGet(key, onlyDisk: onlyDisk).then((value) {
            if (value != null) cachePutMemory(key, value);
          }),
        );
      }
      return null;
    });
    // 共享 cache 脚本里其余六个方法所需的桥
    bridge.register('cacheGetFile', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        final v = cacheGetFromMemory(key);
        return v?.toString();
      }
      return null;
    });
    bridge.register('cachePutFile', (args) {
      if (args is List && args.length >= 2) {
        cachePutSync(args[0].toString(), args[1].toString());
        return true;
      }
      return false;
    });
    bridge.register('cacheDelete', (args) {
      if (args is List && args.isNotEmpty) {
        cacheDeleteMemory(args[0].toString());
        unawaited(cacheDelete(args[0].toString()));
        return true;
      }
      return false;
    });
    bridge.register('cacheGetFromMemory', (args) {
      if (args is List && args.isNotEmpty) {
        return cacheGetFromMemory(args[0].toString())?.toString();
      }
      return null;
    });
    bridge.register('cachePutMemory', (args) {
      if (args is List && args.length >= 2) {
        cachePutMemory(args[0].toString(), args[1]?.toString() ?? '');
        return true;
      }
      return false;
    });
    bridge.register('cacheDeleteMemory', (args) {
      if (args is List && args.isNotEmpty) {
        cacheDeleteMemory(args[0].toString());
        return true;
      }
      return false;
    });

    // cookie 全方法统一由共享绑定注册（后注册覆盖上面的历史同名桥）
    registerCookieBindings(bridge);
    inject(JsPackages.jsSource);
    // 与规则求值共用同一份 java 绑定：原项目注入的是 JsExtensions 实例，
    // 发现页脚本同样能调用 java.ajax / java.md5Encode / java.htmlFormat 等。
    // 此前这里只有 refreshExplore/put/get，脚本用到其余方法会静默失败。
    inject(kJavaObjectScript);

    // java.webView 的同步通道已由 kJavaObjectScript + JsBridge 全局提供
    //（syncWebView），所有作用域行为一致；这里不再单独覆盖，避免发现页
    // 与其它作用域拿到不同类型的返回值。
    // source 变量：原项目注入的是书源实体本身（JsExtensions.getSource()），
    // 书源可访问 put/get、书源属性、getUserAgent 等。
    // 早期只提供了 getVariable/setVariable，其余调用会静默失败。
    bridge.register('sourcePut', (args) {
      if (args is List && args.length >= 2) {
        return put(args[0].toString(), args[1].toString());
      }
      return '';
    });
    bridge.register('sourceGet', (args) {
      if (args is List && args.isNotEmpty) {
        return get(args[0].toString());
      }
      return '';
    });
    // source / sourceApi 绑定与 evalJS、规则、JS 单文件源共用同一份脚本。
    //
    // 之前这里手写了 12 个字段 + 6 个方法，其它作用域却是「全字段序列化 +
    // 14 个方法」，于是同一个脚本在发现页能跑、换个作用域就报
    // `source.xxx is not a function`（或读到 undefined 的字段）。
    // 共享实现还带上了 lastUpdateTime / bookSourceComment /
    // variableComment / loginUrl 等书源常读的属性。
    inject(buildSourceObjectScript(this));
    // cache 对象：与其它作用域共用同一份绑定。发现页原先只有
    // cachePut/cacheGet 两个桥却没有 JS 对象，脚本里 `cache.put(...)`
    // 会直接 ReferenceError。
    inject(cacheObjectScript);
    // cookie 对象：发现页原先只有 getCookie/setCookie 等桥，没有 JS 对象。
    // 共享脚本会创建对象并补齐 clear / cookieToMap / mapToCookie 等方法。
    inject(cookieObjectScript);

    // infoMap：发现页控件之间共享的取值表。
    //
    // 上游是一个**持久** Map（CacheManager key `infoMap_<sourceUrl>`），
    // 在 `exploreKinds()` 执行 exploreUrl 脚本前 put 进作用域；JS 里
    // `infoMap['x'] = v` 直接写进去，下次生成分类时脚本能读到上次的选择。
    //
    // QuickJS 没有「JS 对象直接映射到 Dart Map」的能力，改为：注入一个
    // 普通对象，执行后用 JSON.stringify 回写缓存（见 _persistInfoMap）。
    // 不注入的话，脚本一引用 infoMap 就抛
    // `ReferenceError: 'infoMap' is not defined`，整个发现页只剩一个错误项。
    var infoMapInit = '{}';
    try {
      final saved = await cacheGet('infoMap_$bookSourceUrl');
      if (saved != null && saved.trim().isNotEmpty) {
        final decoded = jsonDecode(saved);
        if (decoded is Map) infoMapInit = saved.trim();
      }
    } catch (_) {
      // 缓存里的脏数据按空表处理，不能让脚本因语法错误起不来
    }
    // 上游 BaseSource.evalJS 的 bindings 里有 baseUrl / sourceApi：
    //   bindings["baseUrl"] = getKey()
    //   bindings["sourceApi"] = this
    // 发现页脚本常直接拼 URL（`${baseUrl}/${path}`），缺 baseUrl 会抛
    // `ReferenceError: 'baseUrl' is not defined`，整个分类脚本中断。
    inject('var baseUrl = ${jsonEncode(bookSourceUrl)};');
    // sourceApi 已由 buildSourceObjectScript 定义，不再重复声明
    inject('var infoMap = $infoMapInit;');
    // 上游 InfoMap 是 Kotlin 类，自带 save()/saveNow()；书源脚本会显式调用
    // `infoMap.save()`。这里注入的是普通 JS 对象，补上同名方法（no-op：
    // 每次脚本/按钮执行完我们已自动回写缓存），否则脚本抛
    // 「TypeError: infoMap.save is not a function」，整个发现页生成中断。
    inject(
      'Object.defineProperty(infoMap, "save", {'
      '  value: function () { return true; }, enumerable: false'
      '});'
      'Object.defineProperty(infoMap, "saveNow", {'
      '  value: function () { return true; }, enumerable: false'
      '});'
      // 上游注入的是 Kotlin InfoMap（MutableMap），书源脚本会调用
      // infoMap.get('x')。QuickJS 的普通对象没有该方法，这里补齐
      // Map 常用方法；全部 enumerable:false，避免污染回写缓存的 JSON。
      'Object.defineProperty(infoMap, "get", {'
      '  value: function (key) {'
      '    if (arguments.length === 0) {'
      '      var copy = {};'
      '      for (var k in infoMap) {'
      '        if (Object.prototype.hasOwnProperty.call(infoMap, k)) copy[k] = infoMap[k];'
      '      }'
      '      return copy;'
      '    }'
      '    return Object.prototype.hasOwnProperty.call(infoMap, key) ? infoMap[key] : null;'
      '  }, enumerable: false'
      '});'
      'Object.defineProperty(infoMap, "put", {'
      '  value: function (k, v) { infoMap[k] = v; return v; }, enumerable: false'
      '});'
      'Object.defineProperty(infoMap, "remove", {'
      '  value: function (k) {'
      '    var had = Object.prototype.hasOwnProperty.call(infoMap, k);'
      '    delete infoMap[k]; return had;'
      '  }, enumerable: false'
      '});'
      'Object.defineProperty(infoMap, "containsKey", {'
      '  value: function (k) { return Object.prototype.hasOwnProperty.call(infoMap, k); },'
      '  enumerable: false'
      '});'
      'Object.defineProperty(infoMap, "size", {'
      '  get: function () { return Object.keys(infoMap).length; }, enumerable: false'
      '});'
      'Object.defineProperty(infoMap, "isEmpty", {'
      '  get: function () { return Object.keys(infoMap).length === 0; }, enumerable: false'
      '});',
    );

    // jsLib 必须在**同一个引擎**里求值：不同引擎不共享全局变量，
    // 否则脚本访问 jsLib 定义的 QM_TAGS / qmTag() 会报 not defined。
    final lib = jsLib;
    if (lib != null && lib.trim().isNotEmpty) {
      try {
        inject(normalizeArrowParams(lib));
      } catch (_) {
        // jsLib 求值失败不应阻断后续脚本
      }
    }

    scope.setupScript = setup.toString();
    _exploreScopes[bookSourceUrl] = scope;
    return scope;
  }

  /// 销毁本书源的持久 JS 作用域
  ///
  /// jsLib / exploreUrl 变更后必须调用，否则脚本会用旧环境执行。
  Future<void> disposeExploreScope() async {
    final scope = _exploreScopes.remove(bookSourceUrl);
    if (scope != null) {
      await scope.manager.dispose();
    }
  }

  /// 获取 ACache 实例
  static Future<ACache> _getACache() async {
    _aCache ??= await ACache.get(cacheName: 'explore');
    return _aCache!;
  }

  /// 执行发现页按钮的 action 脚本
  ///
  /// 部分书源的发现项不是链接，而是 `type: 'button'` 的按钮，
  /// 点击时执行一段 JS（如切换频道、展开分组、设置筛选条件），
  /// 脚本里会通过 `source.setVariable()` 保存状态，
  /// 并调用 `java.refreshExplore()` 请求重新生成发现页。
  ///
  /// [action] 待执行的 JS
  /// [buttonName] 按钮标题，仅用于出错日志（对应上游 `ExploreUI Button $name`）
  /// [onRefreshExplore] 脚本调用 java.refreshExplore() 时触发的回调
  Future<void> runExploreAction(
    String action, {
    String? buttonName,
    Map<String, String>? infoMap,
    VoidCallback? onRefreshExplore,
  }) async {
    // 与发现页脚本共用**同一个持久作用域**：按钮改的是脚本里的全局变量
    // （如 c），只有在同一作用域中，重新执行脚本时才能看到改动。
    final scope = await _getExploreScope();
    scope.onRefreshExplore = onRefreshExplore;

    // 写入共享 infoMap：上游 ExploreAdapter 用的是同一个持久 Map，
    // select/toggle/text 选中后把「标题 -> 值」放进去。用 Object.assign
    // **合并**而不是覆盖，否则会清掉脚本在生成分类阶段自己写入的键。
    final infoAssign = (infoMap != null && infoMap.isNotEmpty)
        ? 'Object.assign(infoMap, ${jsonEncode(infoMap)});\n'
        : '';

    if (WorkerJsEvaluator.exploreEnabled) {
      // worker 路径：JS 求值不占主 isolate。setup 只在 worker 首次创建时
      // 注入，之后三个入口共用同一份持久全局状态。
      try {
        final worker = await WorkerJsEvaluator.forScopeWithGrace(
          'explore:$bookSourceUrl',
          source: this,
        );
        final result = await worker.evaluateDetailed(
          '$infoAssign${normalizeArrowParams(action)}',
          scopeKey: 'explore:$bookSourceUrl',
          setup: scope.setupScript,
          bridgeOverrides: JsBridge.exportCallbacks(scope.engine),
          postScript: 'JSON.stringify(infoMap)',
        );
        final json = result.postValue?.toString().trim() ?? '';
        if (json.isNotEmpty && json != 'undefined' && json != 'null') {
          cachePutSync('infoMap_$bookSourceUrl', json);
        }
        return;
      } catch (e) {
        // worker 不可用（启动失败 / 超时）：不吞掉功能，继续走下面的
        // 主 isolate 求值路径。
        AppLog().put(
          'ExploreUI Button ${buttonName ?? action} worker 不可用，回落主 isolate: $e',
        );
      }
    }

    final engine = scope.engine;
    if (infoAssign.isNotEmpty) {
      try {
        engine.evaluate(infoAssign);
      } catch (_) {
        // 写入失败不阻断 action
      }
    }

    // 直接执行 action，不做任何变量注入；c 是脚本自己的全局变量。
    await WebViewPrerender.run(action, tag: bookSourceUrl);
    final result = engine.evaluate(normalizeArrowParams(action));

    // 上游 ExploreAdapter.evalButtonClick 用 try/catch 把脚本异常写进
    // AppLog；QuickJS 的 JS 异常不抛 Dart 异常，而是作为错误结果返回。
    if (result.isError) {
      AppLog().put(
        'ExploreUI Button ${buttonName ?? action} JavaScript error\n'
        '${result.stringResult}',
      );
    }

    // action 可能改写了 infoMap，取回最新内容落缓存。
    await _persistInfoMap(scope);
    // 不能 dispose 作用域，否则全局变量（含刚改过的 c）会丢失。
  }

  /// 把 JS 侧 infoMap 的当前内容回写缓存
  ///
  /// 对应上游 `InfoMap.saveNow()`。QuickJS 不会把 JS 对象的写入自动同步回
  /// Dart，所以每次执行完主动取一次 JSON；缓存 key 与上游一致
  ///（`infoMap_<sourceUrl>`），作用域被 LRU 淘汰后也能恢复上次的选择。
  Future<void> _persistInfoMap(_ExploreScope scope) async {
    try {
      final result = scope.engine.evaluate('JSON.stringify(infoMap)');
      if (result.isError) return;
      final json = result.stringResult.trim();
      if (json.isEmpty || json == 'undefined' || json == 'null') return;
      cachePutSync('infoMap_$bookSourceUrl', json);
    } catch (_) {
      // 回写失败不影响本次结果
    }
  }

  /// 求值发现页控件的 `viewName`（动态显示名）
  ///
  /// 对应上游 `ExploreAdapter.evalUiJs`：在书源的持久作用域里执行表达式，
  /// 结果作为控件文案（例如 159txt 的「线路: m.159txt.com」）。
  /// 求值失败返回 null，由调用方回退到 title。
  Future<String?> evalExploreUiJs(String js) async {
    try {
      final scope = await _getExploreScope();
      if (WorkerJsEvaluator.exploreEnabled) {
        try {
          final worker = await WorkerJsEvaluator.forScopeWithGrace(
            'explore:$bookSourceUrl',
            source: this,
          );
          final value = await worker.evaluate(
            normalizeArrowParams(js),
            scopeKey: 'explore:$bookSourceUrl',
            setup: scope.setupScript,
            bridgeOverrides: JsBridge.exportCallbacks(scope.engine),
          );
          final text = value?.toString().trim() ?? '';
          return text.isEmpty ? null : text;
        } catch (_) {
          // worker 不可用：回落下面的主 isolate 求值
        }
      }
      await WebViewPrerender.run(js, tag: bookSourceUrl);
      final result = scope.engine.evaluate(normalizeArrowParams(js));
      if (result.isError) return null;
      final text = result.stringResult.trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  /// 后台预热本书源的发现页 JS worker（不等待、不影响当前调用）
  ///
  /// 慢机器上 isolate 建栈 + QuickJS 初始化要几秒。展开发现分类时就
  /// 提前启动，用户点标签时 worker 通常已经就绪；即使分类结果来自
  /// 缓存（不会再跑 JS），预热也照样进行。重复调用安全（forScope 按
  /// key 复用同一个 Future）。
  void prewarmExploreWorker() {
    unawaited(
      WorkerJsEvaluator.forScope(
        'explore:$bookSourceUrl',
        source: this,
      ).then<void>((_) {}, onError: (Object _) {}),
    );
  }

  /// 批量求值发现页控件的 viewName（一次进入 worker / 主 isolate）
  ///
  /// 与逐个调用 [evalExploreUiJs] 语义一致：同一持久作用域内按顺序求值，
  /// 单条表达式失败只让该项为 null。合并为一次求值是为了避免多控件时
  /// 反复跨 isolate 往返——同一个 WorkerJsEvaluator 只有一条 reply 槽，
  /// 并发 evaluate 会互相抢回复，不能靠 Future.wait 并行。
  Future<List<String?>> evalExploreUiJsBatch(List<String> scripts) async {
    if (scripts.isEmpty) return const <String?>[];
    try {
      final scope = await _getExploreScope();
      // 必须包成 IIFE：QuickJS 对多语句脚本的 completion value 会丢失，
      // 末尾直接写 JSON.stringify(...) 时 worker 返回值可能为 null。
      final combined = StringBuffer(
        '(function(){\nvar __legadoViewNames = [];\n',
      );
      for (final js in scripts) {
        final expr = normalizeArrowParams(js);
        combined.writeln(
          'try { var __v = ($expr); '
          '__legadoViewNames.push(__v == null ? null : String(__v).trim()); } '
          'catch (_) { __legadoViewNames.push(null); }',
        );
      }
      combined.writeln('return JSON.stringify(__legadoViewNames);\n})()');

      final script = combined.toString();
      dynamic raw;
      if (WorkerJsEvaluator.exploreEnabled) {
        try {
          final worker = await WorkerJsEvaluator.forScopeWithGrace(
            'explore:$bookSourceUrl',
            source: this,
          );
          raw = await worker.evaluate(
            script,
            scopeKey: 'explore:$bookSourceUrl',
            setup: scope.setupScript,
            bridgeOverrides: JsBridge.exportCallbacks(scope.engine),
          );
        } catch (_) {
          // worker 不可用：回落下面的主 isolate 求值
        }
      }
      if (raw == null) {
        await WebViewPrerender.run(script, tag: bookSourceUrl);
        final result = scope.engine.evaluate(script);
        if (!result.isError) raw = result.stringResult;
      }

      final text = raw?.toString().trim();
      if (text == null ||
          text.isEmpty ||
          text == 'undefined' ||
          text == 'null') {
        return List<String?>.filled(scripts.length, null);
      }
      final decoded = jsonDecode(text);
      if (decoded is! List) {
        return List<String?>.filled(scripts.length, null);
      }
      return List<String?>.generate(scripts.length, (i) {
        if (i >= decoded.length) return null;
        final value = decoded[i]?.toString().trim();
        return (value == null || value.isEmpty) ? null : value;
      });
    } catch (_) {
      return List<String?>.filled(scripts.length, null);
    }
  }

  /// 把 JS 错误文本转成一句简短的中文提示
  ///
  /// 原项目把 `ERROR:${localizedMessage}` 直接作为分类标题，
  /// 但本端拿到的是含堆栈的完整文本，直接展示既不美观也看不懂。
  /// 这里只取错误类型，给出简短说明；完整内容仍可通过点击标签查看。
  static String _friendlyErrorTitle(String errorText) {
    final t = errorText.trim();
    final m = RegExp(
      r'(ReferenceError|TypeError|SyntaxError|RangeError|EvalError|URIError)',
    ).firstMatch(t);
    final type = m?.group(1);
    // 附上行号：只有「引用未定义的变量」这类结论时，用户无从定位。
    final line = _errorLineNumber(t);
    final suffix = line == null ? '' : '（第 $line 行）';
    switch (type) {
      case 'ReferenceError':
        return '发现脚本引用了未定义的变量或函数$suffix';
      case 'SyntaxError':
        return '发现脚本存在语法错误$suffix';
      case 'TypeError':
        return '发现脚本调用了不存在的方法或属性$suffix';
      case 'RangeError':
        return '发现脚本执行越界$suffix';
      case 'EvalError':
      case 'URIError':
        return '发现脚本执行出错$suffix';
      default:
        // 未识别类型时取首行，避免把整段堆栈铺在界面上
        final firstLine = t.split('\n').first.trim();
        return firstLine.isEmpty ? '发现脚本执行失败' : firstLine;
    }
  }

  /// 从 JS 错误文本里取行号（引擎格式：`... at <eval>:4:12`）
  static int? _errorLineNumber(String errorText) {
    final m = RegExp(r'<eval>:(\d+)').firstMatch(errorText);
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  /// 组装发现脚本错误的详情：原始错误 + 出错行源码 + 脚本全文
  ///
  /// 引擎只给行号不给内容，用户看到的 `ReferenceError: xxx` 无法定位到
  /// 具体哪一行；附上该行原文后，是书源写错还是环境缺能力一目了然。
  static String _buildExploreErrorDetail(String errorText, String? script) {
    final buffer = StringBuffer(errorText.trim());
    if (script != null && script.isNotEmpty) {
      final line = _errorLineNumber(errorText);
      final lines = script.split('\n');
      if (line != null && line >= 1 && line <= lines.length) {
        buffer.write('\n\n第 $line 行：\n${lines[line - 1]}');
      }
      buffer.write('\n\n脚本全文：\n$script');
    }
    return buffer.toString();
  }

  /// 判断字符串是否为 JS 执行错误
  ///
  /// JS 脚本出错时，引擎并不会抛异常，而是把错误文本作为结果返回。
  /// 若把它当作正常的发现页内容，就会被解析成 `ERROR:...` 分类并长期缓存。
  static bool looksLikeJsError(String s) {
    final t = s.trim();
    if (t.isEmpty) return true;
    if (t.startsWith('ERROR:')) return true;
    return RegExp(
          r'(?:^|\W)(ReferenceError|TypeError|SyntaxError|RangeError|EvalError|URIError)',
        ).hasMatch(t) ||
        t.contains(' is not defined') ||
        t.contains('未定义');
  }

  /// 获取探索分类的缓存键（对应原项目 getExploreKindsKey Line 29-31）
  String _getExploreKindsKey() {
    // 使用 MD5(bookSourceUrl + exploreUrl) 作为 key
    final input = '$bookSourceUrl$exploreUrl';
    final bytes = utf8.encode(input);
    final digest = md5.convert(bytes);
    return digest.toString();
  }

  /// 获取发现页分类列表
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 41-89 (exploreKinds 函数)
  ///
  /// 返回: 分类列表
  Future<List<ExploreKind>> exploreKinds() async {
    final exploreKindsKey = _getExploreKindsKey();

    // 1. 检查内存缓存（对应原项目 Line 43）
    if (_exploreKindsCache.containsKey(exploreKindsKey)) {
      return _exploreKindsCache[exploreKindsKey]!;
    }

    final exploreUrl = this.exploreUrl;
    // 对应原项目: if (exploreUrl.isNullOrBlank())
    if (exploreUrl == null || exploreUrl.trim().isEmpty) {
      return [];
    }

    // 2. 获取 per-source Mutex（对应原项目 Line 48）
    // 使用 Completer 实现简单的异步锁，防止同一书源并发执行 JS 脚本
    final existingLock = _mutexMap[bookSourceUrl];
    final myLock = Completer<void>();
    _mutexMap[bookSourceUrl] = myLock;
    if (existingLock != null) {
      await existingLock.future;
    }

    try {
      // 3. 双检查：可能在等待锁期间已被其他调用填充缓存
      // 对应原项目 Line 50（第二次检查，带锁）
      if (_exploreKindsCache.containsKey(exploreKindsKey)) {
        return _exploreKindsCache[exploreKindsKey]!;
      }

      // 对应原项目: val kinds = arrayListOf<ExploreKind>()
      final kinds = <ExploreKind>[];

      // 对应原项目 withContext(Dispatchers.IO) { runCatching { ... }.onFailure { ... } }
      try {
        var ruleStr = exploreUrl;

        /// 本次实际执行过的脚本文本
        ///
        /// 脚本出错时引擎只返回 `ReferenceError: xxx ... at <eval>:4:12`，
        /// 只有行号没有内容，用户/作者无从判断是哪一行写错了。
        /// 留一份原文，错误项里附上该行与全文。
        String? executedScript;

        // 4. 检查是否为 JS 脚本格式（对应原项目 Line 55-70）
        if (exploreUrl.toLowerCase().startsWith('<js>') ||
            exploreUrl.toLowerCase().startsWith('@js:')) {
          // 从 ACache 获取缓存（对应原项目 Line 58）
          final aCache = await _getACache();
          String? cachedRuleStr = await aCache.getAsString(exploreKindsKey);

          // 对应原项目: if (ruleStr.isNullOrBlank())
          //
          // 额外条件：缓存内容若是一个错误（此前失败时被写入），
          // 也应视为无效并重新执行，让修复能够生效。
          if (cachedRuleStr == null ||
              cachedRuleStr.trim().isEmpty ||
              looksLikeJsError(cachedRuleStr)) {
            // 执行 JS 脚本（对应原项目 Line 60-68）
            final jsStr = exploreUrl.startsWith('@')
                ? exploreUrl.substring(4)
                : exploreUrl.substring(4, exploreUrl.lastIndexOf('<'));
            executedScript = jsStr;

            // 使用本书源的**持久作用域**执行（internal: _getExploreScope）。
            // 作用域内已求值 jsLib、Packages 与 source/java 绑定，
            // 且与按钮 action 共享全局变量 —— 这是发现页按频道分层的前提。
            final scope = await _getExploreScope();
            var ok = true;
            if (WorkerJsEvaluator.exploreEnabled) {
              // 分类脚本常常在 jsLib 里发同步 HTTP；放到 worker 后主
              // isolate 不再被这段求值占住（279e76d2 的界面冻结）。
              try {
                final worker = await WorkerJsEvaluator.forScopeWithGrace(
                  'explore:$bookSourceUrl',
                  source: this,
                );
                final value = await worker.evaluate(
                  normalizeArrowParams(jsStr),
                  scopeKey: 'explore:$bookSourceUrl',
                  setup: scope.setupScript,
                  bridgeOverrides: JsBridge.exportCallbacks(scope.engine),
                );
                ruleStr = value?.toString().trim() ?? '';
              } catch (e) {
                if (WorkerJsEvaluator.avoidMainIsolateFallback) {
                  // 校验期间不能回到主 isolate 同步求值；让当前源快速失败。
                  ruleStr = '内部错误: worker JS 求值失败，已跳过主 isolate 回落: $e';
                  ok = false;
                } else {
                  // 普通交互场景保留回落，避免 worker 不可用时功能完全失效。
                  final engine = scope.engine;
                  await WebViewPrerender.run(jsStr, tag: bookSourceUrl);
                  final fallback = engine.evaluate(normalizeArrowParams(jsStr));
                  ruleStr = fallback.stringResult.trim();
                  ok = !fallback.isError;
                }
              }
            } else {
              final engine = scope.engine;
              // 求值前把脚本里字面量 URL 的 WebView 页面渲染好，
              // 同步求值时 java.webView 就能命中缓存，单次拿到渲染后 HTML。
              await WebViewPrerender.run(jsStr, tag: bookSourceUrl);
              final result = engine.evaluate(normalizeArrowParams(jsStr));
              ruleStr = result.stringResult.trim();
              ok = !result.isError;
            }
            // 不 dispose：脚本定义的全局变量（如 c）必须留存，
            // 否则按钮切换频道后重新执行脚本时状态已被清空。

            // 不要把错误结果写入缓存。
            // 否则即使后续修好了脚本/环境，仍会一直读到缓存里的旧错误，
            // 表现为「发现页分类始终显示错误信息」，极易误导排查方向。
            if (ok && !looksLikeJsError(ruleStr)) {
              await aCache.put(exploreKindsKey, ruleStr);
            }
          } else {
            ruleStr = cachedRuleStr;
          }
        }

        // 5. 解析分类（对应原项目 Line 71-80）
        //
        // 脚本执行出错时，引擎不抛异常而是把错误文本作为结果返回。
        // 若不拦截，这段含换行的错误会被下面的字符串格式分支按 \n 切成
        // 多个「分类」，界面上出现一堆 ReferenceError / at <eval> 之类的标签，
        // 完全不可用。
        //
        // 对应原项目 Line 81-84：kinds.add(ExploreKind("ERROR:${msg}", stack))，
        // 即标题只给简短提示，完整堆栈放到 url，由界面点击后弹窗展示。
        if (looksLikeJsError(ruleStr)) {
          kinds.add(
            ExploreKind(
              title: 'ERROR:${_friendlyErrorTitle(ruleStr)}',
              // 错误详情：原始错误 + 出错那一行的源码 + 脚本全文。
              // 只有 `<eval>:4:12` 这种行号时，用户根本不知道哪里写错。
              url: _buildExploreErrorDetail(ruleStr, executedScript),
            ),
          );
        } else if (_isJsonArray(ruleStr)) {
          // JSON 数组格式
          // 对应原项目: GSON.fromJsonArray<ExploreKind>(ruleStr).getOrThrow()
          final List<dynamic> jsonList =
              LooseJson.decode(ruleStr) as List<dynamic>;
          for (final item in jsonList) {
            if (item is Map<String, dynamic>) {
              final kind = ExploreKind.fromJson(item);
              kinds.add(kind);
            } else if (item is String) {
              kinds.add(ExploreKind(title: item));
            }
          }
        } else {
          // 字符串格式：title1::url1&&title2::url2
          // 对应原项目: ruleStr.split("(&&|\n)+".toRegex()).forEach { kindStr -> ... }
          final kindStrs = ruleStr.split(AppPattern.exploreKindSplitRegex);
          for (final kindStr in kindStrs) {
            // 对应原项目: 不跳过空字符串，直接解析
            final kindCfg = kindStr.split('::');
            final title = kindCfg.first;
            final url = kindCfg.length > 1 ? kindCfg[1] : null;
            kinds.add(ExploreKind(title: title, url: url));
          }
        }
      } catch (e, stackTrace) {
        // 对应原项目: .onFailure { kinds.add(ExploreKind("ERROR:${it.localizedMessage}", it.stackTraceToString())) }
        // 注意: 追加到已有 kinds 列表，不替换
        // url 字段放置完整堆栈信息,便于调试(对齐原项目 stackTraceToString)
        kinds.add(ExploreKind(title: 'ERROR:$e', url: stackTrace.toString()));
      }

      // 6. 保存到内存缓存（对应原项目 Line 86）
      _exploreKindsCache[exploreKindsKey] = kinds;

      return kinds;
    } finally {
      // 7. 释放锁
      myLock.complete();
      if (_mutexMap[bookSourceUrl] == myLock) {
        _mutexMap.remove(bookSourceUrl);
      }
    }
  }

  /// 获取发现页分类的 JSON 格式
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 107-112 (exploreKindsJson 函数)
  ///
  /// 返回: JSON 字符串
  Future<String> exploreKindsJson() async {
    final exploreKindsKey = _getExploreKindsKey();

    // 1. 从 ACache 获取（对应原项目 Line 109）
    final aCache = await _getACache();
    final cachedStr = await aCache.getAsString(exploreKindsKey);

    if (cachedStr != null && cachedStr.isNotEmpty && _isJsonArray(cachedStr)) {
      return cachedStr;
    }

    // 2. 如果 exploreUrl 本身就是 JSON 数组，直接返回（对应原项目 Line 110）
    final exploreUrl = this.exploreUrl;
    if (exploreUrl != null &&
        exploreUrl.isNotEmpty &&
        _isJsonArray(exploreUrl)) {
      return exploreUrl;
    }

    return '';
  }

  /// 清除发现页分类缓存
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 99-105 (clearExploreKindsCache 函数)
  Future<void> clearExploreKindsCache() async {
    final exploreKindsKey = _getExploreKindsKey();

    // 1. 清除 ACache 缓存（对应原项目 Line 102）
    final aCache = await _getACache();
    await aCache.remove(exploreKindsKey);

    // 2. 清除内存缓存（对应原项目 Line 103）
    _exploreKindsCache.remove(exploreKindsKey);
  }

  /// 判断字符串是否为 JSON 数组
  ///
  /// 对应原项目: StringExtensions.kt Line 62-66
  /// ```kotlin
  /// fun String?.isJsonArray(): Boolean =
  ///     this?.run {
  ///         val str = this.trim()
  ///         str.startsWith("[") && str.endsWith("]")
  ///     } ?: false
  /// ```
  static bool _isJsonArray(String str) {
    final trimmed = str.trim();
    return trimmed.startsWith('[') && trimmed.endsWith(']');
  }
}

/// BookSourcePart 扩展方法 - 对应原项目 BookSourceExtensions.kt 中的 BookSourcePart 扩展
///
/// 原项目在 BookSourceExtensions.kt 中为 BookSourcePart 定义了三个扩展方法:
/// - `exploreKinds()` (Line 37-39): 委托给 `getBookSource()!!.exploreKinds()`
/// - `clearExploreKindsCache()` (Line 91-97): 委托给 BookSource 的清理逻辑
/// - `getExploreKindsKey()` (Line 33-35, private): 委托给 BookSource 的同名私有方法
///
/// Flutter 实现说明:
/// - `exploreKinds()` 和 `clearExploreKindsCache()` 直接委托给对应的 BookSource 方法,
///   功能等价于原项目(原项目 clearExploreKindsCache 内部也是通过 exploreKindsKey
///   操作 aCache 和 exploreKindsMap,与 BookSource.clearExploreKindsCache 完全一致)
/// - 私有 `getExploreKindsKey()` 不单独实现,因为已被 clearExploreKindsCache 的
///   委托调用隐式覆盖(对齐原项目的私有可见性,不暴露额外 API)
extension BookSourcePartExtensions on BookSourcePart {
  /// 获取发现页分类列表
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 37-39
  /// ```kotlin
  /// suspend fun BookSourcePart.exploreKinds(): List<ExploreKind> {
  ///     return getBookSource()!!.exploreKinds()
  /// }
  /// ```
  ///
  /// 委托给 [BookSource.exploreKinds]。
  ///
  /// 对齐原项目 `!!` 语义: 若 `getBookSource()` 返回 null 抛异常
  /// (BookSourcePart 来自数据库视图,对应 BookSource 应存在)
  Future<List<ExploreKind>> exploreKinds() async {
    final source = await getBookSource();
    if (source == null) {
      throw StateError('BookSource not found for url: $bookSourceUrl');
    }
    return source.exploreKinds();
  }

  /// 求值发现页控件的 `viewName`（动态显示名），委托给 [BookSource.evalExploreUiJs]
  Future<String?> evalExploreUiJs(String js) async {
    final source = await getBookSource();
    if (source == null) return null;
    return source.evalExploreUiJs(js);
  }

  /// 后台预热发现页 JS worker，委托给 [BookSource.prewarmExploreWorker]
  void prewarmExploreWorker() {
    unawaited(
      getBookSource().then<void>((source) {
        source?.prewarmExploreWorker();
      }, onError: (Object _) {}),
    );
  }

  /// 批量求值 viewName，委托给 [BookSource.evalExploreUiJsBatch]
  Future<List<String?>> evalExploreUiJsBatch(List<String> scripts) async {
    final source = await getBookSource();
    if (source == null) return List<String?>.filled(scripts.length, null);
    return source.evalExploreUiJsBatch(scripts);
  }

  /// 清除发现页分类缓存
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 91-97
  /// ```kotlin
  /// suspend fun BookSourcePart.clearExploreKindsCache() {
  ///     withContext(Dispatchers.IO) {
  ///         val exploreKindsKey = getExploreKindsKey()
  ///         aCache.remove(exploreKindsKey)
  ///         exploreKindsMap.remove(exploreKindsKey)
  ///     }
  /// }
  /// ```
  ///
  /// 原项目通过私有 `getExploreKindsKey()` (委托 `getBookSource()!!.getExploreKindsKey()`)
  /// 获取缓存键后操作 aCache 和 exploreKindsMap。这与 [BookSource.clearExploreKindsCache]
  /// 的实现完全一致(同一 exploreKindsKey、同一 aCache、同一 exploreKindsMap),
  /// 因此这里直接委托给 `BookSource.clearExploreKindsCache()`。
  Future<void> clearExploreKindsCache() async {
    final source = await getBookSource();
    if (source == null) {
      throw StateError('BookSource not found for url: $bookSourceUrl');
    }
    return source.clearExploreKindsCache();
  }
}
