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
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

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

  /// 编成可跨 isolate 传递的普通列表
  ///
  /// 顺序即协议，主/worker 两侧必须一致（改这里要同步改 [fromMessage]）：
  /// 0 url / 1 method / 2 headers / 3 body / 4 timeoutMs / 5 followRedirects /
  /// 6 maxRedirects / 7 cookies / 8 proxy / 9 userAgent / 10 maxBodyBytes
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

  Isolate? _isolate;
  SendPort? _toWorker;
  Future<SendPort?>? _starting;
  final Map<int, Completer<SyncHttpResponse?>> _pending = {};
  int _nextId = 1;
  bool _spawnFailed = false;

  /// 最近一次失败的原因（worker 内的错误串，或主侧超时）
  String? lastError;

  /// 是否已跑在独立 isolate 上（诊断用）
  bool get isIsolated => _toWorker != null;

  Future<SendPort?> _ensureStarted() {
    if (_toWorker != null) return Future.value(_toWorker);
    if (_spawnFailed) return Future.value(null);
    return _starting ??= _start();
  }

  Future<SendPort?> _start() async {
    try {
      final receive = ReceivePort();
      _isolate = await Isolate.spawn(
        _workerMain,
        receive.sendPort,
        debugName: 'legava-http',
        errorsAreFatal: false,
      );
      // 第一条消息是 worker 的回信端口
      final port = await receive.first as SendPort;
      receive.close();
      _toWorker = port;
      if (kDebugMode) debugPrint('[SyncHttpWorker] 已启动专用 HTTP isolate');
      return port;
    } catch (e) {
      _spawnFailed = true;
      if (kDebugMode) {
        debugPrint('[SyncHttpWorker] isolate 启动失败，回落为阻塞调用: $e');
      }
      return null;
    }
  }

  /// 发起请求（异步；内部在 worker 里阻塞）
  Future<SyncHttpResponse?> request(SyncHttpRequest req) async {
    lastError = null;
    final port = await _ensureStarted();
    // 没有 worker（测试环境）→ 直接阻塞调用，语义一致
    if (port == null) {
      final r = _call(req);
      lastError = r == null ? (RustSyncHttp.lastError ?? '请求失败') : null;
      return r;
    }

    final id = _nextId++;
    final completer = Completer<SyncHttpResponse?>();
    _pending[id] = completer;

    final reply = ReceivePort();
    reply.listen((msg) {
      reply.close();
      _pending.remove(id)?.complete(_decodeReply(msg));
    });

    port.send([...req.toMessage(), reply.sendPort]);

    // 主侧兜底超时：worker 内的 Rust 请求有自己的 timeout，这里只防「回包丢了」
    final budget = (req.timeout ?? const Duration(seconds: 30)) +
        const Duration(seconds: 15);
    try {
      return await completer.future.timeout(budget);
    } on TimeoutException {
      _pending.remove(id);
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
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _toWorker = null;
    _pending.clear();
  }
}

/// worker isolate 主循环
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
SyncHttpResponse? _call(SyncHttpRequest req) => RustSyncHttp.request(
      req.url,
      method: req.method,
      headers: req.headers,
      body: req.body,
      timeout: req.timeout,
      followRedirects: req.followRedirects,
      maxRedirects: req.maxRedirects,
      cookies: req.cookies,
      proxy: req.proxy,
      userAgent: req.userAgent,
      maxBodyBytes: req.maxBodyBytes,
    );
