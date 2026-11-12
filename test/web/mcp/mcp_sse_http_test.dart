import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/web/mcp/mcp_sse.dart';

/// 真实 HTTP 层验证：SSE 必须「边连边发」。
///
/// 之所以不用 shelf 的 `Response.ok(stream)`：shelf 不暴露 flush，
/// 小帧会滞留在 HttpResponse 缓冲里，客户端表现为「连上了但收不到消息」。
/// 因此产品代码的 MCP 服务走原生 `HttpServer.listen` + `response.flush()`，
/// 本测试复刻同一分支验证该行为。
void main() {
  late HttpServer server;
  late HttpClient client;
  late String baseUrl;

  setUp(() async {
    client = HttpClient();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      final accept = request.headers.value('accept');
      final response = request.response;
      try {
        if (request.method == 'GET') {
          if (!acceptsEventStream(accept)) {
            response.statusCode = 405;
            response.write('{"error":"need event-stream"}');
            await response.close();
            return;
          }
          // 直接调用产品代码同一写出函数，避免「复刻」造成的偏差
          attachSseResponse(
            response,
            McpSseHub.open(heartbeatInterval: const Duration(hours: 1)),
            origin: request.headers.value('origin'),
          );
          return;
        }
        if (request.method == 'POST') {
          const payload = {'jsonrpc': '2.0', 'id': 1, 'result': {'ok': true}};
          if (acceptsEventStream(accept)) {
            response.headers.set('content-type', 'text/event-stream');
            response.write(encodeSseFrame(data: jsonEncode(payload)));
            await response.flush();
            await response.close();
            return;
          }
          response.headers.contentType = ContentType.json;
          response.write(jsonEncode(payload));
          await response.close();
          return;
        }
        if (request.method == 'DELETE') {
          final sid = request.headers.value('mcp-session-id');
          if (sid != null) await McpSseHub.close(sid);
          response.statusCode = 200;
          await response.close();
          return;
        }
        response.statusCode = 405;
        await response.close();
      } catch (_) {
        // 连接已断
      }
    });
  });

  tearDown(() async {
    client.close(force: true);
    await McpSseHub.resetForTest();
    await server.close(force: true);
  });

  test('GET SSE 边连边发：connected 先到，broadcast 随后到达', () async {
    final request = await client.getUrl(Uri.parse('$baseUrl/mcp'));
    request.headers.set('accept', 'text/event-stream');
    final response = await request.close();

    expect(response.statusCode, 200);
    expect(response.headers.contentType?.mimeType, 'text/event-stream');
    expect(response.headers.value('mcp-session-id'), isNotNull);
    expect(McpSseHub.count, 1);

    final lines = <String>[];
    final received = Completer<void>();
    final sub = response
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
      if (line.isEmpty) return;
      lines.add(line);
      if (line.contains('notifications/probe') && !received.isCompleted) {
        received.complete();
      }
    });

    // 若 flush 失效，这一步等不到 connected
    await _waitFor(() => lines.isNotEmpty, timeout: const Duration(seconds: 3));
    expect(lines.first, startsWith(': connected'));

    McpSseHub.broadcast({
      'jsonrpc': '2.0',
      'method': 'notifications/probe',
    });
    await received.future.timeout(const Duration(seconds: 5));
    expect(lines.any((line) => line.startsWith('data: ')), isTrue);
    await sub.cancel();
  });

  test('GET 不带 Accept 返回 405，且不建立会话', () async {
    final request = await client.getUrl(Uri.parse('$baseUrl/mcp'));
    final response = await request.close();
    await response.drain<void>();
    expect(response.statusCode, 405);
    expect(McpSseHub.count, 0);
  });

  test('POST 默认返回 application/json', () async {
    final request = await client.postUrl(Uri.parse('$baseUrl/mcp'));
    request.headers.contentType = ContentType.json;
    request.write('{"jsonrpc":"2.0","id":1,"method":"ping"}');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    expect(response.statusCode, 200);
    expect(response.headers.contentType?.mimeType, 'application/json');
    expect(jsonDecode(body), containsPair('id', 1));
  });

  test('POST + Accept SSE 用单条 message 事件承载响应', () async {
    final request = await client.postUrl(Uri.parse('$baseUrl/mcp'));
    request.headers.set('accept', 'text/event-stream');
    request.write('{"jsonrpc":"2.0","id":1,"method":"ping"}');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    expect(response.statusCode, 200);
    expect(response.headers.contentType?.mimeType, 'text/event-stream');
    final dataLine = body.split('\n').firstWhere((l) => l.startsWith('data: '));
    expect(jsonDecode(dataLine.substring(6)), containsPair('id', 1));
  });

  test('DELETE 关闭会话后 hub 清空', () async {
    final open = await client.getUrl(Uri.parse('$baseUrl/mcp'));
    open.headers.set('accept', 'text/event-stream');
    final openResponse = await open.close();
    final sid = openResponse.headers.value('mcp-session-id');
    expect(sid, isNotNull);
    // SSE 流不会自行结束，drain 永不完成；只挂上监听，由 tearDown 强关
    unawaited(openResponse.drain<void>().catchError((_) {}));

    final request = await client.deleteUrl(Uri.parse('$baseUrl/mcp'));
    request.headers.set('mcp-session-id', sid!);
    final response = await request.close();
    await response.drain<void>();
    expect(response.statusCode, 200);
    await _waitFor(() => McpSseHub.count == 0, timeout: const Duration(seconds: 3));
  });
}

/// 轮询等待条件成立（避免固定 sleep 造成 flaky）
Future<void> _waitFor(
  bool Function() condition, {
  required Duration timeout,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('等待超时');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
