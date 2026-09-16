import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/js_engine/js_engine_manager.dart';
import 'package:legava_flutter/utils/js_engine/fetch_polyfill.dart';
import '../../helpers/test_setup.dart'; // setupDllPath

/// JS 引擎测试需先预加载 native 库：`flutter test` 运行在 Dart VM，
/// 不走插件管线，不会自动链接 quickjs_c_bridge_plugin.dll。

/// 验证 JS 引擎具备 XMLHttpRequest 与 fetch 能力
///
/// 背景：切换到 quickjs_engine 后，其 `enableFetch()` 会去加载
/// 'packages/flutter_js/assets/js/fetch.js'（旧包 asset，已移除）而抛异常。
/// 现改为启用本包自带的 XHR + 注入内联 polyfill，此处确认能力确实存在。
void main() {
  setUpAll(setupDllPath);

  test('引擎暴露 XMLHttpRequest', () {
    final manager = JsEngineManager.createSync();
    addTearDown(() => manager.dispose());

    final r = manager
        .createEngine('xhr-probe')
        .evaluate('typeof XMLHttpRequest');
    expect(r.stringResult, 'function', reason: 'XHR 应已注册');
  });

  test('引擎暴露 fetch', () {
    final manager = JsEngineManager.createSync();
    addTearDown(() => manager.dispose());

    final r = manager.createEngine('fetch-probe').evaluate('typeof fetch');
    expect(r.stringResult, 'function', reason: 'fetch polyfill 应已注入');
  });

  test('fetch 调用返回 Promise', () {
    final manager = JsEngineManager.createSync();
    addTearDown(() => manager.dispose());

    final r = manager.createEngine('fetch-promise').evaluate('''
      var p = fetch('https://example.invalid/');
      (typeof p.then === 'function') ? 'promise' : typeof p;
    ''');
    expect(r.stringResult, 'promise', reason: 'fetch 应返回 Promise');
  });

  test('polyfill 源码非空且包含 fetch 定义', () {
    expect(fetchPolyfillJs, isNotEmpty);
    expect(fetchPolyfillJs, contains('function fetch(url, options)'));
    expect(fetchPolyfillJs, contains('new XMLHttpRequest()'));
  });
}
