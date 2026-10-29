/// `UnifiedHttp`（旁路请求的统一入口）回归测试
///
/// 这层是远程 jsLib、RSS 源校验、书架刷新、图片另存等请求的唯一出口。
/// 之前它们各自用 `HttpHelper`（dart:io），对做指纹校验的站点会被拒；
/// 现在默认走 Rust 单栈，开关关闭时回退 Dio。
///
/// 服务跑在独立 isolate：Rust 路径在 worker 里阻塞，同 isolate 会自锁。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/http_stack_config.dart';
import 'package:legava/helpers/http/unified_http.dart';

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

  Uri url(String path) => Uri.parse('http://127.0.0.1:$port$path');

  void stop() => isolate.kill(priority: Isolate.immediate);
}

Future<void> _serve(SendPort sendPort) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  sendPort.send(server.port);
  await for (final req in server) {
    if (req.uri.path == '/file') {
      final data = List<int>.generate(4096, (i) => i & 0xFF);
      req.response
        ..statusCode = 200
        ..headers.contentType = ContentType.binary
        ..headers.contentLength = data.length
        ..add(data);
    } else {
      req.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..headers.set('x-test', 'yes')
        ..write(jsonEncode({
          'method': req.method,
          'ua': req.headers.value('user-agent') ?? '',
          'body': await utf8.decoder.bind(req).join(),
        }));
    }
    await req.response.close();
  }
}

void main() {
  late _Echo echo;
  late Directory tmp;

  setUpAll(() async {
    echo = await _Echo.start();
    tmp = await Directory.systemTemp.createTemp('legava_unified_test');
  });

  tearDownAll(() async {
    echo.stop();
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  tearDown(() => HttpStackConfig.useRustForRules = true);

  test('GET 返回正文、状态码与响应头', () async {
    final r = await UnifiedHttp().get(echo.url('/echo').toString());
    expect(r.code, 200);
    expect(r.headers['x-test'], 'yes');
    expect(jsonDecode(r.body!)['method'], 'GET');
  });

  test('POST 带请求体', () async {
    final r = await UnifiedHttp().post(
      echo.url('/echo').toString(),
      body: 'a=1',
    );
    final payload = jsonDecode(r.body!) as Map<String, dynamic>;
    expect(payload['method'], 'POST');
    expect(payload['body'], 'a=1');
  });

  test('HEAD 只取响应头', () async {
    final r = await UnifiedHttp().head(echo.url('/echo').toString());
    expect(r.code, 200);
    expect(r.headers['x-test'], 'yes');
  });

  test('download 写文件成功', () async {
    final path = '${tmp.path}/f.bin';
    final ok = await UnifiedHttp().download(
      echo.url('/file').toString(),
      path,
    );
    expect(ok, isTrue, reason: UnifiedHttp().lastError);
    expect(await File(path).length(), 4096);
  });

  test('getBytes 返回原始字节', () async {
    final bytes = await UnifiedHttp().getBytes(
      echo.url('/file').toString(),
    );
    expect(bytes, isNotNull);
    expect(bytes!.length, 4096);
  });

  test('开关关闭后回退 Dio，行为一致', () async {
    HttpStackConfig.useRustForRules = false;
    final r = await UnifiedHttp().get(echo.url('/echo').toString());
    expect(r.code, 200);
    expect(jsonDecode(r.body!)['method'], 'GET');
  });
}
