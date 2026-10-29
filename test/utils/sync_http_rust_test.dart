import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/app_charset.dart';
import 'package:legava/utils/sync_http_rust.dart';

/// 测试用的本地 HTTP 服务跑在**独立 isolate**。
///
/// 同步 FFI 调用会阻塞当前 isolate，若服务在同一 isolate 里就永远收不到
/// 请求（自锁）。这也是 `pkgSyncAjax` 对回环地址特殊处理的原因。
class _TestServer {
  final int port;
  final Isolate isolate;

  _TestServer(this.port, this.isolate);

  static Future<_TestServer> start() async {
    final receive = ReceivePort();
    final isolate = await Isolate.spawn(_serve, receive.sendPort);
    final port = await receive.first as int;
    receive.close();
    return _TestServer(port, isolate);
  }

  Uri url(String path) => Uri.parse('http://127.0.0.1:$port$path');

  void stop() => isolate.kill(priority: Isolate.immediate);
}

Future<void> _serve(SendPort sendPort) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  sendPort.send(server.port);

  await for (final req in server) {
    final path = req.uri.path;
    try {
      switch (path) {
        case '/ok':
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.text
            ..write('hello sync http');
          break;

        case '/404':
          req.response
            ..statusCode = 404
            ..headers.contentType = ContentType.text
            ..write('风控提示：请求过于频繁');
          break;

        case '/gzip':
          // 无论有没有 Accept-Encoding 都回 gzip，用来验证宿主**不解压**
          final gz = gzip.encode(utf8.encode('压缩后的正文'));
          req.response
            ..statusCode = 200
            ..headers.set('content-encoding', 'gzip')
            ..headers.set('content-type', 'text/plain; charset=utf-8')
            ..add(gz);
          break;

        case '/gbk':
          final bytes = AppCharset.getByName('gbk')!.encode('中文正文');
          req.response
            ..statusCode = 200
            ..headers.set('content-type', 'text/html; charset=gbk')
            ..add(bytes);
          break;

        case '/cookie/set':
          req.response
            ..statusCode = 200
            ..headers.add('set-cookie', 'sync_sid=abc123; Path=/')
            ..write('set');
          break;

        case '/cookie/echo':
          req.response
            ..statusCode = 200
            ..write(req.headers.value('cookie') ?? '');
          break;

        case '/slow':
          await Future<void>.delayed(const Duration(seconds: 3));
          req.response
            ..statusCode = 200
            ..write('late');
          break;

        case '/method':
          final body = await utf8.decoder.bind(req).join();
          req.response
            ..statusCode = 200
            ..write('${req.method}|$body');
          break;

        default:
          req.response.statusCode = 500;
      }
    } catch (_) {
      // 客户端提前断开（超时用例）时写响应会抛，忽略即可
    } finally {
      try {
        await req.response.close();
      } catch (_) {}
    }
  }
}

void main() {
  late _TestServer server;
  var started = false;

  setUpAll(() async {
    if (!RustSyncHttp.isAvailable) {
      throw StateError(
        '原生库不可用：先执行 tool/build_rust.ps1 生成 legava_http.dll',
      );
    }
    server = await _TestServer.start();
    started = true;
  });

  // setUpAll 抛异常时不能再去 stop 一个没初始化的 server
  // （否则会叠一个 LateInitializationError，把真正的失败原因盖住）
  tearDownAll(() {
    if (started) return server.stop();
  });

  test('GET 返回状态码与正文', () {
    final r = RustSyncHttp.request(server.url('/ok').toString());
    expect(r, isNotNull, reason: RustSyncHttp.lastError);
    expect(r!.code, 200);
    expect(r.body, 'hello sync http');
  });

  test('POST 带请求体', () {
    final r = RustSyncHttp.request(
      server.url('/method').toString(),
      method: 'POST',
      body: utf8.encode('a=1&b=2'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
    );
    expect(r, isNotNull, reason: RustSyncHttp.lastError);
    expect(r!.body, 'POST|a=1&b=2');
  });

  test('4xx 也回正文（书源要靠它判断风控）', () {
    final r = RustSyncHttp.request(server.url('/404').toString());
    expect(r, isNotNull, reason: RustSyncHttp.lastError);
    expect(r!.code, 404);
    expect(r.body, contains('风控提示'));
  });

  test('不解压 Content-Encoding（保留原始字节与响应头）', () {
    final r = RustSyncHttp.request(server.url('/gzip').toString());
    expect(r, isNotNull, reason: RustSyncHttp.lastError);
    expect(r!.headers['content-encoding'], 'gzip');
    // 仍是 gzip 魔数，说明宿主没有替书源解压
    expect(r.bodyBytes.take(2), [0x1f, 0x8b]);
    expect(utf8.decode(gzip.decode(r.bodyBytes)), '压缩后的正文');
  });

  test('正文按 Content-Type 的 charset 解码', () {
    final r = RustSyncHttp.request(server.url('/gbk').toString());
    expect(r, isNotNull, reason: RustSyncHttp.lastError);
    expect(r!.charset, 'gbk');
    expect(r.body, '中文正文');
  });

  test('cookie 跨请求保留', () {
    final set = RustSyncHttp.request(server.url('/cookie/set').toString());
    expect(set, isNotNull, reason: RustSyncHttp.lastError);
    final echo = RustSyncHttp.request(server.url('/cookie/echo').toString());
    expect(echo, isNotNull, reason: RustSyncHttp.lastError);
    expect(echo!.body, contains('sync_sid=abc123'));
  });

  test('cookie 可关闭', () {
    RustSyncHttp.request(server.url('/cookie/set').toString());
    final echo = RustSyncHttp.request(
      server.url('/cookie/echo').toString(),
      cookies: false,
    );
    expect(echo, isNotNull, reason: RustSyncHttp.lastError);
    expect(echo!.body, isEmpty);
  });

  test('超时返回 null 并给出原因', () {
    final r = RustSyncHttp.request(
      server.url('/slow').toString(),
      timeout: const Duration(milliseconds: 400),
    );
    expect(r, isNull);
    expect(RustSyncHttp.lastError, isNotNull);
    // 不断言英文 'timeout'：底层是系统错误码，Windows 中文环境返回的是
    // 「由于连接方在一段时间后没有正确答复…（os error 10060）」。
    // 断言「带上了出错的 URL」更稳定，也足够证明错误被透出。
    expect(RustSyncHttp.lastError, contains('/slow'));
  });

  test('原生库版本可读', () {
    expect(RustSyncHttp.version, isNotNull);
  });
}
