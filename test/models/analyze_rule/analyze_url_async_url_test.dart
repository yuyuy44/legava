import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';

import '../../helpers/test_setup.dart';

/// URL 里的 JS 支持 `java.ajax`
///
/// 上游 Rhino 用 `runBlocking` 让 `java.ajax` 在 URL 求值时同步返回；
/// QuickJS 没有阻塞能力，同步求值只能拿到 Promise。这里在**发请求前**
/// 用异步链路重新求值 URL，解锁 `@js:` / `{{...}}` 里的 `java.ajax`。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late HttpServer server;
  late int port;
  final requestedPaths = <String>[];

  setUp(() async {
    // TestWidgetsFlutterBinding 会把所有 HttpClient 请求变成 400，
    // 这里要用真实的本地服务，必须先解除覆盖。
    HttpOverrides.global = null;
    requestedPaths.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    port = server.port;
    server.listen((request) async {
      requestedPaths.add(request.uri.path);
      final path = request.uri.path;
      if (path == '/token') {
        request.response.write('abc123');
      } else if (path == '/data/abc123') {
        request.response.write('OK-BODY');
      } else {
        request.response.statusCode = 404;
        request.response.write('miss: $path');
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  test('@js: 里用 java.ajax 拼出请求地址', () async {
    final base = 'http://127.0.0.1:$port';
    final analyzeUrl = AnalyzeUrl(
      mUrl: '@js:"$base/data/" + java.ajax("$base/token")',
    );

    final res = await analyzeUrl.getStrResponseAwait();

    expect(res.body, 'OK-BODY');
    expect(requestedPaths, contains('/token'));
    expect(requestedPaths, contains('/data/abc123'));
    expect(analyzeUrl.url, '$base/data/abc123');
  });

  test('{{java.ajax(...)}} 内嵌规则同样生效', () async {
    final base = 'http://127.0.0.1:$port';
    final analyzeUrl = AnalyzeUrl(
      mUrl: '$base/data/{{java.ajax("$base/token")}}',
    );

    final res = await analyzeUrl.getStrResponseAwait();

    expect(res.body, 'OK-BODY');
    expect(analyzeUrl.url, '$base/data/abc123');
  });

  test('纯文本 URL 不会被异步链路改写', () async {
    final base = 'http://127.0.0.1:$port';
    final analyzeUrl = AnalyzeUrl(mUrl: '$base/data/abc123');
    final before = analyzeUrl.url;

    final res = await analyzeUrl.getStrResponseAwait();

    expect(res.body, 'OK-BODY');
    expect(analyzeUrl.url, before);
    // 只请求目标地址，没有额外请求
    expect(requestedPaths, ['/data/abc123']);
  });
}
