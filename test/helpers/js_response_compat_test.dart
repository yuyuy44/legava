import 'dart:convert';

import 'package:flutter_qjs_next/flutter_qjs.dart'; // JavascriptRuntime
import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/js_packages.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

/// 建一个只含 JsPackages 的引擎，并把 pkgSyncHttp 换成桩。
///
/// 不能起本地 HttpServer 来测：RustSyncHttp 是同步阻塞 FFI，而 Dart 的
/// server 跑在同一个 isolate，阻塞期间无法响应，会自锁到超时。
({JavascriptRuntime engine, JsBridge bridge}) _engineWithHttpStub(
  Map<String, dynamic> stubResponse,
) {
  final manager = JsEngineManager.createSync();
  final engine = manager.createEngine('jsoup_conn_stub');
  final source = BookSource();
  source.bookSourceUrl = 'https://example.com';
  source.source = source;
  final bridge = JsBridge(engine, jsExt: source);
  JsPackages.registerTo(bridge);
  // 同名通道后注册覆盖，转发器会读最新的 callbacks
  bridge.register('pkgSyncHttp', (args) => jsonEncode(stubResponse));
  engine.evaluate(JsPackages.jsSource);
  return (engine: engine, bridge: bridge);
}

void main() {
  setUpAll(setupDllPath);

  test('Jsoup.connect().execute() 映射真实响应字段', () {
    final ctx = _engineWithHttpStub({
      'code': 207,
      'body': '<html><body><a href="/next">hi</a></body></html>',
      'b64': '',
      'headers': {
        'X-Probe': 'probe-value',
        'Content-Type': 'text/html; charset=utf-8',
      },
    });
    final r = ctx.engine.evaluate('''
      var conn = org.jsoup.Jsoup.connect('https://example.com/p')
        .timeout(5000).header('X-Req', 'v');
      var resp = conn.execute();
      JSON.stringify({
        code: resp.code(),
        statusCode: resp.statusCode(),
        body: resp.body(),
        header: resp.header('X-Probe'),
        headerCase: resp.header('x-probe'),
        missing: resp.header('X-None'),
        contentType: resp.contentType(),
        charset: resp.charset(),
        callTimeIsNumber: typeof resp.callTime(),
        sameResponse: conn.response() === resp,
        link: resp.parse().select('a').attr('href')
      });
    ''');
    expect(r.isError, false, reason: r.stringResult);
    final v = jsonDecode(r.stringResult) as Map<String, dynamic>;
    expect(v['code'], 207);
    expect(v['statusCode'], 207);
    expect(v['body'], contains('<a href="/next">'));
    expect(v['header'], 'probe-value');
    expect(v['headerCase'], 'probe-value'); // 头名大小写不敏感
    expect(v['missing'], '');
    expect(v['contentType'], 'text/html');
    expect(v['charset'], 'utf-8');
    expect(v['callTimeIsNumber'], 'number');
    expect(v['sameResponse'], true); // response() 不重复发请求
    expect(v['link'], '/next');
  });

  test('请求失败时不再伪装成 200', () {
    final ctx = _engineWithHttpStub({
      'code': -1,
      'body': '',
      'b64': '',
      'headers': <String, String>{},
      'error': 'connection refused',
    });
    final r = ctx.engine.evaluate('''
      var resp = org.jsoup.Jsoup.connect('https://example.com/none')
        .execute();
      JSON.stringify({
        code: resp.code(),
        statusMessage: resp.statusMessage(),
        body: resp.body()
      });
    ''');
    final v = jsonDecode(r.stringResult) as Map<String, dynamic>;
    expect(v['code'], -1);
    expect(v['statusMessage'], '');
    expect(v['body'], '');
  });

  test('getUserAgent 有回退；initUrl 保持上游 undefined 语义', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('java_ua_stub');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();

    engine.evaluate('var __legadoUrl = "https://example.com/rule";');
    engine.evaluate(kJavaObjectScript);
    // 上游 initUrl() 返回 Unit；JS 里就是 undefined，不能擅自改成返回 URL
    expect(engine.evaluate('String(java.initUrl())').stringResult,
        'undefined');

    // 未注入 __legadoUserAgent 时回退到 getWebViewUA 桥，不返回空串
    final ua = engine.evaluate('java.getUserAgent()').stringResult;
    expect(ua.isNotEmpty, true, reason: 'getUserAgent 回退失败');

    engine.evaluate('var __legadoUserAgent = "UA-Injected";');
    expect(engine.evaluate('java.getUserAgent()').stringResult,
        'UA-Injected');
  });
}
