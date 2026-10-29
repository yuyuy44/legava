/// Rust 流式下载（`legava_http_open` / `read` / `cancel` / `close`）回归测试
///
/// 覆盖三件事：
/// 1. 边下边写盘：内容与源一致，进度单调递增
/// 2. 取消：能中断（不需要等整包读完）
/// 3. 4xx：不把错误页写成书
///
/// 服务跑在**独立 isolate**：下载走阻塞 FFI，同 isolate 的服务会自锁。
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/http_stack_config.dart';
import 'package:legava/helpers/http/sync_http_worker.dart';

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

  Uri url(String path) => Uri.parse('http://127.0.0.1:$port$path');

  void stop() => isolate.kill(priority: Isolate.immediate);
}

/// 1MB 的可校验内容（按字节索引生成，便于比对）
Uint8List _payload(int size) {
  final data = Uint8List(size);
  for (var i = 0; i < size; i++) {
    data[i] = i & 0xFF;
  }
  return data;
}

Future<void> _serve(SendPort sendPort) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  sendPort.send(server.port);

  await for (final req in server) {
    switch (req.uri.path) {
      case '/file':
        final data = _payload(1024 * 1024);
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.binary
          ..headers.contentLength = data.length;
        // 分块写，模拟真实网络
        for (var offset = 0; offset < data.length; offset += 64 * 1024) {
          final end = (offset + 64 * 1024).clamp(0, data.length);
          req.response.add(data.sublist(offset, end));
          await req.response.flush();
        }
        break;

      case '/slow':
        // 慢慢吐，给取消留出窗口
        req.response
          ..statusCode = 200
          ..headers.contentLength = 1024 * 1024;
        for (var i = 0; i < 64; i++) {
          req.response.add(Uint8List(16 * 1024));
          await req.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        break;

      case '/404':
        req.response
          ..statusCode = 404
          ..write('not found');
        break;

      default:
        req.response
          ..statusCode = 200
          ..write('ok');
    }
    await req.response.close();
  }
}

void main() {
  late _Server server;
  late Directory tmp;

  setUpAll(() async {
    server = await _Server.start();
    tmp = await Directory.systemTemp.createTemp('legava_dl_test');
  });

  tearDownAll(() async {
    server.stop();
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  test('下载 1MB：内容一致且进度递增', () async {
    final path = '${tmp.path}/file.bin';
    var lastReceived = -1;
    var progressCount = 0;

    final dl = SyncHttpWorker.instance.startDownload(
      url: server.url('/file').toString(),
      path: path,
      onProgress: (received, total) {
        expect(received, greaterThanOrEqualTo(lastReceived),
            reason: '进度不应回退');
        lastReceived = received;
        progressCount++;
      },
    );
    final result = await dl.done;

    expect(result.ok, isTrue, reason: result.error);
    expect(progressCount, greaterThan(1), reason: '应该有中间进度');
    final saved = await File(path).readAsBytes();
    expect(saved.length, 1024 * 1024);
    expect(saved, equals(_payload(1024 * 1024)));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('取消：能中断且不留下完整文件', () async {
    final path = '${tmp.path}/slow.bin';
    var cancelled = false;

    late final RustDownload dl;
    dl = SyncHttpWorker.instance.startDownload(
      url: server.url('/slow').toString(),
      path: path,
      onProgress: (received, total) {
        // 收到第一块就取消
        if (!cancelled && received > 0) {
          cancelled = true;
          dl.cancel();
        }
      },
    );
    final result = await dl.done;

    expect(result.ok, isFalse);
    final size = File(path).existsSync() ? await File(path).length() : 0;
    expect(size, lessThan(1024 * 1024),
        reason: '取消后不应写完整个文件');
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('4xx 不写成文件', () async {
    final path = '${tmp.path}/404.bin';
    final dl = SyncHttpWorker.instance.startDownload(
      url: server.url('/404').toString(),
      path: path,
    );
    final result = await dl.done;
    expect(result.ok, isFalse);
    expect(result.error, contains('404'));
    expect(File(path).existsSync(), isFalse);
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('开关关闭时仍可用（下载与规则共用同一个开关）', () {
    // 这里只断言开关语义：下载路径同样读 HttpStackConfig.rulesUseRust，
    // 关掉后 DownloadService 会走 Dio（见 download_service 的分支）。
    expect(HttpStackConfig.rulesUseRust, isTrue);
    HttpStackConfig.useRustForRules = false;
    expect(HttpStackConfig.rulesUseRust, isFalse);
    HttpStackConfig.useRustForRules = true;
  });
}
