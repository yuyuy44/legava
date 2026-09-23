import 'package:flutter_test/flutter_test.dart';

import 'package:legava/utils/js_engine/js_engine_manager.dart';
import 'package:legava/utils/js_engine/fetch_polyfill.dart';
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

    // 要点：不要真的发网络请求。
    // quickjs_engine 的 `enableXhr()` 会起一个 40ms 轮询 Timer，在
    // `pendingCalls.forEach((e) async { await httpClient.get(...) })` 里发请求——
    // async 回调没人 await，网络失败时 ClientException 就是**未捕获异步异常**。
    // 它发生在 root zone 的 Timer 里，测试框架会把这笔账算到"当时正在跑的那个
    // 用例"头上，表现为随机失败（DNS 失败落在哪个用例的时间窗里是不确定的）。
    // 所以这里先桩掉 XMLHttpRequest，只验证 polyfill 确实返回 Promise。
    final r = manager.createEngine('fetch-promise').evaluate('''
      var __RealXHR = XMLHttpRequest;
      XMLHttpRequest = function () {
        this.status = 200;
        this.statusText = 'OK';
        this.responseText = '';
        this.responseURL = '';
        this.open = function () {};
        this.send = function () {};
        this.setRequestHeader = function () {};
        this.getAllResponseHeaders = function () { return ''; };
      };
      var p = fetch('https://example.invalid/');
      XMLHttpRequest = __RealXHR;
      (typeof p === 'object' && typeof p.then === 'function') ? 'promise' : typeof p;
    ''');
    expect(r.stringResult, 'promise', reason: 'fetch 应返回 Promise');
  });

  test('polyfill 源码非空且包含 fetch 定义', () {
    expect(fetchPolyfillJs, isNotEmpty);
    expect(fetchPolyfillJs, contains('function fetch(url, options)'));
    expect(fetchPolyfillJs, contains('new XMLHttpRequest()'));
  });
}
