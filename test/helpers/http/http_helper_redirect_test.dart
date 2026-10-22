import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/http_helper.dart';

/// POST 的 3xx 跟随
///
/// `dart:io` 的 HttpClient 只对 GET/HEAD 自动跟随跳转，POST 收到 302 会原样
/// 返回；Dio 还因 validateStatus 抛异常 → 变成 code=0 的空响应。
/// 上游 OkHttp 是跟随的（301/302/303 改 GET 丢 body，307/308 保留）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 测试框架默认把所有 HTTP 请求挡成 400，这里恢复真实网络（本地回环）
  HttpOverrides.global = null;

  late HttpServer server;
  late String base;
  final requests = <String>[];

  setUp(() async {
    requests.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';

    server.listen((req) async {
      requests.add('${req.method} ${req.uri.path}');
      switch (req.uri.path) {
        case '/search':
          req.response.statusCode = 302;
          req.response.headers.set('location', '/result?from=redirect');
        case '/result':
          req.response.statusCode = 200;
          req.response.write('result-page');
        case '/keep':
          req.response.statusCode = 307;
          req.response.headers.set('location', '/keep-target');
        case '/keep-target':
          req.response.statusCode = 200;
          req.response.write('${req.method}-kept');
        default:
          req.response.statusCode = 404;
      }
      await req.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  test('POST 302 → 跟随为 GET 并拿到结果页', () async {
    final res = await HttpHelper().post(
      '$base/search',
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      data: 'keyboard=x',
    );

    expect(res.code, 200);
    expect(res.body, 'result-page');
    expect(requests, ['POST /search', 'GET /result']);
    expect(res.url, contains('/result'));
  });

  test('POST 307 → 保持 POST 与 body', () async {
    final res = await HttpHelper().post('$base/keep', data: 'a=1');

    expect(res.code, 200);
    expect(res.body, 'POST-kept');
    expect(requests, ['POST /keep', 'POST /keep-target']);
  });
}
