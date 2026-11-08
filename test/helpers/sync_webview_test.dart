import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/sync_webview.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('传入 HTML 时原样返回，不发起请求', () {
    expect(
      SyncWebView.fetch(html: '<html>已有内容</html>', javaScript: 'document.title'),
      '<html>已有内容</html>',
    );
  });

  test('url 为空时返回 null', () {
    expect(SyncWebView.fetch(), isNull);
    expect(SyncWebView.fetch(url: '  '), isNull);
  });

  test('后台渲染结果写缓存后，同步调用优先返回渲染 HTML', () {
    const url = 'https://render-cache.example.com/page';
    const js = 'document.querySelector("p")';
    SyncWebView.putRendered(url, js, '<html>渲染后</html>');
    expect(SyncWebView.fetch(url: url, javaScript: js), '<html>渲染后</html>');
  });

  test('java.webView 在所有作用域同步返回字符串而非 Promise', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('sync_webview_js');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    final bridge = JsBridge(engine, jsExt: source);
    bridge.registerAllSync();
    // 桩：避免真实网络请求，同时验证透传的参数
    bridge.register('syncWebView', (args) {
      final list = args is List ? args : <dynamic>[args];
      return 'STUB:${list.length > 1 ? list[1] : ''}';
    });
    engine.evaluate('var baseUrl = "https://example.com";');
    engine.evaluate(kJavaObjectScript);

    final r = engine.evaluate('''
      JSON.stringify({
        explicit: java.webView(null, 'https://x.test/p', null),
        fallback: java.webView(null, null, null),
        htmlPassthrough: typeof java.webView('<p>x</p>', null, null)
      });
    ''');
    expect(r.isError, false, reason: r.stringResult);
    expect(r.stringResult, contains('"explicit":"STUB:https://x.test/p"'));
    // 省略 url 时回退到 baseUrl
    expect(r.stringResult, contains('"fallback":"STUB:https://example.com"'));
    expect(r.stringResult, contains('"htmlPassthrough":"string"'));
  });
}
