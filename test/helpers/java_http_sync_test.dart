import 'dart:convert';

import 'package:flutter_qjs_next/flutter_qjs.dart'; // JavascriptRuntime
import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/js_packages.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

/// 用桩替换同步 HTTP 桥，并记录每次调用的参数
({JavascriptRuntime engine, List<dynamic> calls}) _setup() {
  final calls = <dynamic>[];
  final manager = JsEngineManager.createSync();
  final engine = manager.createEngine('java_http_sync');
  final source = BookSource();
  source.bookSourceUrl = 'https://example.com';
  source.source = source;
  final bridge = JsBridge(engine, jsExt: source);
  bridge.registerAllSync();
  // javaGet 是规则作用域手动注册的桥，不在全局注册里
  bridge.register('javaGet', (args) => 'stored-value');
  JsPackages.registerTo(bridge);
  bridge.register('pkgSyncHttp', (args) {
    calls.add(args);
    return jsonEncode({
      'code': 206,
      'body': '<html><body>ok</body></html>',
      'b64': '',
      'headers': {
        'X-Probe': 'yes',
        'Content-Type': 'text/html; charset=gbk',
      },
    });
  });
  engine.evaluate(JsPackages.jsSource);
  engine.evaluate('var __legadoUrl = "https://example.com/current";');
  engine.evaluate(kJavaObjectScript);
  return (engine: engine, calls: calls);
}

/// 响应对象的方法形态断言（所有 HTTP 方法应一致）
const String _probe = '''
  JSON.stringify({
    code: r.code(),
    statusCode: r.statusCode,
    body: r.body(),
    bodyAsString: String(r.body),
    bodyConcat: r.body + '!',
    url: r.url(),
    header: r.header('X-Probe'),
    headerCase: r.header('x-probe'),
    missing: r.header('X-None'),
    headersIsObject: typeof r.headers(),
    callTimeIsNumber: typeof r.callTime(),
    successful: r.isSuccessful(),
    statusMessage: r.statusMessage(),
    contentType: r.contentType(),
    charset: r.charset(),
    isPromise: typeof r.then,
    rawBody: r.raw.body
  });
''';

void main() {
  setUpAll(setupDllPath);

  void expectResponse(String out) {
    final v = jsonDecode(out) as Map<String, dynamic>;
    expect(v['code'], 206);
    expect(v['statusCode'], 206);
    expect(v['body'], '<html><body>ok</body></html>');
    expect(v['bodyAsString'], '<html><body>ok</body></html>');
    expect(v['bodyConcat'], '<html><body>ok</body></html>!');
    expect(v['url'], isA<String>());
    expect(v['header'], 'yes');
    expect(v['headerCase'], 'yes');
    expect(v['missing'], '');
    expect(v['headersIsObject'], 'object');
    expect(v['callTimeIsNumber'], 'number');
    expect(v['successful'], true);
    expect(v['statusMessage'], 'OK');
    expect(v['contentType'], 'text/html');
    expect(v['charset'], 'gbk');
    expect(v['isPromise'], 'undefined', reason: '同步脚本不能拿到 Promise');
    expect(v['rawBody'], '<html><body>ok</body></html>');
  }

  test('java.get(url, headers) 同步返回包装响应', () {
    final ctx = _setup();
    final r = ctx.engine.evaluate(
      "var r = java.get('https://example.com/get', {'X-A':'1'});\n$_probe",
    );
    expect(r.isError, false, reason: r.stringResult);
    expectResponse(r.stringResult);
    expect(ctx.calls.length, 1);
    expect((ctx.calls.first as List)[1], 'GET');
  });

  test('java.get(key) 仍是变量读取，不发请求', () {
    final ctx = _setup();
    final r = ctx.engine.evaluate("java.get('myKey')");
    expect(ctx.calls, isEmpty);
    expect(r.isError, false);
    expect(r.stringResult, 'stored-value');
  });

  test('java.head / post / connect 同步且形态一致', () {
    for (final entry in <String, String>{
      'head': "var r = java.head('https://example.com/h', {'X-H':'1'});",
      'post': "var r = java.post('https://example.com/p', 'a=1', {'X-P':'1'});",
      'connect': "var r = java.connect('https://example.com/c');",
    }.entries) {
      final ctx = _setup();
      final r = ctx.engine.evaluate('${entry.value}\n$_probe');
      expect(r.isError, false,
          reason: '${entry.key}: ${r.stringResult}');
      expectResponse(r.stringResult);
      expect(ctx.calls.length, 1, reason: entry.key);
    }
  });

  test('post 的 body 被编码传给同步桥', () {
    final ctx = _setup();
    ctx.engine.evaluate(
      "java.post('https://example.com/p', 'hello=1', {'X-P':'1'});",
    );
    final args = ctx.calls.first as List;
    expect(args[1], 'POST');
    // 第 4 个参数是 base64 后的 body
    expect((args[3] as String).isNotEmpty, true);
    expect(jsonDecode(args[2] as String), {'X-P': '1'});
  });

  test('java.getStrResponse 用当前 URL 且返回统一形态', () {
    final ctx = _setup();
    final r = ctx.engine.evaluate('var r = java.getStrResponse();\n$_probe');
    expect(r.isError, false, reason: r.stringResult);
    expectResponse(r.stringResult);
    expect((ctx.calls.first as List)[0], 'https://example.com/current');
  });

  test('同步桥不可用时回落到异步桥而不抛错', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('java_http_fallback');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    final bridge = JsBridge(engine, jsExt: source);
    bridge.registerAllSync();
    // 不注册 pkgSyncHttp / pkgBase64Encode
    engine.evaluate(kJavaObjectScript);
    final r = engine.evaluate(
      "typeof java.get('https://example.com/x', {});",
    );
    expect(r.isError, false, reason: r.stringResult);
  });
}
