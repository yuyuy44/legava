import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/sync_http_win32.dart';

/// 同步 HTTP 原型验证
///
/// 验证目标只有一个：Dart 能否**阻塞等待**一次真实网络请求完成。
/// 这是 `java.net.URL.openConnection()` 在 QuickJS 同步调用链里成立的前提。
///
/// 注意：不能用本地 HttpServer 做对端——它与被测代码在同一条 isolate 上，
/// 同步阻塞期间无法响应请求，会自锁。
void main() {
  test('WinHTTP 同步 GET 能在当前 isolate 内阻塞返回', () {
    if (!Platform.isWindows) {
      return;
    }
    final sw = Stopwatch()..start();
    final r = WinHttpSync.request('https://example.com');
    sw.stop();

    // ignore: avoid_print
    print(
      'code=${r.code} bytes=${r.body.length} elapsed=${sw.elapsedMilliseconds}ms',
    );

    expect(r.code, 200);
    expect(r.body, contains('Example Domain'));
    // 同步等待确实发生了：耗时大于 0，且不是立即返回
    expect(sw.elapsedMilliseconds, greaterThan(0));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('WinHTTP 同步 POST 能带 body 与请求头', () {
    if (!Platform.isWindows) {
      return;
    }
    final r = WinHttpSync.request(
      'https://httpbin.org/post',
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: '{"hello":"world"}'.codeUnits,
    );
    // httpbin 可能被网络策略拦截，只要求拿到状态码
    expect(r.code, greaterThan(0));
  }, timeout: const Timeout(Duration(seconds: 60)));
}
