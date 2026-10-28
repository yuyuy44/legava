import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';
import 'package:legava/utils/sync_http_win32.dart';

import 'test_setup.dart';

/// 关键验证：QuickJS 的**同步桥**里跑阻塞式 HTTP 会不会死锁
///
/// `java.net.URL.openConnection()` 的语义是：JS 一路同步调用下去，
/// `getResponseCode()` / `getInputStream()` 当场拿到结果。本端唯一可能
/// 实现它的路径是「JsBridge 同步通道 + Dart 侧阻塞 IO」。
///
/// 如果这个测试超时，说明 QuickJS 与 Dart 在同一条 isolate 上，
/// 同步阻塞会让事件循环停摆——那么 openConnection 这条路就彻底不可行。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  test('同步桥内阻塞调用 WinHTTP 能返回结果且不死锁', () {
    if (!Platform.isWindows) {
      return;
    }
    final engine = JsEngineManager.createRuntime();
    final bridge = JsBridge(engine);
    bridge.register('pkgSyncHttp', (args) {
      final url = (args is List && args.isNotEmpty) ? args[0].toString() : '';
      if (url.isEmpty) return '';
      return WinHttpSync.request(url).body;
    });

    final sw = Stopwatch()..start();
    final result = engine.evaluate('''
      var body = pkgSyncHttp('https://example.com');
      body.length + '|' + (body.indexOf('Example Domain') >= 0);
    ''');
    sw.stop();

    // ignore: avoid_print
    print('sync bridge result=${result.stringResult} elapsed=${sw.elapsedMilliseconds}ms');

    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, endsWith('|true'));
    expect(sw.elapsedMilliseconds, greaterThan(0));
  }, timeout: const Timeout(Duration(seconds: 60)));
}
