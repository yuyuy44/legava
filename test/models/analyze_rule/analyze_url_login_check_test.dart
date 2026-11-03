import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/http/str_response.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';

import '../../helpers/test_setup.dart';

/// AnalyzeUrl.evalJS / evalJSAsync 与 loginCheckJs 相关回归
///
/// 对应修复：bindings 注入错误（把整张 bindings 当 result）、
/// 订阅源 header 丢失、默认 UA 被降级、异步结果永远为 null。
void main() {
  setUpAll(setupDllPath);

  final res = StrResponse(
    body: 'hello-body',
    url: 'https://example.com/api',
    code: 401,
    message: 'Unauthorized',
  );

  test('loginCheckJs 能拿到 result 对象', () async {
    final analyzeUrl = AnalyzeUrl(mUrl: 'https://example.com/api');
    expect(
      await analyzeUrl.evalJSAsync('String(result.body)', result: res),
      'hello-body',
    );
    expect(
      await analyzeUrl.evalJSAsync('String(result.code)', result: res),
      '401',
    );
    expect(
      await analyzeUrl.evalJSAsync('String(result.url)', result: res),
      'https://example.com/api',
    );
  });

  test('result.body 是方法（上游 StrResponse 语义）', () async {
    // 书源登录校验普遍写 `String(result.body())`（黄果剧场源即如此）。
    // body 若被注入成字符串属性，这里会抛
    // `TypeError: not a function`，发现/详情各报一条错误日志。
    final analyzeUrl = AnalyzeUrl(mUrl: 'https://example.com/api');
    expect(
      await analyzeUrl.evalJSAsync('String(result.body())', result: res),
      'hello-body',
    );
    expect(
      await analyzeUrl.evalJSAsync('result.body().length', result: res),
      '10',
    );
  });

  test('String(result) 返回正文而不是 [object Object]', () async {
    // 上游 StrResponse.toString() 返回正文；规则常写
    // `JSON.parse(String(result))`，注入成普通对象后会得到标签串。
    final analyzeUrl = AnalyzeUrl(mUrl: 'https://example.com/api');
    expect(
      await analyzeUrl.evalJSAsync('String(result)', result: res),
      'hello-body',
    );
  });

  test('page/key/baseUrl 作为额外 bindings 注入', () async {
    final analyzeUrl = AnalyzeUrl(
      mUrl: 'https://example.com/api',
      page: 3,
      key: 'kw',
      baseUrl: 'https://example.com',
    );
    expect(await analyzeUrl.evalJSAsync('String(page)', result: res), '3');
    expect(await analyzeUrl.evalJSAsync('String(key)', result: res), 'kw');
    expect(
      await analyzeUrl.evalJSAsync('String(baseUrl)', result: res),
      'https://example.com',
    );
  });

  test('同步 evalJS 返回 result 时还原成 StrResponse', () {
    final analyzeUrl = AnalyzeUrl(mUrl: 'https://example.com/api');
    final checked = analyzeUrl.evalJS('result', result: res);
    expect(checked, isA<StrResponse>());
    expect((checked as StrResponse).body, 'hello-body');
    expect(checked.code, 401);
  });

  test('异步脚本返回响应对象时还原成 StrResponse', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      req.response.headers.contentType = ContentType.json;
      req.response.write('{"fromAjax":"ok"}');
      await req.response.close();
    });
    addTearDown(server.close);

    final page = AnalyzeUrl(mUrl: 'http://127.0.0.1:${server.port}/api');
    final needLogin = StrResponse(
      body: 'need-login',
      url: page.url,
      code: 401,
      message: 'Unauthorized',
    );

    final checked = await page.evalJSAsync(
      '''
      (async function() {
        if (result.code === 200) return result;
        var body = await java.ajax('http://127.0.0.1:${server.port}/refresh');
        return { body: body, code: 200, url: 'http://127.0.0.1:${server.port}/api' };
      })()
      ''',
      result: needLogin,
    );

    expect(checked, isA<StrResponse>());
    expect((checked as StrResponse).code, 200);
    expect(checked.body, contains('fromAjax'));
  }, timeout: const Timeout(Duration(seconds: 45)));

  test('订阅源 header 进入请求头，默认 UA 不再固定 Mozilla/5.0', () {
    final rss = RssSource(
      sourceUrl: 'https://example.com/rss',
      header: '{"X-Test":"1","Referer":"https://example.com/"}',
    );
    final analyzeUrl = AnalyzeUrl(mUrl: 'https://example.com/api', source: rss);
    expect(analyzeUrl.headerMap['X-Test'], '1');
    expect(analyzeUrl.headerMap['Referer'], 'https://example.com/');
    expect(analyzeUrl.headerMap['User-Agent'], isNot('Mozilla/5.0'));
  });
}
