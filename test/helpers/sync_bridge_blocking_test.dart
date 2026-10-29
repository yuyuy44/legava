import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';
import 'package:legava/utils/sync_http_rust.dart';

import 'test_setup.dart';

/// 关键验证：QuickJS 的**同步桥**里跑阻塞式 HTTP 会不会死锁
///
/// `java.net.URL.openConnection()` 的语义是：JS 一路同步调用下去，
/// `getResponseCode()` / `getInputStream()` 当场拿到结果。本端唯一可能
/// 实现它的路径是「JsBridge 同步通道 + 阻塞 IO」。
///
/// 如果这个测试超时，说明 QuickJS 与 Dart 在同一条 isolate 上，
/// 同步阻塞会让事件循环停摆——那么 openConnection 这条路就彻底不可行。
///
/// 服务跑在**独立 isolate**：同步 FFI 会阻塞当前 isolate，同 isolate 的
/// 服务永远收不到请求（自锁），这也是 `pkgSyncAjax` 对回环地址特判的原因。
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

  void stop() => isolate.kill(priority: Isolate.immediate);

  /// 根路径地址（服务对所有路径都回同一段文本）
  String get url => 'http://127.0.0.1:$port/';
}

Future<void> _serve(SendPort sendPort) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  sendPort.send(server.port);
  await for (final req in server) {
    req.response
      ..statusCode = 200
      ..headers.contentType = ContentType.text
      ..write('hello from local server');
    await req.response.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late _Server server;
  var started = false;

  setUpAll(() async {
    if (!RustSyncHttp.isAvailable) return;
    server = await _Server.start();
    started = true;
  });

  tearDownAll(() {
    if (started) server.stop();
  });

  test('同步桥内阻塞调用同步 HTTP 能返回结果且不死锁', () {
    if (!Platform.isWindows) return;
    if (!RustSyncHttp.isAvailable) return;

    final engine = JsEngineManager.createRuntime();
    final bridge = JsBridge(engine);
    bridge.register('pkgSyncHttp', (args) {
      final url = (args is List && args.isNotEmpty) ? args[0].toString() : '';
      if (url.isEmpty) return '';
      final r = RustSyncHttp.request(
        url,
        timeout: const Duration(seconds: 20),
      );
      return r?.body ?? '';
    });

    final sw = Stopwatch()..start();
    final result = engine.evaluate('''
      var body = pkgSyncHttp('${server.url}');
      body.length > 0 ? 'ok|' + body.indexOf('hello') : 'empty|0';
    ''');
    sw.stop();

    // ignore: avoid_print
    print('sync bridge result=${result.stringResult} '
        'elapsed=${sw.elapsedMilliseconds}ms');

    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, startsWith('ok|'));
    expect(sw.elapsedMilliseconds, greaterThan(0));
  }, timeout: const Timeout(Duration(seconds: 60)));
}
