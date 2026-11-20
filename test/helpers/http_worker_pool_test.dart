import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/sync_http_worker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('首批 1 个 worker 即放行，只有全忙时才按需扩容', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      req.response
        ..statusCode = 200
        ..add(const <int>[1, 2, 3]);
      await req.response.close();
    });

    final sw = Stopwatch()..start();
    final r = await SyncHttpWorker.instance.request(
      SyncHttpRequest(
        url: 'http://127.0.0.1:${server.port}/pool.jpg',
        timeout: const Duration(seconds: 10),
      ),
    );
    sw.stop();

    expect(r?.code, 200, reason: '首笔请求应正常完成');
    expect(
      sw.elapsedMilliseconds,
      lessThan(15000),
      reason: '不应等全部 12 个 worker 就绪才放行（旧行为实测 29699ms）',
    );

    // 单笔请求不该触发扩容：要和同期的 JS worker 抢 isolate 启动时间
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(
      SyncHttpWorker.instance.poolSize,
      1,
      reason: '首批 1 个就绪后，单笔请求不应触发扩容',
    );

    // 封面这类批量并发把 worker 堆满后才扩容
    final futures = [
      for (var i = 0; i < 8; i++)
        SyncHttpWorker.instance.request(
          SyncHttpRequest(
            url: 'http://127.0.0.1:${server.port}/bulk.jpg',
            timeout: const Duration(seconds: 10),
          ),
        ),
    ];
    final results = await Future.wait(futures);
    expect(results.every((x) => x?.code == 200), isTrue);

    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (SyncHttpWorker.instance.poolSize <= 2 &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(SyncHttpWorker.instance.poolSize, greaterThan(2),
        reason: '全忙后应按需扩容');

    await server.close(force: true);
  });
}
