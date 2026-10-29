import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/helpers/http/http_helper.dart';

/// 本地回声服务：把收到的请求头原样返回（独立 isolate，避免阻塞）
class _Echo {
  final int port;
  final Isolate isolate;

  _Echo(this.port, this.isolate);

  static Future<_Echo> start() async {
    final receive = ReceivePort();
    final isolate = await Isolate.spawn(_serve, receive.sendPort);
    final port = await receive.first as int;
    receive.close();
    return _Echo(port, isolate);
  }

  String get root => 'http://127.0.0.1:$port/';

  void stop() => isolate.kill(priority: Isolate.immediate);
}

Future<void> _serve(SendPort sendPort) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  sendPort.send(server.port);
  await for (final req in server) {
    final headers = <String, String>{};
    req.headers.forEach((k, v) => headers[k] = v.join('|'));
    req.response
      ..statusCode = 200
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(headers));
    await req.response.close();
  }
}

void main() {
  late _Echo echo;

  setUpAll(() async => echo = await _Echo.start());
  tearDownAll(() => echo.stop());

  /// 显式传入的 Cookie（urlOption 的 headers.Cookie）优先级
  ///
  /// 上游语义：`AnalyzeUrl._setCookie` 里 `mergeCookies(cookieStore, headerMap)`
  /// ——headerMap（urlOption）在后，同名时覆盖 cookieStore。而
  /// `createHttpCookieInterceptor._applyRequestCookies` 之前用 `insert(0, existing)`
  /// 把显式值放到最前，`mergeCookies` 是「后者覆盖前者」，于是被 cookieStore
  /// 里的同名旧值盖掉。
  ///
  /// 实际后果：书源在规则里算好 Cookie 再拼进请求头（zzbook 的 zzGet 就是
  /// 这样），发出去的仍是本地旧值，服务端判为无效、返回 278 字节壳页，
  /// 发现页列表恒为 0。
  test('urlOption 的 Cookie 覆盖 cookieStore 里的同名值', () async {
    // 先往 cookieStore 写一个同名旧值
    cookieStore.setCookie(echo.root, 'ge_js_validator_20=stale');

    final client = HttpHelper();
    final res = await client.get(
      echo.root,
      headers: {
        'Cookie': 'ge_js_validator_20=fresh',
        // AnalyzeUrl 在 enabledCookieJar 时会加这个标记头
        'CookieJar': '1',
      },
      timeout: 30000,
      callTimeout: 30000,
    );

    final headers = jsonDecode(res.body ?? '{}') as Map<String, dynamic>;
    expect(headers['cookie'], contains('ge_js_validator_20=fresh'),
        reason: '显式 Cookie 应优先，不能被 cookieStore 的旧值覆盖');
    expect(headers['cookie'], isNot(contains('stale')));
  }, timeout: const Timeout(Duration(seconds: 60)));

  /// 没有显式 Cookie 时仍然要从 cookieStore 补上
  test('无显式 Cookie 时从 cookieStore 补', () async {
    cookieStore.setCookie(echo.root, 'sid=abc');

    final client = HttpHelper();
    final res = await client.get(
      echo.root,
      headers: {'CookieJar': '1'},
      timeout: 30000,
      callTimeout: 30000,
    );

    final headers = jsonDecode(res.body ?? '{}') as Map<String, dynamic>;
    expect(headers['cookie'], contains('sid=abc'));
  }, timeout: const Timeout(Duration(seconds: 60)));
}
