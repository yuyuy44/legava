import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/web/mcp/mcp_access.dart';
import 'package:legava/web/mcp/mcp_tool_server.dart';

/// MCP 工具服务器测试（对应上游 McpToolServer/McpAccess 行为）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('McpToolServer JSON-RPC 协议', () {
    test('initialize 返回协议版本与能力', () async {
      final response = await McpToolServer.handleRequest(
        id: 1,
        method: 'initialize',
        params: {
          'protocolVersion': '2024-11-05',
          'capabilities': <String, Object?>{},
          'clientInfo': {'name': 'test', 'version': '1'},
        },
      );
      final result = response!['result'] as Map;
      expect(result['protocolVersion'], mcpProtocolVersion);
      expect((result['capabilities'] as Map).containsKey('tools'), true);
      expect((result['serverInfo'] as Map)['name'], 'legado');
    });

    test('ping 返回空结果', () async {
      final response = await McpToolServer.handleRequest(id: 2, method: 'ping');
      expect(response!['result'], isA<Map>());
    });

    test('未知方法返回 -32601', () async {
      final response = await McpToolServer.handleRequest(
        id: 3,
        method: 'no/such',
      );
      expect((response!['error'] as Map)['code'], -32601);
    });

    test('通知（无 id）不返回响应', () async {
      final response = await McpToolServer.handleRequest(
        id: null,
        method: 'notifications/initialized',
      );
      expect(response, isNull);
    });

    test('tools/list 含 13 个工具', () async {
      final response = await McpToolServer.handleRequest(
        id: 4,
        method: 'tools/list',
      );
      final tools = (response!['result'] as Map)['tools'] as List;
      expect(tools.length, 13);
      final names = tools.map((t) => (t as Map)['name']).toSet();
      expect(
        names,
        containsAll([
          'save_source',
          'list_sources',
          'get_source',
          'delete_sources',
          'debug_source',
          'check_source',
          'eval_js',
          'get_cookies',
          'set_cookie',
          'clear_cookies',
          'get_http_logs',
          'get_http_log',
          'set_http_log_recording',
        ]),
      );
    });

    test('detectFormat：JSON 与 JS 自动识别', () {
      expect(McpToolServer.detectFormat('{"a":1}'), 'json');
      expect(McpToolServer.detectFormat('  {"a":1}'), 'json');
      expect(McpToolServer.detectFormat('var config = {};'), 'js');
      expect(McpToolServer.detectFormat('// 注释\nvar config = {};'), 'js');
    });

    test('truncate 超长截断', () {
      expect(McpToolServer.truncate('abc', 2), 'ab');
      expect(McpToolServer.truncate('abc', 10), 'abc');
    });

    test('parseCookie 解析键值对', () {
      final map = McpToolServer.parseCookie('a=1; b=2 ;c=3=4; bad; =x');
      expect(map, {'a': '1', 'b': '2', 'c': '3=4'});
      expect(McpToolServer.parseCookie(''), isEmpty);
      expect(McpToolServer.parseCookie(';;;'), isEmpty);
    });

    test('resources/list 含帮助文档资源', () async {
      final response = await McpToolServer.handleRequest(
        id: 9,
        method: 'resources/list',
      );
      final resources = (response!['result'] as Map)['resources'] as List;
      expect(resources.length, McpToolServer.helpDocNames.length);
      expect(
        (resources.first as Map)['uri'],
        'legado://help/${McpToolServer.helpDocNames.first}',
      );
    });

    test('resources/read 读取真实帮助文档', () async {
      final response = await McpToolServer.handleRequest(
        id: 10,
        method: 'resources/read',
        params: {'uri': 'legado://help/appHelp'},
      );
      final result = response!['result'] as Map;
      final contents = result['contents'] as List;
      expect(contents, hasLength(1));
      final text = (contents.first as Map)['text'] as String;
      expect(text, isNotEmpty);
    });

    test('resources/read 未知资源返回 JSON-RPC 错误', () async {
      final response = await McpToolServer.handleRequest(
        id: 11,
        method: 'resources/read',
        params: {'uri': 'legado://help/nope'},
      );
      expect((response!['error'] as Map)['code'], -32002);
    });

    test('tools/call 未知工具返回 isError', () async {
      final response = await McpToolServer.handleRequest(
        id: 5,
        method: 'tools/call',
        params: {
          'name': 'nope',
          'arguments': <String, Object?>{},
        },
      );
      final result = response!['result'] as Map;
      expect(result['isError'], true);
      expect(((result['content'] as List).first as Map)['text'], contains('Unknown tool'));
    });

    test('tools/call 缺 name 走默认分支报错', () async {
      final response = await McpToolServer.handleRequest(
        id: 6,
        method: 'tools/call',
        params: {'arguments': <String, Object?>{}},
      );
      expect((response!['result'] as Map)['isError'], true);
    });

    test('tools/call 参数错误返回 isError 不抛', () async {
      final response = await McpToolServer.handleRequest(
        id: 7,
        method: 'tools/call',
        params: {
          'name': 'get_source',
          'arguments': <String, Object?>{},
        },
      );
      // url 缺失 → NoStackTraceException → isError
      expect((response!['result'] as Map)['isError'], true);
    });

    test('resources/list 返回帮助文档资源', () async {
      final response = await McpToolServer.handleRequest(
        id: 8,
        method: 'resources/list',
      );
      expect((response!['result'] as Map)['resources'], isA<List>());
    });
  });

  group('McpToolServer 工具实现（纯逻辑部分）', () {
    test('save_source format=json 非法 JSON 报错', () async {
      await expectLater(
        McpToolServer.callTool('save_source', {
          'format': 'json',
          'source': 'not-json',
        }),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('解析失败'),
          ),
        ),
      );
    });

    test('save_source format=json 缺名称报错', () async {
      await expectLater(
        McpToolServer.callTool('save_source', {
          'format': 'json',
          'source': jsonEncode({'bookSourceUrl': 'https://a.com'}),
        }),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('源名称和 URL 不能为空'),
          ),
        ),
      );
    });

    test('save_source 空 source 报错', () async {
      await expectLater(
        McpToolServer.callTool('save_source', {
          'format': 'js',
          'source': '   ',
        }),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('参数 source 不能为空'),
          ),
        ),
      );
    });

    test('save_source format 非法报错', () async {
      await expectLater(
        McpToolServer.callTool('save_source', {
          'format': 'xml',
          'source': '{"a":1}',
        }),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('format 必须为 js 或 json'),
          ),
        ),
      );
    });

    test('debug_source 缺 key 报错', () async {
      await expectLater(
        McpToolServer.callTool('debug_source', {'url': 'https://a.com'}),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('参数 key 不能为空'),
          ),
        ),
      );
    });

    test('check_source 空 urls 报错', () async {
      await expectLater(
        McpToolServer.callTool('check_source', {
          'urls': <String>[],
        }),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('参数 urls 不能为空'),
          ),
        ),
      );
    });

    test('set_cookie 非法键值报错', () async {
      await expectLater(
        McpToolServer.callTool('set_cookie', {
          'url': 'https://a.com',
          'cookie': 'novalue',
        }),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('name=value'),
          ),
        ),
      );
    });

    test('save_source format=js 超 1MB 报错', () async {
      await expectLater(
        McpToolServer.callTool('save_source', {
          'format': 'js',
          'source': 'var a = "${'x' * (1024 * 1024 + 10)}";',
        }),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('1 MiB'),
          ),
        ),
      );
    });

    test('delete_sources 空 urls 报错', () async {
      await expectLater(
        McpToolServer.callTool('delete_sources', {
          'urls': <String>[],
        }),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('urls 不能为空'),
          ),
        ),
      );
    });

    test('get_cookies 空 url 报错', () async {
      await expectLater(
        McpToolServer.callTool('get_cookies', {'url': ''}),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('url 不能为空'),
          ),
        ),
      );
    });

    test('eval_js 空脚本报错', () async {
      await expectLater(
        McpToolServer.callTool('eval_js', {'script': '  '}),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('script 不能为空'),
          ),
        ),
      );
    });
  });

  group('McpAccess 访问控制', () {
    test('allowedHosts 含回环与网卡地址且去重', () {
      final hosts = McpAccess.allowedHosts(['192.168.1.5', '127.0.0.1']);
      expect(hosts, contains('localhost'));
      expect(hosts, contains('127.0.0.1'));
      expect(hosts, contains('[::1]'));
      expect(hosts, contains('192.168.1.5'));
      // 去重
      expect(hosts.where((h) => h == '127.0.0.1').length, 1);
    });

    test('allowedOrigins 拼 http 前缀', () {
      expect(
        McpAccess.allowedOrigins(['localhost', '192.168.1.5']),
        ['http://localhost', 'http://192.168.1.5'],
      );
    });

    test('endpointUrls 空地址回退 127.0.0.1', () {
      expect(
        McpAccess.endpointUrls(const [], 1122),
        ['http://127.0.0.1:1122/mcp'],
      );
      expect(
        McpAccess.endpointUrls(['192.168.1.5'], 1122),
        ['http://192.168.1.5:1122/mcp'],
      );
    });

    test('validateRequest：Host 不在白名单拒绝', () {
      expect(
        McpAccess.validateHostOrigin(
          hostHeader: 'evil.com',
          originHeader: null,
          addresses: const [],
        ),
        contains('Host 不在白名单'),
      );
    });

    test('validateRequest：Origin 不在白名单拒绝', () {
      expect(
        McpAccess.validateHostOrigin(
          hostHeader: 'localhost:1122',
          originHeader: 'http://evil.com',
          addresses: const [],
        ),
        contains('Origin 不在白名单'),
      );
    });

    test('validateRequest：本机回环放行', () {
      expect(
        McpAccess.validateHostOrigin(
          hostHeader: 'localhost:1122',
          originHeader: null,
          addresses: const [],
        ),
        isNull,
      );
      expect(
        McpAccess.validateHostOrigin(
          hostHeader: '127.0.0.1:1122',
          originHeader: 'http://127.0.0.1:1122',
          addresses: const [],
        ),
        isNull,
      );
    });

    test('validateRequest：局域网网卡地址放行', () {
      expect(
        McpAccess.validateHostOrigin(
          hostHeader: '192.168.1.5:1122',
          originHeader: 'http://192.168.1.5:1122',
          addresses: const ['192.168.1.5'],
        ),
        isNull,
      );
    });
  });
}
