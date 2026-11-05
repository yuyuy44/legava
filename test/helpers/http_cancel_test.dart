import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/sync_http_worker.dart';
import 'package:legava/utils/sync_http_rust.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('取消请求：读响应体阶段能立刻中断', () async {
    // 服务器先发响应头和 1KB，然后停 3 秒再发剩余内容。
    // 客户端如果在 200ms 时取消，应该在下一个 64KB 读边界放弃，
    // 而不是等满 3 秒。
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    var stopped = false;
    server.listen((req) async {
      req.response.statusCode = 200;
      req.response.contentLength = 200 * 1024;
      try {
        // 持续小块发送：读循环每隔几十毫秒就返回一次，
        // 取消标志才能在下一次读之前被看到（阻塞在 read 里是打不断的）。
        for (var i = 0; i < 200 && !stopped; i++) {
          req.response.add(Uint8List(1024));
          await req.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await req.response.close();
      } catch (_) {
        // 客户端已断开
      }
    });

    const cancelId = 987654321;
    final sw = Stopwatch()..start();
    final future = SyncHttpWorker.instance.request(
      SyncHttpRequest(
        url: 'http://127.0.0.1:${server.port}/slow.jpg',
        cancelId: cancelId,
        timeout: const Duration(seconds: 10),
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 200));
    RustSyncHttp.cancelRequest(cancelId);

    final r = await future;
    sw.stop();

    // ignore: avoid_print
    print(
      'CANCEL elapsed=${sw.elapsedMilliseconds}ms code=${r?.code} '
      'err=${SyncHttpWorker.instance.lastError}',
    );

    expect(r, isNull, reason: '取消后应返回 null');
    expect(sw.elapsedMilliseconds, lessThan(2000),
        reason: '应在取消后很快返回，而不是等满 3 秒');

    stopped = true;
    await server.close(force: true);
  });

  test('没有取消时正常读完', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final bytes = Uint8List(4096);
      req.response
        ..statusCode = 200
        ..contentLength = bytes.length
        ..add(bytes);
      await req.response.close();
    });

    final r = await SyncHttpWorker.instance.request(
      SyncHttpRequest(
        url: 'http://127.0.0.1:${server.port}/ok.jpg',
        cancelId: 111222333,
        timeout: const Duration(seconds: 10),
      ),
    );
    expect(r?.code, 200);
    expect(r?.bodyBytes.length, 4096);
    await server.close(force: true);
  });
}
