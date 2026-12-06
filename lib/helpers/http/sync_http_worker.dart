/// 书源请求的**唯一出口**（Rust 单栈）
///
/// 为什么需要 worker isolate：
///
/// `RustSyncHttp.request` 是阻塞式 FFI。`java.ajax` 可以在 JS isolate 里直接阻塞
/// （那是独立线程，卡住不影响 UI），但书源主流程跑在**主 isolate**上，直接调
/// 会把界面冻住。这里把阻塞调用挪进一个专用 isolate，主侧只 await 端口消息。
///
/// 为什么必须和 `java.ajax` 用同一个栈：
///
/// 部分站点（如 zzbook.net，`server: 99cache`）把防爬 token 绑在**铸造它的
/// TLS 指纹**上。`java.ajax` 走 Rust/rustls 铸 token，页面请求若走 Dio/dart:io，
/// 指纹不同 → 服务端判 token 无效 → 回壳页 → 列表恒为 0，且**没有任何日志**。
/// 两边都走同一个 Rust 库、同一份 rustls 配置，指纹才一致。
///
/// cookie 也天然一致：Rust 侧的 jar 是进程级静态，跨 isolate 共享
/// （见 `test/perf/rust_cookie_isolate_test.dart`）。
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:legava/helpers/config/app_config.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import '../../utils/http_header_utils.dart';
import '../../utils/sync_http_rust.dart';

/// 一次请求的参数（主 → worker）
class SyncHttpRequest {
  const SyncHttpRequest({
    required this.url,
    this.method = 'GET',
    this.headers,
    this.body,
    this.timeout,
    this.followRedirects,
    this.maxRedirects,
    this.cookies,
    this.proxy,
    this.userAgent,
    this.maxBodyBytes,
    this.cancelId,
    this.dnsIp,
  });

  final String url;
  final String method;
  final Map<String, String>? headers;
  final List<int>? body;
  final Duration? timeout;
  final bool? followRedirects;
  final int? maxRedirects;
  final bool? cookies;
  final String? proxy;
  final String? userAgent;
  final int? maxBodyBytes;

  /// 自定义 DNS 解析结果（URL option 的 `dnsIp` / `resolveIp`）
  final String? dnsIp;

  /// 取消句柄（可选）。Rust 侧按它注册 AtomicBool，
  /// 主 isolate 调 `RustSyncHttp.cancelRequest(id)` 即可中断读响应体。
  final int? cancelId;

  /// 编成可跨 isolate 传递的普通列表
  ///
  /// 顺序即协议，主/worker 两侧必须一致（改这里要同步改 [fromMessage]）：
  /// 0 url / 1 method / 2 headers / 3 body / 4 timeoutMs / 5 followRedirects /
  /// 6 maxRedirects / 7 cookies / 8 proxy / 9 userAgent / 10 maxBodyBytes /
  /// 11 cancelId / 12 dnsIp
  List<Object?> toMessage() => [
    url,
    method,
    headers,
    body == null ? null : Uint8List.fromList(body!),
    timeout?.inMilliseconds,
    followRedirects,
    maxRedirects,
    cookies,
    proxy,
    userAgent,
    maxBodyBytes,
    cancelId,
    dnsIp,
  ];

  static SyncHttpRequest fromMessage(List<Object?> m) {
    final body = m[3];
    final timeoutMs = m[4];
    return SyncHttpRequest(
      url: m[0] as String,
      method: m[1] as String? ?? 'GET',
      headers: (m[2] as Map?)?.cast<String, String>(),
      body: body is Uint8List ? body : null,
      timeout: timeoutMs is int ? Duration(milliseconds: timeoutMs) : null,
      followRedirects: m[5] as bool?,
      maxRedirects: m[6] as int?,
      cookies: m[7] as bool?,
      proxy: m[8] as String?,
      userAgent: m[9] as String?,
      maxBodyBytes: m[10] as int?,
      cancelId: m.length > 11 ? m[11] as int? : null,
      dnsIp: m.length > 12 ? m[12] as String? : null,
    );
  }
}

/// 专用 HTTP isolate
///
/// 单例、懒启动。启动失败（例如 flutter_test 环境不允许 spawn）时回落为
/// **在当前 isolate 阻塞调用**——测试里没有 UI 可冻，语义仍然正确。
class SyncHttpWorker {
  SyncHttpWorker._();

  static final SyncHttpWorker instance = SyncHttpWorker._();

  final List<Isolate> _isolates = [];
  final List<SendPort> _workerPorts = [];

  /// 每个 worker 当前排队/在途的请求数（回包时递减）
  final List<int> _inFlight = [];
  int _nextWorker = 0;
  Future<List<SendPort>>? _starting;
  final Map<int, Completer<SyncHttpResponse?>> _pending = {};
  int _nextId = 1;
  bool _spawnFailed = false;

  /// 扩容中的 spawn 序号与「是否正在扩容」标记
  ///
  /// worker 按需增长：首批 2 个够跑书源规则，封面批量请求到来时再补。
  /// 一次性 spawn 12 个会和同期的 JS worker isolate 争抢启动时间，
  /// 实测能把 JS worker 的 15s ready 超时（isolate build + QuickJS 引擎）
  /// 顶爆，点击发现分类后白等十几秒。
  int _nextSpawnIndex = 1;
  bool _growing = false;

  /// worker isolate 数量
  ///
  /// 单个 worker 的主循环是「取一条消息 → 阻塞 FFI 请求 → 回包」，
  /// 同一时刻只处理一条请求。封面列表一次要加载十几张，
  /// worker 少就会串行排队，总耗时 = 张数 ÷ 并发数 × 单张耗时。
  ///
  /// 实测（18 张真实封面、全部 200）：
  ///   4 worker → 9.1s（p50 4.5s）；12 worker → 5.0s（p50 2.7s）。
  /// Rust 侧信号量是 16，这里取 12 留一点余量给书源规则请求。
  static const int _poolSize = 12;

  /// 首批放行的 worker 数（本端启动策略）
  ///
  /// 历史两端都踩过坑：
  /// - 等全部 12 个就绪才放行请求：慢机器（ isolate 建栈 + 加载原生符号
  ///   很重）实测预热 29699ms，第一笔发现页请求跟着干等，条目一直转圈；
  /// - 只等 1 个就放行：同一批封面请求全堆在唯一 worker 上，实测 12 张
  ///   从稳态 273ms 劣化到 1567ms。
  ///
  /// 折中：首批 1 个就绪即放行，余下按请求压力按需扩容（翻倍到 12）。
  ///
  /// 慢机器上单个 isolate 建栈约 2.5s，首批 2 个要 5s；启动后立刻进
  /// 发现页时这 5s 会直接变成白等。首批 1 个把冷启动等待减半，第二笔
  /// 请求（封面批量加载几乎必然触发）会立刻把池扩到 2，之后继续翻倍。
  static const int _initialWorkers = 1;

  /// 最近一次失败的原因（worker 内的错误串，或主侧超时）
  String? lastError;

  /// 是否已跑在独立 isolate 上（诊断用）
  bool get isIsolated => _workerPorts.isNotEmpty;

  /// 当前已就绪的 worker 数（诊断 / 测试用）
  int get poolSize => _workerPorts.length;

  Future<List<SendPort>> _ensureStarted() {
    if (_workerPorts.isNotEmpty) return Future.value(_workerPorts);
    if (_spawnFailed) return Future.value(const []);
    return _starting ??= _start();
  }

  Future<_WorkerHandle> _spawnOne(int i) async {
    final receive = ReceivePort();
    final isolate = await Isolate.spawn(
      _workerMain,
      receive.sendPort,
      debugName: 'legava-http-$i',
      errorsAreFatal: false,
    );
    final port = await receive.first as SendPort;
    receive.close();
    return _WorkerHandle(isolate, port);
  }

  Future<List<SendPort>> _start() async {
    // 分批启动：首批就绪即可发请求，余下的并行补齐。
    //
    // 旧的「等全部 12 个就绪」在慢机器上实测要 29699ms（isolate 建栈 +
    // 加载原生符号），发现页第一笔书源请求跟着干等这么久，表现为条目
    // 长时间转圈；而「只等 1 个」又会让首批封面全堆在同一 worker 上。
    // 这里取 _initialWorkers 个作为折中，并且 worker 一就绪就加入共享
    // 列表，后续请求立刻能分散过去。
    final ready = Completer<List<SendPort>>();
    final staged = <_WorkerHandle>[];
    var joined = 0;
    var released = false;

    void addToPool(_WorkerHandle h) {
      _isolates.add(h.isolate);
      _workerPorts.add(h.port);
      _inFlight.add(0);
    }

    void publishStaged() {
      for (final h in staged) {
        addToPool(h);
      }
      staged.clear();
    }

    void release() {
      if (released) return;
      released = true;
      publishStaged();
      if (!ready.isCompleted) ready.complete(_workerPorts);
    }

    void onJoined(_WorkerHandle h) {
      staged.add(h);
      _spawnFailed = false;
      joined++;
      if (released) {
        publishStaged();
      } else if (joined >= _initialWorkers) {
        release();
      }
    }

    void onSpawnError(int i, Object e) {
      if (kDebugMode) {
        debugPrint('[SyncHttpWorker] isolate $i 启动失败: $e');
      }
      // 首批只活下来一部分时不要把请求继续卡在 quorum 上
      if (!released && joined > 0) release();
    }

    for (var i = 0; i < _initialWorkers; i++) {
      final index = i;
      unawaited(
        _spawnOne(index)
            .then(onJoined, onError: (Object e) => onSpawnError(index, e)),
      );
    }

    // 一个 worker 都起不来时不能让请求永久挂在 ready.future 上；
    // 超时后返回空列表，request() 会回落到主 isolate 阻塞调用。
    final timer = Timer(const Duration(seconds: 15), release);
    try {
      final ports = await ready.future;
      if (ports.isEmpty) _spawnFailed = true;
      return ports;
    } finally {
      timer.cancel();
    }
  }

  /// 启动时后台预热首批 1 个 worker。
  ///
  /// 慢机器上单个 isolate 建栈实测约 2.5s（2 个要 5s）。之前一次性
  /// 预热 12 个要 29.7s，而且首屏请求共用同一个 Future，反而拖慢
  /// 发现页；现在只预热首批 1 个，冷启动后立刻点标签也只需等约
  /// 2.5s，其余 worker 按并发压力扩容。
  Future<void> prewarm() async {
    if (_workerPorts.isNotEmpty || _spawnFailed) return;
    await _ensureStarted();
  }

  /// 按需扩容：只在「在途数已经超过 worker 数」（即有请求排队）时补，
  /// 且一次最多翻倍。
  ///
  /// 首批 1 个足够跑第一笔书源规则；第二笔请求开始排队，立刻补到 2，
  /// 封面批量并发再快速补到 4、8、12。用 `>` 而不是 `>=` 是为了避免
  /// 单笔请求也触发扩容，让冷启动只付 1 个 isolate 的建栈成本。
  void _maybeGrowPool() {
    if (_growing || _workerPorts.length >= _poolSize) return;
    var busy = 0;
    for (final n in _inFlight) {
      busy += n;
    }
    if (busy <= _workerPorts.length) return;

    _growing = true;
    var add = _poolSize - _workerPorts.length;
    if (add > _workerPorts.length) add = _workerPorts.length;
    final futures = <Future<void>>[];
    for (var i = 0; i < add; i++) {
      final index = _nextSpawnIndex++;
      futures.add(
        _spawnOne(index).then<void>(
          (h) {
            _isolates.add(h.isolate);
            _workerPorts.add(h.port);
            _inFlight.add(0);
            _spawnFailed = false;
          },
          onError: (Object e) {
            if (kDebugMode) {
              debugPrint('[SyncHttpWorker] isolate $index 启动失败: $e');
            }
          },
        ),
      );
    }
    unawaited(
      Future.wait(futures).whenComplete(() {
        _growing = false;
        // 扩容期间可能又堆积了更多请求（封面批量加载），醒来后再看
        // 一眼在途数，必要时继续翻倍，避免池一直停在 2 个。
        _maybeGrowPool();
      }),
    );
  }

  /// 发起请求（异步；内部在 worker 里阻塞）
  Future<SyncHttpResponse?> request(SyncHttpRequest req) async {
    // 自定义 Hosts 可以在设置页 / 备份恢复里随时变化；这里是主 isolate
    // 侧的统一请求入口，同步一次即可覆盖所有 worker（Rust 状态进程级共享）。
    // setCustomHosts 内部按值去重，实际 FFI 调用只在配置变化时发生。
    // AppConfig 未初始化时（部分单元测试只搭 HTTP 栈）跳过：hosts 默认为空，
    // 不影响请求语义，也不能让「读配置」把整条 HTTP 链路弄挂。
    try {
      RustSyncHttp.setCustomHosts(AppConfig.instance.customHosts);
    } catch (_) {
      // 配置未初始化：保持原生侧现有值
    }
    lastError = null;
    final ports = await _ensureStarted();
    // 没有 worker（测试环境）→ 直接阻塞调用，语义一致
    if (ports.isEmpty) {
      final r = _call(req);
      lastError = r == null ? (RustSyncHttp.lastError ?? '请求失败') : null;
      return r;
    }
    // 兜底：极端情况下（部分 spawn 成功）长度可能不一致，按 ports 补齐，
    // 否则下面的 _inFlight[workerIndex] 会越界。
    while (_inFlight.length < ports.length) {
      _inFlight.add(0);
    }

    // 选**最闲**的 worker，而不是简单轮询。
    // 轮询的问题：某个 worker 被一张 60s 超时的图卡住时，仍会持续收到新请求，
    // 这些请求全部排在它后面（队头阻塞）。实测 4 个慢请求能让 12 个快请求
    // 从 26ms 变成 2914ms。按在途数挑可以把新请求送到空闲 worker。
    var workerIndex = 0;
    for (var i = 1; i < _inFlight.length; i++) {
      if (_inFlight[i] < _inFlight[workerIndex]) workerIndex = i;
    }
    // 全都一样忙时仍轮转，避免总压在第一个上
    if (_inFlight.isNotEmpty &&
        _inFlight[workerIndex] == _inFlight[_nextWorker % _inFlight.length]) {
      workerIndex = _nextWorker % _inFlight.length;
    }
    _nextWorker++;
    _inFlight[workerIndex]++;
    // 全忙才扩容：首批请求跑书源规则时不会一次拉起 10 个 isolate，
    // 给同期的 JS worker 留出启动窗口；封面并发到来时再快速补齐。
    _maybeGrowPool();
    final port = ports[workerIndex];

    final id = _nextId++;
    final completer = Completer<SyncHttpResponse?>();
    _pending[id] = completer;

    final reply = ReceivePort();
    reply.listen((msg) {
      // 超时后迟到的回包不能再递减在途计数，否则「最闲 worker」判断失真。
      final pending = _pending.remove(id);
      if (pending == null) {
        reply.close();
        return;
      }
      reply.close();
      _inFlight[workerIndex] = (_inFlight[workerIndex] - 1).clamp(0, 1 << 30);
      pending.complete(_decodeReply(msg));
    });

    port.send([...req.toMessage(), reply.sendPort]);

    // 主侧兜底超时：worker 内的 Rust 请求有自己的 timeout，这里只防「回包丢了」
    final budget =
        (req.timeout ?? const Duration(seconds: 30)) +
        const Duration(seconds: 15);
    try {
      return await completer.future.timeout(budget);
    } on TimeoutException {
      final pending = _pending.remove(id);
      if (pending != null) {
        reply.close();
        _inFlight[workerIndex] = (_inFlight[workerIndex] - 1).clamp(0, 1 << 30);
      }
      lastError = '请求超时（主侧兜底）: ${req.url}';
      if (kDebugMode) debugPrint('[SyncHttpWorker] $lastError');
      return null;
    }
  }

  SyncHttpResponse? _decodeReply(Object? msg) {
    if (msg is! List) {
      lastError = '回包格式异常';
      return null;
    }
    final error = msg[0] as String?;
    if (error != null) {
      lastError = error;
      return null;
    }
    final code = msg[1] as int;
    final data = msg[2] as TransferableTypedData?;
    final headersText = msg[3] as String? ?? '';
    final finalUrl = msg[4] as String? ?? '';
    final redirected = msg[5] as bool? ?? false;
    return SyncHttpResponse(
      code,
      data == null ? Uint8List(0) : data.materialize().asUint8List(),
      RustSyncHttp.parseHeaders(headersText),
      finalUrl: finalUrl,
      redirected: redirected,
      rawHeaders: headersText,
    );
  }

  void dispose() {
    for (final isolate in _isolates) {
      isolate.kill(priority: Isolate.immediate);
    }
    _isolates.clear();
    _workerPorts.clear();
    _pending.clear();
  }
}

/// worker isolate 主循环
class _WorkerHandle {
  const _WorkerHandle(this.isolate, this.port);
  final Isolate isolate;
  final SendPort port;
}

Future<void> _workerMain(SendPort sendPort) async {
  final receive = ReceivePort();
  sendPort.send(receive.sendPort);
  await for (final raw in receive) {
    if (raw is! List || raw.isEmpty) continue;
    // 每个请求带自己的回信端口，不需要按 id 分发
    final reply = raw.last as SendPort;
    try {
      final req = SyncHttpRequest.fromMessage(raw.sublist(0, raw.length - 1));
      final r = _call(req);
      if (r == null) {
        reply.send([RustSyncHttp.lastError ?? '请求失败']);
      } else {
        reply.send([
          null,
          r.code,
          TransferableTypedData.fromList([r.bodyBytes]),
          r.headers.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
          r.finalUrl,
          r.redirected,
        ]);
      }
    } catch (e) {
      reply.send(['$e']);
    }
  }
}

/// 真正发起阻塞请求（worker 内与回落路径共用）
/// 清理请求头（值非法会让整个请求失败，见 [sanitizeHeaderValue]）
Map<String, String>? sanitizeHeaders(Map<String, String>? headers) {
  if (headers == null || headers.isEmpty) return headers;
  var changed = false;
  final out = <String, String>{};
  headers.forEach((key, value) {
    final cleaned = sanitizeHeaderValue(value);
    if (cleaned != value) changed = true;
    out[key] = cleaned;
  });
  return changed ? out : headers;
}

SyncHttpResponse? _call(SyncHttpRequest req) => RustSyncHttp.request(
  req.url,
  method: req.method,
  // 头值兜底清理：书源 URL 带 `##变体名` 时会被当成 Referer 传下来，
  // Rust 层遇到非法头值会整条拒绝（Bad Header），图片直接加载失败。
  headers: sanitizeHeaders(req.headers),
  body: req.body,
  timeout: req.timeout,
  followRedirects: req.followRedirects,
  maxRedirects: req.maxRedirects,
  cookies: req.cookies,
  proxy: req.proxy,
  userAgent: req.userAgent,
  maxBodyBytes: req.maxBodyBytes,
  cancelId: req.cancelId,
  dnsIp: req.dnsIp,
);

// ==================== 流式下载 ====================

/// 一次流式下载的结果
class RustDownloadResult {
  const RustDownloadResult(this.ok, [this.error]);
  final bool ok;
  final String? error;
}

/// 可取消的下载句柄
///
/// 取消**不需要经过 worker**：Rust 侧的取消标志是进程级共享的，主 isolate
/// 直接翻一下就行，即使 worker 正阻塞在 socket 上也能立刻生效。
class RustDownload {
  RustDownload._(this._done, this._idRef);

  final Future<RustDownloadResult> _done;
  final _StreamIdRef _idRef;

  /// 完成（成功/失败/取消都会完成，用 [RustDownloadResult.ok] 区分）
  Future<RustDownloadResult> get done => _done;

  /// 请求取消（下一次 read 会返回取消，句柄随即关闭）
  void cancel() {
    final id = _idRef.value;
    if (id != null) RustSyncHttp.cancelStream(id);
  }
}

class _StreamIdRef {
  int? value;
}

extension SyncHttpWorkerDownload on SyncHttpWorker {
  /// 边下边写盘（独立 isolate，不占主 isolate、也不占请求 worker）
  ///
  /// 为什么每次下载单独开 isolate：worker 是单线程的，一个几十 MB 的下载会把
  /// 后续的书源请求全部堵在队列里。
  RustDownload startDownload({
    required String url,
    required String path,
    Map<String, String>? headers,
    Duration? timeout,
    String? proxy,
    void Function(int received, int total)? onProgress,
  }) {
    final receive = ReceivePort();
    final idRef = _StreamIdRef();
    final completer = Completer<RustDownloadResult>();

    receive.listen((msg) {
      if (msg is! List || msg.isEmpty) return;
      final tag = msg[0];
      switch (tag) {
        case 'open':
          idRef.value = msg[1] as int;
          onProgress?.call(0, msg[2] as int? ?? -1);
          break;
        case 'p':
          onProgress?.call(msg[1] as int, msg[2] as int? ?? -1);
          break;
        case 'done':
          receive.close();
          if (!completer.isCompleted) {
            completer.complete(
              RustDownloadResult(msg[1] as bool, msg[2] as String?),
            );
          }
          break;
      }
    });

    unawaited(
      Isolate.spawn(_downloadMain, [
        receive.sendPort,
        url,
        path,
        headers,
        timeout?.inMilliseconds,
        proxy,
      ]).catchError((Object e) {
        receive.close();
        if (!completer.isCompleted) {
          completer.complete(RustDownloadResult(false, '$e'));
        }
        return Isolate.current;
      }),
    );

    return RustDownload._(completer.future, idRef);
  }
}

/// 下载 isolate 主体
Future<void> _downloadMain(List<Object?> args) async {
  final reply = args[0] as SendPort;
  final url = args[1] as String;
  final path = args[2] as String;
  final headers = (args[3] as Map?)?.cast<String, String>();
  final timeoutMs = args[4] as int?;
  final proxy = args[5] as String?;

  final stream = RustSyncHttp.openStream(
    url,
    headers: headers,
    timeout: timeoutMs == null ? null : Duration(milliseconds: timeoutMs),
    proxy: proxy,
  );
  if (stream == null) {
    reply.send(['done', false, RustSyncHttp.lastError ?? '打开失败']);
    return;
  }

  reply.send(['open', stream.id, stream.totalBytes]);

  // 4xx/5xx：把正文当作错误信息带回去，别把错误页写成书
  if (stream.status < 200 || stream.status >= 300) {
    stream.close();
    reply.send(['done', false, 'HTTP ${stream.status}']);
    return;
  }

  IOSink? openSink;
  try {
    final file = File(path);
    await file.parent.create(recursive: true);
    final sink = file.openWrite();
    openSink = sink;

    var received = 0;
    while (true) {
      final chunk = stream.read();
      if (chunk == null) {
        await sink.flush();
        await sink.close();
        openSink = null;
        reply.send(['done', false, RustSyncHttp.lastError ?? '读取中断（已取消？）']);
        return;
      }
      if (chunk.isEmpty) break;
      sink.add(chunk);
      received += chunk.length;
      reply.send(['p', received, stream.totalBytes]);
    }

    await sink.flush();
    await sink.close();
    openSink = null;
    reply.send(['done', true, null]);
  } catch (e) {
    reply.send(['done', false, '$e']);
  } finally {
    try {
      await openSink?.close();
    } catch (_) {}
    stream.close();
  }
}

// ==================== 流式读取（图片进度用） ====================

extension SyncHttpWorkerStream on SyncHttpWorker {
  /// 流式读取整个响应体，边读边回调进度
  ///
  /// 与 [SyncHttpWorker.request] 的区别：后者一次性返回，拿不到中间进度。
  /// 与 `RustSyncHttp.openStream` 的区别：那个是阻塞 FFI，在 UI isolate 上
  /// 调用会把界面冻住（图片服务器慢时表现为「封面一直不显示」）。
  ///
  /// 每次调用单独开一个 isolate——读流是阻塞的，放进共享 worker 会把后续
  /// 请求堵在队列里。只有需要进度的调用方（条漫阅读器）才走这里，
  /// 普通封面用 [SyncHttpWorker.request] 即可。
  Future<Uint8List?> fetchStream({
    required String url,
    Map<String, String>? headers,
    Duration? timeout,
    String? proxy,
    void Function(int cumulativeBytes, int totalBytes)? onChunk,
  }) {
    final receive = ReceivePort();
    final completer = Completer<Uint8List?>();
    final builder = BytesBuilder(copy: false);
    var total = -1;

    receive.listen((msg) {
      if (msg is! List || msg.isEmpty) return;
      switch (msg[0]) {
        case 'open':
          total = msg[1] as int? ?? -1;
          break;
        case 'c':
          final data = msg[1] as TransferableTypedData;
          final bytes = data.materialize().asUint8List();
          builder.add(bytes);
          onChunk?.call(builder.length, total);
          break;
        case 'done':
          receive.close();
          final ok = msg[1] as bool;
          if (ok) {
            if (!completer.isCompleted) completer.complete(builder.takeBytes());
          } else {
            lastError = msg[2] as String? ?? '读取失败';
            if (!completer.isCompleted) completer.complete(null);
          }
          break;
      }
    });

    unawaited(
      Isolate.spawn(_streamMain, [
        receive.sendPort,
        url,
        headers,
        timeout?.inMilliseconds,
        proxy,
      ]).catchError((Object e) {
        receive.close();
        lastError = '$e';
        if (!completer.isCompleted) completer.complete(null);
        return Isolate.current;
      }),
    );

    return completer.future;
  }
}

Future<void> _streamMain(List<Object?> args) async {
  final reply = args[0] as SendPort;
  final url = args[1] as String;
  final headers = (args[2] as Map?)?.cast<String, String>();
  final timeoutMs = args[3] as int?;
  final proxy = args[4] as String?;

  final stream = RustSyncHttp.openStream(
    url,
    headers: headers,
    timeout: timeoutMs == null ? null : Duration(milliseconds: timeoutMs),
    proxy: proxy,
  );
  if (stream == null) {
    reply.send(['done', false, RustSyncHttp.lastError ?? '打开失败']);
    return;
  }
  if (stream.status < 200 || stream.status >= 300) {
    final status = stream.status;
    stream.close();
    reply.send(['done', false, 'HTTP $status']);
    return;
  }

  reply.send(['open', stream.totalBytes]);
  try {
    while (true) {
      final chunk = stream.read();
      if (chunk == null) {
        reply.send(['done', false, RustSyncHttp.lastError ?? '读取中断（已取消？）']);
        return;
      }
      if (chunk.isEmpty) break;
      reply.send([
        'c',
        TransferableTypedData.fromList([chunk]),
      ]);
    }
    reply.send(['done', true, null]);
  } catch (e) {
    reply.send(['done', false, '$e']);
  } finally {
    stream.close();
  }
}
