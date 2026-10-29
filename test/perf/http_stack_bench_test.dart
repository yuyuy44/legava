import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/http_helper.dart';
import 'package:legava/utils/sync_http_rust.dart';

const _url = 'https://www.zzbook.net/';
const _ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
    'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

/// 工作 isolate：收到 [url, headers] 就同步发请求，把结果发回
Future<void> _worker(SendPort sendPort) async {
  final receive = ReceivePort();
  sendPort.send(receive.sendPort);
  await for (final msg in receive) {
    if (msg is! List) continue;
    final url = msg[0] as String;
    final headers = (msg[1] as Map).cast<String, String>();
    final r = RustSyncHttp.request(url, headers: headers);
    final reply = msg[2] as SendPort;
    if (r == null) {
      reply.send(null);
    } else {
      reply.send([r.code, r.bodyBytes.length, r.headers.length]);
    }
  }
}

void main() {
  // 手动基准：要打真实站点，默认跳过（避免 CI 依赖外网）。
  // 运行方式：LEGAVA_PERF=1 flutter test test/perf/http_stack_bench_test.dart
  final enabled = Platform.environment['LEGAVA_PERF'] == '1';

  test('三种请求路径的开销对比', () async {
    const n = 5;

    // A) Dio（现状）
    final dio = HttpHelper();
    var sw = Stopwatch()..start();
    for (var i = 0; i < n; i++) {
      await dio.get(_url, headers: {'User-Agent': _ua},
          timeout: 30000, callTimeout: 30000);
    }
    final dioMs = sw.elapsedMilliseconds / n;

    // B) Rust 同步（阻塞当前 isolate）
    sw = Stopwatch()..start();
    for (var i = 0; i < n; i++) {
      RustSyncHttp.request(_url, headers: {'User-Agent': _ua});
    }
    final rustMs = sw.elapsedMilliseconds / n;

    // C) Rust + 工作 isolate（异步往返）
    final mainReceive = ReceivePort();
    final isolate = await Isolate.spawn(_worker, mainReceive.sendPort);
    final workerPort = await mainReceive.first as SendPort;
    sw = Stopwatch()..start();
    for (var i = 0; i < n; i++) {
      final reply = ReceivePort();
      workerPort.send([_url, {'User-Agent': _ua}, reply.sendPort]);
      await reply.first;
      reply.close();
    }
    final workerMs = sw.elapsedMilliseconds / n;
    mainReceive.close();
    isolate.kill(priority: Isolate.immediate);

    // ignore: avoid_print
    print('A Dio           : ${dioMs.toStringAsFixed(1)} ms/次');
    // ignore: avoid_print
    print('B Rust 阻塞     : ${rustMs.toStringAsFixed(1)} ms/次');
    // ignore: avoid_print
    print('C Rust+isolate  : ${workerMs.toStringAsFixed(1)} ms/次');
    // ignore: avoid_print
    print('isolate 往返净开销: '
        '${(workerMs - rustMs).toStringAsFixed(1)} ms/次');

    // D) 大负载的 isolate 传输成本（模拟 200KB 正文）
    final payload = Uint8List(200 * 1024);
    final p2 = ReceivePort();
    final iso2 = await Isolate.spawn(_echo, p2.sendPort);
    final port2 = await p2.first as SendPort;
    sw = Stopwatch()..start();
    for (var i = 0; i < 50; i++) {
      final reply = ReceivePort();
      port2.send([TransferableTypedData.fromList([payload]), reply.sendPort]);
      await reply.first;
      reply.close();
    }
    // ignore: avoid_print
    print('200KB 零拷贝传输: ${(sw.elapsedMicroseconds / 50 / 1000).toStringAsFixed(2)} ms/次');
    p2.close();
    iso2.kill(priority: Isolate.immediate);
  }, timeout: const Timeout(Duration(seconds: 180)), skip: !enabled);
}

Future<void> _echo(SendPort sendPort) async {
  final receive = ReceivePort();
  sendPort.send(receive.sendPort);
  await for (final msg in receive) {
    final list = msg as List;
    final data = list[0] as TransferableTypedData;
    final reply = list[1] as SendPort;
    reply.send(data.materialize().asUint8List().length);
  }
}
