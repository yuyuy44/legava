import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/web/mcp/mcp_sse.dart';

/// MCP Streamable HTTP / SSE 传输层
void main() {
  group('帧编码', () {
    test('单行 data', () {
      expect(encodeSseFrame(data: '{"a":1}'), 'data: {"a":1}\n\n');
    });

    test('带 event 名', () {
      expect(
        encodeSseFrame(event: 'message', data: '{}'),
        'event: message\ndata: {}\n\n',
      );
    });

    test('多行 data 逐行加前缀（否则客户端会把第二行当新字段）', () {
      expect(
        encodeSseFrame(data: 'a\nb'),
        'data: a\ndata: b\n\n',
      );
    });

    test('心跳是注释行', () {
      expect(sseHeartbeat, ': ping\n\n');
      expect(sseHeartbeat.startsWith(':'), isTrue);
    });
  });

  group('Accept 判定', () {
    test('包含 text/event-stream 才走 SSE', () {
      expect(acceptsEventStream('text/event-stream'), isTrue);
      expect(
        acceptsEventStream('application/json, text/event-stream'),
        isTrue,
      );
      expect(acceptsEventStream('TEXT/EVENT-STREAM'), isTrue);
    });

    test('*/* 与空值不算，保证老客户端仍走 JSON', () {
      expect(acceptsEventStream('*/*'), isFalse);
      expect(acceptsEventStream('application/json'), isFalse);
      expect(acceptsEventStream(null), isFalse);
      expect(acceptsEventStream(''), isFalse);
    });
  });

  group('会话 ID', () {
    test('32 位十六进制且可重复生成不同值', () {
      final a = newMcpSessionId();
      final b = newMcpSessionId();
      expect(a.length, 32);
      expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(a), isTrue);
      expect(a, isNot(b));
    });
  });

  group('McpSseSession', () {
    test('创建后立即收到 connected 注释，send 发出 message 帧', () async {
      final session = McpSseSession.create(
        heartbeatInterval: const Duration(hours: 1),
      );
      final frames = <String>[];
      final sub = session.stream.listen(
        (data) => frames.add(utf8.decode(data)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(frames.first, startsWith(': connected '));

      expect(session.send({'jsonrpc': '2.0', 'method': 'notifications/x'}), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(frames.last, contains('data: '));
      expect(frames.last, contains('notifications/x'));

      await sub.cancel();
      await session.close();
    });

    test('关闭后 send 返回 false，重复 close 安全', () async {
      final session = McpSseSession.create(
        heartbeatInterval: const Duration(hours: 1),
      );
      session.stream.listen((_) {});
      await session.close();
      expect(session.isClosed, isTrue);
      expect(session.send({'a': 1}), isFalse);
      await session.close();
    });
  });

  group('McpSseHub', () {
    tearDown(() => McpSseHub.resetForTest());

    test('open 后可统计、broadcast 到所有连接', () async {
      final s1 = McpSseHub.open(heartbeatInterval: const Duration(hours: 1));
      final s2 = McpSseHub.open(heartbeatInterval: const Duration(hours: 1));
      final got = <String>[];
      final subs = [
        s1.stream.listen((d) => got.add(utf8.decode(d))),
        s2.stream.listen((d) => got.add(utf8.decode(d))),
      ];
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(McpSseHub.count, 2);

      final sent = McpSseHub.broadcast({'jsonrpc': '2.0', 'method': 'x'});
      expect(sent, 2);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(got.where((f) => f.contains('"method":"x"')).length, 2);

      for (final sub in subs) {
        await sub.cancel();
      }
    });

    test('close 后从表里移除', () async {
      final session = McpSseHub.open(
        heartbeatInterval: const Duration(hours: 1),
      );
      final sub = session.stream.listen((_) {});
      await McpSseHub.close(session.id);
      expect(McpSseHub.count, 0);
      await sub.cancel();
    });
  });

  group('WebService 接线护栏', () {
    final source = File(
      'lib/services/web_service.dart',
    ).readAsStringSync();

    test('GET + Accept 建立 SSE，未带 Accept 返回 405', () {
      expect(source.contains("request.method == 'GET'"), isTrue);
      expect(source.contains('acceptsEventStream'), isTrue);
      expect(source.contains("'content-type': 'text/event-stream'"), isTrue);
      expect(source.contains('MCP GET 需要 Accept: text/event-stream'), isTrue);
    });

    test('GET 走原生写出函数，客户端断开时注销会话', () {
      expect(source.contains('_serveMcpSse(httpRequest)'), isTrue);
      expect(source.contains('attachSseResponse('), isTrue);
      // 写出逻辑放在 mcp_sse.dart，产品与集成测试共用同一路径
      final sse = File('lib/web/mcp/mcp_sse.dart').readAsStringSync();
      expect(sse.contains('response.bufferOutput = false'), isTrue);
      expect(sse.contains('response.flush()'), isTrue);
      expect(sse.contains('McpSseHub.close(session.id)'), isTrue);
      // 不能 cancel 订阅：done 可能早于首帧，cancel 会吞掉 connected 帧
      expect(sse.contains('sub.cancel()'), isFalse);
    });

    test('DELETE 主动终止会话', () {
      expect(source.contains("request.method == 'DELETE'"), isTrue);
      expect(source.contains("request.headers['mcp-session-id']"), isTrue);
    });

    test('initialize 下发 session id，POST 仍是 JSON（除非要求 SSE）', () {
      expect(source.contains("method == 'initialize'"), isTrue);
      expect(source.contains('newMcpSessionId()'), isTrue);
      expect(
        source.contains('if (acceptsEventStream(request.headers[\'accept\']))'),
        isTrue,
      );
      expect(source.contains('encodeSseFrame(data: jsonEncode(payload))'), isTrue);
    });

    test('保留 202（通知）与 JSON 响应两条既有路径', () {
      expect(source.contains("return shelf.Response("), isTrue);
      expect(source.contains('202'), isTrue);
      expect(source.contains("'content-type': 'application/json'"), isTrue);
    });

    test('OPTIONS 预检与 CORS 回显', () {
      expect(source.contains("request.method == 'OPTIONS'"), isTrue);
      expect(source.contains('_mcpCorsHeaders'), isTrue);
      expect(
        source.contains("'access-control-allow-methods': 'GET, POST, DELETE, OPTIONS'"),
        isTrue,
      );
    });

    test('批量请求按数组逐条处理', () {
      expect(source.contains('decoded is List ? decoded'), isTrue);
      expect(source.contains('decoded is List ? responses'), isTrue);
    });
  });
}
