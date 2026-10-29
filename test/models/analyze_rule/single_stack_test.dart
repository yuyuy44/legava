/// 书源规则请求的**单栈路径**（Rust）回归测试
///
/// 背景：部分站点（如 zzbook.net，`server: 99cache`）把防爬 token 绑在
/// **铸造它的 TLS 指纹**上。`java.ajax` 走 Rust/rustls 铸 token，若页面请求
/// 走 Dio/dart:io，指纹不同 → 服务端判无效 → 回 278 字节壳页 → 列表恒为 0，
/// 且没有任何日志线索。详见 `docs/http-single-stack.md`。
///
/// 这里用本地回声服务锁定「AnalyzeUrl 确实走 Rust」这件事本身：
/// - 状态码 / 正文 / 响应头都要能从 Rust 响应正确映射到 `StrResponse`
/// - `StrResponse.headers` 不能是空 Map（书源大量依赖它判断 Content-Type、
///   Location 等；Rust 路径没有 `dioResponse`，曾经就是空的）
/// - 关掉开关时要能退回 Dio
///
/// 服务跑在**独立 isolate**：单栈路径在 worker 里阻塞，若服务在同一 isolate
/// 就会自锁（这也是 `pkgSyncAjax` 对回环地址特判的原因）。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/http_stack_config.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';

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
    final path = req.uri.path;
    if (path == '/echo') {
      req.response
        ..statusCode = 200
        ..headers.set('x-test-head', 'yes')
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'method': req.method,
          'cookie': req.headers.value('cookie') ?? '',
          'ua': req.headers.value('user-agent') ?? '',
          'body': await utf8.decoder.bind(req).join(),
        }));
    } else if (path == '/redirect') {
      req.response
        ..statusCode = 302
        ..headers.set('location', '/echo')
        ..write('');
    } else if (path == '/404') {
      req.response
        ..statusCode = 404
        ..write('风控提示：请求过于频繁');
    } else {
      req.response
        ..statusCode = 200
        ..write('hello single stack');
    }
    await req.response.close();
  }
}

void main() {
  late _Echo echo;

  setUpAll(() async => echo = await _Echo.start());
  tearDownAll(() => echo.stop());

  tearDown(() => HttpStackConfig.useRustForRules = true);

  test('单栈路径可用（原生库就绪时默认开启）', () {
    expect(HttpStackConfig.rustAvailable, isTrue,
        reason: '原生库不可用时这些用例没有意义');
    expect(HttpStackConfig.rulesUseRust, isTrue);
  });

  test('GET：正文 / 状态码 / 响应头都正确映射', () async {
    final au = AnalyzeUrl(mUrl: echo.url('/plain').toString());
    final r = await au.getStrResponseAwait();
    expect(r.code, 200);
    expect(r.body, 'hello single stack');
    expect(r.headers, isNotEmpty, reason: 'Rust 路径曾把响应头丢成空 Map');
    expect(r.headers['content-type'], contains('text/plain'));
  });

  test('HEAD：响应头可读（书源用 HEAD 探活）', () async {
    final au = AnalyzeUrl(
      mUrl: '${echo.url('/echo')},{"method":"HEAD"}',
    );
    final r = await au.getStrResponseAwait();
    expect(r.code, 200);
    expect(r.headers['x-test-head'], 'yes');
  });

  test('POST：请求体与 Cookie 头都送出去了', () async {
    final au = AnalyzeUrl(
      mUrl: '${echo.url('/echo')},{"method":"POST","body":"s=abc",'
          '"headers":{"Cookie":"k=v"}}',
    );
    final r = await au.getStrResponseAwait();
    final payload = jsonDecode(r.body ?? '{}') as Map<String, dynamic>;
    expect(payload['method'], 'POST');
    expect(payload['body'], 's=abc');
    expect(payload['cookie'], contains('k=v'));
  });

  test('4xx 也回正文（书源靠它识别风控）', () async {
    final au = AnalyzeUrl(mUrl: echo.url('/404').toString());
    final r = await au.getStrResponseAwait();
    expect(r.code, 404);
    expect(r.body, contains('风控'));
  });

  test('重定向：finalUrl 指向最终地址', () async {
    final au = AnalyzeUrl(mUrl: echo.url('/redirect').toString());
    final r = await au.getStrResponseAwait();
    expect(r.code, 200);
    expect(r.url, endsWith('/echo'));
  });

  test('关掉开关后退回 Dio，行为保持一致', () async {
    HttpStackConfig.useRustForRules = false;
    final au = AnalyzeUrl(mUrl: echo.url('/plain').toString());
    final r = await au.getStrResponseAwait();
    expect(r.code, 200);
    expect(r.body, 'hello single stack');
    // Dio 路径靠 dioResponse 提供响应头
    expect(r.headers, isNotEmpty);
  });
}
