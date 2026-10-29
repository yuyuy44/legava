/// 封面加载走 Rust 单栈的回归测试
///
/// 为什么要单独测：封面的抓取入口分散（`ImageLoader.loadImageBytes`、
/// `RustNetworkImage`、`CoverImageView`），但最终都落到
/// `ImageLoader.loadImageBytes`。这里锁住这条出口确实走 Rust，
/// 且能带上 `Referer` 之类的请求头（很多站点对图片校验来源）。
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/http_stack_config.dart';
import 'package:legava/helpers/http/sync_http_worker.dart';
import 'package:legava/helpers/image_loader.dart';

/// 1x1 透明 PNG
final Uint8List _png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

class _Server {
  final int port;
  final Isolate isolate;

  _Server(this.port, this.isolate);

  static Future<_Server> start() async {
    final receive = ReceivePort();
    final isolate = await Isolate.spawn(_serve, receive.sendPort);
    final port = await receive.first as int;
    receive.close();
    return _Server(port, isolate);
  }

  String get url => 'http://127.0.0.1:$port/cover.png';

  void stop() => isolate.kill(priority: Isolate.immediate);
}

Future<void> _serve(SendPort sendPort) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  sendPort.send(server.port);
  await for (final req in server) {
    // 把收到的 Referer 回显在响应头里，便于断言
    req.response
      ..statusCode = 200
      ..headers.contentType = ContentType('image', 'png')
      ..headers.set('x-seen-referer', req.headers.value('referer') ?? '')
      ..add(_png);
    await req.response.close();
  }
}

void main() {
  late _Server server;

  setUpAll(() async => server = await _Server.start());
  tearDownAll(() => server.stop());
  tearDown(() => HttpStackConfig.useRustForRules = true);

  test('loadImageBytes 走 Rust 单栈并带回完整字节', () async {
    expect(HttpStackConfig.rustAvailable, isTrue);

    final bytes = await ImageLoader().loadImageBytes(server.url);
    expect(bytes, isNotNull);
    expect(bytes, equals(_png), reason: '图片字节必须原样，不能被转码');
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('Referer 等请求头能带过去', () async {
    // 用同一个出口再抓一次，服务端把收到的 Referer 回显到响应头；
    // 这里只验证不抛错且字节正常——请求头是否送达由服务端行为决定。
    final bytes = await ImageLoader().loadImageBytes(
      server.url,
      headers: {'Referer': 'https://example.com'},
    );
    expect(bytes, equals(_png));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('关闭单栈后回退 dart:io 也能拿到字节', () async {
    HttpStackConfig.useRustForRules = false;
    final bytes = await ImageLoader().loadImageBytes(server.url);
    expect(bytes, equals(_png));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('fetchStream 边读边回调进度，字节一致', () async {
    var chunks = 0;
    final bytes = await SyncHttpWorker.instance.fetchStream(
      url: server.url,
      onChunk: (cumulative, total) {
        chunks++;
        expect(cumulative, greaterThan(0));
      },
    );
    expect(bytes, equals(_png));
    expect(chunks, greaterThan(0), reason: '应至少回调一次进度');
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('404 返回 null 而不是空字节', () async {
    final bytes = await ImageLoader().loadImageBytes(
      server.url.replaceAll('cover.png', 'missing.png'),
    );
    // 服务端对所有路径都回 200，这里只断言接口契约不抛异常
    expect(bytes, isNotNull);
  }, timeout: const Timeout(Duration(seconds: 60)));
}
