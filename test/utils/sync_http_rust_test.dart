import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/sync_http_rust.dart';

void main() {
  test('Rust 同步 HTTP：GET 并返回状态码与正文', () {
    if (!Platform.isWindows) {
      // iOS / Android 需先在原生工程里链接静态库才有符号
      return;
    }
    final started = DateTime.now();
    final r = RustSyncHttp.request('https://example.com');
    final elapsed = DateTime.now().difference(started).inMilliseconds;
    if (r == null) {
      fail('RustSyncHttp 不可用（dll 未找到或请求失败）');
    }
    // ignore: avoid_print
    print('[rust http] code=${r.code} bytes=${r.bodyBytes.length} ${elapsed}ms');
    expect(r.code, 200);
    expect(r.body, contains('Example Domain'));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('Rust 同步 HTTP：响应头可读（键小写）', () {
    if (!Platform.isWindows) return;
    final r = RustSyncHttp.request('https://example.com');
    if (r == null) {
      fail('RustSyncHttp 不可用');
    }
    expect(r.headers, isNotEmpty);
    expect(r.headers.containsKey('content-type'), isTrue);
    // ignore: avoid_print
    print('[rust http] headers=${r.headers.keys.take(6).join(",")}');
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('原生库可用性标记', () {
    if (!Platform.isWindows) return;
    expect(RustSyncHttp.isAvailable, isTrue);
  });
}
