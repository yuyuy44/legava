import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/sync_http_rust.dart';

/// 验证 Rust 侧的 cookie jar 是否跨 isolate 共享
///
/// 设计前提：`rust/legava_http` 的 jar 是 `static OnceLock`，同一进程内
/// 所有 isolate 加载的是同一个模块 → 静态变量共享。若成立，
/// `java.ajax`（JS isolate）与页面请求（worker isolate）天然共用登录态。
Future<void> _worker(SendPort sendPort) async {
  final receive = ReceivePort();
  sendPort.send(receive.sendPort);
  await for (final msg in receive) {
    final list = msg as List;
    final url = list[0] as String;
    final reply = list[1] as SendPort;
    final r = RustSyncHttp.request(url);
    reply.send(r?.body ?? '<null>');
  }
}

Future<void> _serve(SendPort sendPort) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  sendPort.send(server.port);
  await for (final req in server) {
    if (req.uri.path == '/set') {
      req.response
        ..statusCode = 200
        ..headers.set('set-cookie', 'shared=yes; Path=/')
        ..write('set');
    } else {
      req.response
        ..statusCode = 200
        ..write(req.headers.value('cookie') ?? '<none>');
    }
    await req.response.close();
  }
}

void main() {
  test('Rust cookie jar 跨 isolate 共享', () async {
    final receive = ReceivePort();
    final serverIso = await Isolate.spawn(_serve, receive.sendPort);
    final port = await receive.first as int;
    receive.close();
    final base = 'http://127.0.0.1:$port';

    // 主 isolate：请求 /set，服务端下发 Set-Cookie
    final set = RustSyncHttp.request('$base/set');
    expect(set?.code, 200);

    // 主 isolate 自己看得到
    final mainEcho = RustSyncHttp.request('$base/echo');
    // ignore: avoid_print
    print('主 isolate  -> ${mainEcho?.body}');

    // worker isolate 是否也看得到
    final mainPort = ReceivePort();
    final iso = await Isolate.spawn(_worker, mainPort.sendPort);
    final workerPort = await mainPort.first as SendPort;
    final reply = ReceivePort();
    workerPort.send(['$base/echo', reply.sendPort]);
    final workerBody = await reply.first as String;
    reply.close();
    mainPort.close();
    iso.kill(priority: Isolate.immediate);
    serverIso.kill(priority: Isolate.immediate);

    // ignore: avoid_print
    print('worker 侧   -> $workerBody');
    expect(mainEcho?.body, contains('shared=yes'));
    expect(workerBody, contains('shared=yes'),
        reason: 'jar 未跨 isolate 共享，java.ajax 与页面请求会各存一份登录态');
  }, timeout: const Timeout(Duration(seconds: 60)));
}
