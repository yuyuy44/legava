import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/sync_webview.dart';
import 'package:legava/helpers/webview_prerender.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('预渲染能提取脚本里的字面量 WebView URL', () {
    const script = r'''
      var a = java.webView(null, "https://example.com/p", null);
      var b = jv.webView(null, 'https://other.test/q', null);
      var c = java.webView(null, url + "/dynamic", null);
      var d = java.ajax("https://not-webview.test/x");
      JSON.stringify([a, b, c, d]);
    ''';
    final urls = WebViewPrerender.collectUrls(script);
    expect(urls, contains('https://example.com/p'));
    expect(urls, contains('https://other.test/q'));
    expect(urls.length, 2);
    expect(urls, isNot(contains('https://not-webview.test/x')));
  });

  test('预渲染结果在同步求值里首次即可命中（含不同 js 参数）', () {
    const url = 'https://prerender.example.com/page';
    // 模拟预渲染阶段写入（javaScript 为 null）
    SyncWebView.putRendered(url, null, '<html>渲染完成</html>');

    expect(SyncWebView.fetch(url: url), '<html>渲染完成</html>');
    // 脚本传了 js 参数时按 URL 兜底命中
    expect(
      SyncWebView.fetch(url: url, javaScript: 'document.title'),
      '<html>渲染完成</html>',
    );
    expect(SyncWebView.hasRendered(url, null), true);
  });

  test('端到端：java.webView 同步返回预渲染缓存内容', () {
    const url = 'https://prerender-e2e.example.com/page';
    SyncWebView.putRendered(url, null, '<html>E2E 渲染</html>');

    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('webview_prerender_e2e');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    final bridge = JsBridge(engine, jsExt: source);
    bridge.registerAllSync();
    engine.evaluate(kJavaObjectScript);

    // 用真实 syncWebView 桥（会命中缓存，不会发网络请求）
    final r = engine.evaluate(
      "java.webView(null, '$url', null)",
    );
    expect(r.isError, false, reason: r.stringResult);
    expect(r.stringResult, '<html>E2E 渲染</html>');
  });
}
