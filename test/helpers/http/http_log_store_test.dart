import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/http/http_log_store.dart';
import 'package:legava/web/mcp/mcp_tool_server.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// HTTP 日志存储测试（对应上游 HttpLogStore/HttpLogRecord 行为）
void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
  });

  HttpLogRecord build(
    int id, {
    String method = 'GET',
    String url = 'https://a.com/x',
    int statusCode = 200,
    int duration = 12,
    String? error,
  }) {
    return HttpLogRecord(
      id: id,
      time: 1750000000000,
      method: method,
      path: '/x',
      url: url,
      statusCode: statusCode,
      duration: duration,
      requestHeaders: 'User-Agent: test',
      requestBody: '',
      responseHeaders: 'Content-Type: text/html',
      responseBody: 'body',
      error: error,
    );
  }

  setUp(() {
    HttpLogStore.clear();
  });

  group('HttpLogStore', () {
    test('add + get 按 ID 查询', () {
      HttpLogStore.add(build(1));
      HttpLogStore.add(build(2));
      expect(HttpLogStore.get(1)!.id, 1);
      expect(HttpLogStore.get(2)!.id, 2);
      expect(HttpLogStore.get(3), isNull);
    });

    test('latest 倒序返回且 clamp 1..50', () {
      for (var i = 1; i <= 60; i++) {
        HttpLogStore.add(build(i));
      }
      final latest = HttpLogStore.latest(3);
      expect(latest.length, 3);
      expect(latest.first.id, 60); // 最新在前
      expect(HttpLogStore.latest(0).length, 1); // clamp 下界
      expect(HttpLogStore.latest(999).length, 50); // clamp 上界
    });

    test('环形缓冲溢出淘汰最旧（上限 50）', () {
      for (var i = 1; i <= 60; i++) {
        HttpLogStore.add(build(i));
      }
      expect(HttpLogStore.latest(50).length, 50);
      expect(HttpLogStore.get(1), isNull); // 最旧被淘汰
      expect(HttpLogStore.get(11), isNotNull);
    });

    test('clear 清空', () {
      HttpLogStore.add(build(1));
      HttpLogStore.clear();
      expect(HttpLogStore.get(1), isNull);
      expect(HttpLogStore.latest(10), isEmpty);
    });

    test('nextId 递增', () {
      final a = HttpLogStore.nextId();
      final b = HttpLogStore.nextId();
      expect(b, a + 1);
    });
  });

  group('HttpLogRecord', () {
    test('summary 含 id/方法/路径/状态码/耗时', () {
      final record = build(7, method: 'POST', statusCode: 404, duration: 33);
      expect(record.summary, '[HTTP#7] POST /x -> 404 33ms');
    });

    test('summary 带错误信息', () {
      final record = build(7, error: 'timeout');
      expect(record.summary, contains('| timeout'));
    });

    test('detail 含请求/响应段落', () {
      final record = build(7);
      final detail = record.detail;
      expect(detail, contains('HTTP request'));
      expect(detail, contains('Duration: 12ms'));
      expect(detail, contains('Request'));
      expect(detail, contains('GET https://a.com/x'));
      expect(detail, contains('Response'));
      expect(detail, contains('Status: 200'));
      expect(detail, contains('User-Agent: test'));
    });

    test('parseId 从摘要解析 ID', () {
      expect(HttpLogRecord.parseId('[HTTP#42] GET /x -> 200 1ms'), 42);
      expect(HttpLogRecord.parseId('no id here'), isNull);
    });

    test('toSummaryJson 字段', () {
      final json = build(7).toSummaryJson();
      expect(json['id'], 7);
      expect(json['method'], 'GET');
      expect(json['statusCode'], 200);
      expect(json['duration'], 12);
    });
  });

  group('MCP HTTP 日志工具', () {
    test('get_http_logs 返回录制开关与摘要列表', () async {
      HttpLogStore.add(build(1));
      final text = await McpToolServer.callTool('get_http_logs', {'limit': 5});
      // 含 recording 与 logs
      expect(text, contains('recording'));
      expect(text, contains('"id":1'));
    });

    test('get_http_log 返回详情', () async {
      HttpLogStore.add(build(9));
      final text = await McpToolServer.callTool('get_http_log', {'id': 9});
      expect(text, contains('requestHeaders'));
      expect(text, contains('detail'));
    });

    test('get_http_log 未知 ID 报错', () {
      expect(
        () => McpToolServer.callTool('get_http_log', {'id': 999}),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('未找到 HTTP 记录 #999'),
          ),
        ),
      );
    });

    test('get_http_log 缺 id 报错', () {
      expect(
        () => McpToolServer.callTool('get_http_log', const {}),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('参数 id 不能为空'),
          ),
        ),
      );
    });

    test('set_http_log_recording 缺 enabled 报错', () {
      expect(
        () => McpToolServer.callTool('set_http_log_recording', const {}),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('参数 enabled 不能为空'),
          ),
        ),
      );
    });
  });

  group('McpProgress 进度汇总', () {
    test('无事件时 summary 为 null', () {
      expect(McpProgress('tok').summary, isNull);
    });

    test('少量事件全量汇总', () {
      final progress = McpProgress('tok');
      progress.report(1, 3, '第一条');
      progress.report(2, 3, '第二条');
      final summary = progress.summary!;
      expect(summary, contains('[progress 1/3] 第一条'));
      expect(summary, contains('[progress 2/3] 第二条'));
      expect(summary, isNot(contains('省略')));
    });

    test('超量事件保留头尾并标注省略数', () {
      final progress = McpProgress('tok');
      for (var i = 1; i <= 10; i++) {
        progress.report(i, 10, '第$i条');
      }
      final summary = progress.summary!;
      expect(summary, contains('第1条'));
      expect(summary, contains('第10条'));
      expect(summary, contains('省略 4 条'));
    });

    test('tools/list 含 13 个工具', () async {
      final response = await McpToolServer.handleRequest(
        id: 1,
        method: 'tools/list',
      );
      final tools = (response!['result'] as Map)['tools'] as List;
      expect(tools.length, 13);
      final names = tools.map((t) => (t as Map)['name']).toSet();
      expect(
        names,
        containsAll(['get_http_logs', 'get_http_log', 'set_http_log_recording']),
      );
    });
  });
}
