import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_extensions.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

import '../../helpers/test_setup.dart';

class _TestJsExt with JsExtensions {}

/// `java.ajaxTestAll`（对应上游 `JsExtensions.ajaxTestAll`）
///
/// 源校验/测速脚本会写 `java.ajaxTestAll(urls, 5000)[0].code()`；
/// 此前本端完全没有这个方法，调用直接 ReferenceError（被规则里的
/// try/catch 静默吞掉），表现为「校验结果为 0 条」。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late HttpServer server;
  late String base;

  setUp(() async {
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      request.response.write(
        request.uri.path == '/second' ? 'world' : 'hello',
      );
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  BookSource buildSource() =>
      BookSource(bookSourceUrl: base, bookSourceName: '测速源');

  test('返回响应对象数组（body / code 都可用）', () async {
    final jsExt = _TestJsExt()..source = buildSource();
    final responses = await jsExt.ajaxTestAllAsync(
      ['$base/first', '$base/second'],
      5000,
    );

    expect(responses, hasLength(2));
    expect(responses[0]['body'], 'hello');
    expect(responses[0]['code'], 200);
    expect(responses[1]['body'], 'world');
  });

  test('timeout 不进 URL 列表（只请求给定地址）', () async {
    final jsExt = _TestJsExt()..source = buildSource();
    final responses = await jsExt.ajaxTestAllAsync(['$base/first'], 3000);

    expect(responses, hasLength(1));
    expect(responses[0]['url'], '$base/first');
  });

  test('java 对象上暴露 ajaxTestAll', () {
    final rule = AnalyzeRule(
      ruleData: Book(name: '书'),
      source: buildSource(),
    );
    expect(rule.evalJS('typeof java.ajaxTestAll').toString(), 'function');
  });
}
