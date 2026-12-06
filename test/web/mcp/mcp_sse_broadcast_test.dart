import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/web/mcp/mcp_sse.dart';
import 'package:legava/web/mcp/mcp_tool_server.dart';

/// SSE 主动通知出口：进度上报必须推到已建立的长连接
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => McpSseHub.resetForTest());

  Future<
    ({
      McpSseSession session,
      StreamSubscription<String> sub,
      List<String> frames,
    })
  >
  openSession() async {
    final session = McpSseHub.open(heartbeatInterval: const Duration(hours: 1));
    final frames = <String>[];
    final sub = session.stream.map(utf8.decode).listen(frames.add);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    frames.clear(); // 丢掉连接建立时的 `: connected` 注释帧
    return (session: session, sub: sub, frames: frames);
  }

  test('report 定向发送标准 notifications/progress 且不串台', () async {
    final target = await openSession();
    final other = await openSession();
    final progress = McpProgress('tok-1', sessionId: target.session.id);
    progress.report(2, 5, '正在校验');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(target.frames.length, 1);
    expect(other.frames, isEmpty);
    expect(target.frames.single, startsWith('data: '));
    final payload = jsonDecode(
      target.frames.single.substring(6).trim(),
    ) as Map<String, dynamic>;
    expect(payload['jsonrpc'], '2.0');
    expect(payload['method'], 'notifications/progress');
    final params = payload['params'] as Map<String, dynamic>;
    expect(params['progressToken'], 'tok-1');
    expect(params['progress'], 2);
    expect(params['total'], 5);
    expect(params['message'], '正在校验');
    expect(progress.summary, contains('[progress 2/5]'));
    await target.sub.cancel();
    await other.sub.cancel();
  });

  test('没有 progressToken 时不广播（规范要求 token 非空）', () async {
    final c = await openSession();
    McpProgress(null).report(1, null, null);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.frames, isEmpty);
    await c.sub.cancel();
  });

  test('没有 SSE 连接时 report 不抛错', () async {
    expect(McpSseHub.count, 0);
    final progress = McpProgress('tok-2');
    progress.report(1, 3, null);
    expect(progress.summary, contains('[progress 1/3]'));
  });
}
