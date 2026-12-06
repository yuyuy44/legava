/// MCP Streamable HTTP / SSE 传输层
///
/// 对应 MCP 规范 2025-03-26 的 Streamable HTTP：
/// - `POST /mcp`：客户端发 JSON-RPC；服务端可回 `application/json`（单条）
///   或 `text/event-stream`（流式，可夹带进度通知）
/// - `GET /mcp` + `Accept: text/event-stream`：建立 SSE 长连接，服务端据此
///   推送 server → client 的消息（通知、请求）
/// - `Mcp-Session-Id`：服务端在 `initialize` 响应里下发，客户端后续带回
///
/// 兼容策略：**只有客户端 `Accept` 明确包含 `text/event-stream` 才走 SSE**，
/// 其余请求仍返回 `application/json`，老客户端行为完全不变。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// SSE 帧编码（`event` 为空时只发 data）
String encodeSseFrame({String? event, required String data}) {
  final buffer = StringBuffer();
  if (event != null && event.isNotEmpty) {
    buffer.write('event: $event\n');
  }
  // 多行 data 需要逐行加前缀，否则客户端会把第二行当新字段
  for (final line in data.split('\n')) {
    buffer.write('data: $line\n');
  }
  buffer.write('\n');
  return buffer.toString();
}

/// SSE 心跳（注释行，客户端会忽略）
const String sseHeartbeat = ': ping\n\n';

/// `Accept` 头是否要求 SSE
///
/// 只认 `text/event-stream`；`*/*` 不算——MCP 客户端默认会带 `*/*`，
/// 若把 `*/*` 也当 SSE，会让原本走 JSON 的客户端收不到期望的响应体。
bool acceptsEventStream(String? acceptHeader) {
  if (acceptHeader == null || acceptHeader.isEmpty) return false;
  return acceptHeader.toLowerCase().contains('text/event-stream');
}

/// 生成会话 ID（32 位十六进制，无依赖、可预测长度）
String newMcpSessionId([Random? random]) {
  final rnd = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(rnd.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// 一条 SSE 长连接
class McpSseSession {
  McpSseSession._(this.id, this._controller, this._heartbeat);

  final String id;
  final StreamController<List<int>> _controller;
  Timer? _heartbeat;
  bool _closed = false;

  bool get isClosed => _closed;

  /// 响应体流（交给 shelf）
  Stream<List<int>> get stream => _controller.stream;

  /// 推送一条 JSON-RPC 消息
  bool send(Object? payload) {
    if (_closed) return false;
    try {
      _controller.add(utf8.encode(encodeSseFrame(data: jsonEncode(payload))));
      return true;
    } catch (_) {
      return false;
    }
  }

  void _ping() {
    if (_closed) return;
    try {
      _controller.add(utf8.encode(sseHeartbeat));
    } catch (_) {
      // 连接已断，交给 close 处理
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _heartbeat?.cancel();
    _heartbeat = null;
    try {
      await _controller.close();
    } catch (_) {
      // 已关闭
    }
  }

  static McpSseSession create({
    String? sessionId,
    Duration heartbeatInterval = const Duration(seconds: 25),
  }) {
    final controller = StreamController<List<int>>();
    final session = McpSseSession._(
      sessionId ?? newMcpSessionId(),
      controller,
      null,
    );
    // 立即发一行注释，让客户端尽早确认连接已建立
    controller.add(utf8.encode(': connected ${session.id}\n\n'));
    session._heartbeat = Timer.periodic(
      heartbeatInterval,
      (_) => session._ping(),
    );
    return session;
  }
}

/// 把一条 SSE 会话挂到原生 [HttpResponse] 上
///
/// 这是产品服务与集成测试**共用的真实写出路径**：shelf 的
/// `Response.ok(stream)` 不暴露 flush，小帧会滞留在缓冲里，客户端表现为
/// 「连上了但收不到消息」，所以 MCP 端点必须走原生响应。
///
/// 两个关键点：
/// - `bufferOutput = false` + 每次 `flush()`，保证逐帧即时送达；
/// - `response.done` 只负责注销会话，**不 cancel 流订阅**——缓冲关闭时
///   done 可能早于首帧投递完成，取消订阅会让 connected 帧丢失。
void attachSseResponse(
  HttpResponse response,
  McpSseSession session, {
  String? origin,
}) {
  response.bufferOutput = false;
  response.statusCode = 200;
  response.headers.set('content-type', 'text/event-stream');
  response.headers.set('cache-control', 'no-cache');
  response.headers.set('connection', 'keep-alive');
  response.headers.set('mcp-session-id', session.id);
  if (origin != null && origin.isNotEmpty) {
    response.headers.set('access-control-allow-origin', origin);
    response.headers.set('access-control-expose-headers', 'mcp-session-id');
    response.headers.set('vary', 'Origin');
  }

  session.stream.listen(
    (data) {
      try {
        response.add(data);
        unawaited(response.flush().catchError((_) {}));
      } catch (_) {
        // 连接已断
      }
    },
    onError: (_) {},
    onDone: () {
      try {
        unawaited(response.close().catchError((_) {}));
      } catch (_) {
        // 已关闭
      }
    },
  );

  unawaited(
    response.done.catchError((_) {}).whenComplete(() {
      unawaited(McpSseHub.close(session.id));
    }),
  );
}

/// 活跃 SSE 会话表（服务端主动推送的出口）
class McpSseHub {
  McpSseHub._();

  static final Map<String, McpSseSession> _sessions = <String, McpSseSession>{};

  /// 当前连接数
  static int get count => _sessions.length;

  /// 注册一条连接
  static McpSseSession open({
    Duration heartbeatInterval = const Duration(seconds: 25),
  }) {
    final session = McpSseSession.create(heartbeatInterval: heartbeatInterval);
    _sessions[session.id] = session;
    return session;
  }

  /// 用客户端已有的 MCP session id 注册 SSE 连接。
  ///
  /// Streamable HTTP 客户端在 initialize 后拿到 id，建立 GET SSE 时会带回；
  /// 复用同一个 id 才能让 POST 请求的进度定向推回该连接。
  static McpSseSession openWithId(
    String sessionId, {
    Duration heartbeatInterval = const Duration(seconds: 25),
  }) {
    final existing = _sessions[sessionId];
    if (existing != null && !existing.isClosed) return existing;
    final session = McpSseSession.create(
      sessionId: sessionId,
      heartbeatInterval: heartbeatInterval,
    );
    _sessions[sessionId] = session;
    return session;
  }

  /// 定向推送给一条 SSE 会话（用于按请求会话路由进度通知）。
  static bool send(String sessionId, Object? payload) =>
      _sessions[sessionId]?.send(payload) ?? false;

  /// 会话是否存在。
  static bool has(String sessionId) => _sessions.containsKey(sessionId);

  /// 注销并关闭
  static Future<void> close(String id) async {
    final session = _sessions.remove(id);
    await session?.close();
  }

  /// 推送给所有连接（用于工具列表变更、日志通知等 server → client 消息）
  static int broadcast(Object? payload) {
    var sent = 0;
    for (final session in List<McpSseSession>.from(_sessions.values)) {
      if (session.send(payload)) sent++;
    }
    return sent;
  }

  /// 仅测试使用：清空所有连接
  static Future<void> resetForTest() async {
    final sessions = List<McpSseSession>.from(_sessions.values);
    _sessions.clear();
    for (final session in sessions) {
      await session.close();
    }
  }
}
