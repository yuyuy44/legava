import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

import '../../helpers/test_setup.dart';

/// 异步 `@js:` 规则与 `java.getElements` 的回归测试。
///
/// 覆盖三类曾经静默失败的问题：
/// 1. 含 `java.ajax` 的多语句规则只执行、不返回末尾表达式（列表恒为空）；
/// 2. `java.getElements` 把 `List<Element>` 转成字符串，JS 侧没有 length/方法；
/// 3. 共享 JS 作用域下后创建的 AnalyzeRule 仍调用第一个实例的桥接回调。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Flutter 测试默认用 mock HttpClient 对所有请求返回 400，
  // java.ajax 需要真实网络，这里关掉。
  HttpOverrides.global = null;
  setUpAll(setupDllPath);

  group('异步 JS 规则返回值', () {
    late HttpServer server;
    late String baseUrl;

    setUpAll(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://127.0.0.1:${server.port}';
      server.listen((request) async {
        request.response
          ..headers.contentType = ContentType.json
          ..write('{"items":[1,2,3]}');
        await request.response.close();
      });
    });

    tearDownAll(() async {
      await server.close(force: true);
    });

    test('多语句规则末尾表达式作为结果返回', () async {
      final rule = AnalyzeRule();
      rule.setContent('<html></html>');

      final result = await rule.evalJSAsync('''
        let res = java.ajax("$baseUrl/data.json");
        let items = JSON.parse(res).items;
        items.map((x) => x * 2);
      ''');

      expect(result, [2, 4, 6]);
    });

    test('末尾表达式为字符串/对象时也能取到', () async {
      final rule = AnalyzeRule();
      rule.setContent('<html></html>');

      final text = await rule.evalJSAsync('''
        let res = java.ajax("$baseUrl/data.json");
        let n = JSON.parse(res).items.length;
        "count=" + n;
      ''');
      expect(text, 'count=3');

      final map = await rule.evalJSAsync('''
        let res = java.ajax("$baseUrl/data.json");
        let items = JSON.parse(res).items;
        ({ count: items.length, last: items[items.length - 1] });
      ''');
      expect(map, {'count': 3, 'last': 3});
    });
  });

  group('java.getElements 元素集合', () {
    const html = '''
      <html><body>
        <div class="post-card"><a class="post-card-title" href="/a">A</a></div>
        <div class="post-card"><a class="post-card-title" href="/b">B</a></div>
      </body></html>
    ''';

    test('可读取 length / text / select', () async {
      final rule = AnalyzeRule();
      rule.setContent(html);

      expect(
        (await rule.evalJSAsync('java.getElements(".post-card").length'))
            .toString(),
        '2',
      );
      expect(
        (await rule.evalJSAsync(
          'java.getElements(".post-card")[0]'
          '.select(".post-card-title").text()',
        )).toString(),
        'A',
      );
      expect(
        (await rule.evalJSAsync('java.getElements(".post-card").text()'))
            .toString(),
        contains('A'),
      );
      expect(
        (await rule.evalJSAsync(
          'java.getElements(".post-card")[1].attr("class")',
        )).toString(),
        'post-card',
      );
    });

    test('getElement 返回单个可操作元素', () async {
      final rule = AnalyzeRule();
      rule.setContent(html);

      expect(
        (await rule.evalJSAsync('java.getElement(".post-card-title").text()'))
            .toString(),
        'A',
      );
    });
  });

  test('共享作用域下后创建的实例使用自己的 content', () async {
    // 相同的 jsLib 会命中同一个 SharedJsScope 运行时。
    const jsLib = 'function __legadoSharedProbe() { return 1; }';

    final first = AnalyzeRule(
      source: RssSource()
        ..sourceUrl = 'https://example.com/first'
        ..jsLib = jsLib,
    );
    first.setContent('<div class="item">one</div>');
    expect(
      (await first.evalJSAsync('java.getElements(".item").text()')).toString(),
      'one',
    );

    final second = AnalyzeRule(
      source: RssSource()
        ..sourceUrl = 'https://example.com/second'
        ..jsLib = jsLib,
    );
    second.setContent('<div class="item">two</div>');
    expect(
      (await second.evalJSAsync('java.getElements(".item").text()')).toString(),
      'two',
    );
  });
}
