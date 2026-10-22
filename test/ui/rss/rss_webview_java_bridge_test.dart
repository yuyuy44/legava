import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/rss/read/rss_webview_java_bridge.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import '../../helpers/test_setup.dart';

/// WebView 内 `java` 桥的 shim 冒烟测试
///
/// 只验证注入脚本本身可求值、`put/get` 保持同步语义（对应上游
/// `addJavascriptInterface` 的同步调用）。真正的 Dart 回调需要
/// InAppWebView，无法在单测里构造。
void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupDllPath();
  });

  test('shim 定义 java.* 且 put/get 同步可用', () {
    final runtime = JsEngineManager.createRuntime();
    final inject = runtime.evaluate(
      RssWebViewJavaBridge.shimJs
          .replaceFirst('__JAVA_TAG__', "'测试源'")
          .replaceFirst('__JAVA_SOURCE__', 'null'),
    );
    expect(inject.isError, isFalse, reason: inject.stringResult);

    for (final method in const [
      'put',
      'get',
      'searchBook',
      'addBook',
      'showPhoto',
      'open',
      'setContent',
      'setBaseUrl',
      'setRedirectUrl',
      'getTag',
      'getSource',
      'getString',
      'getStringList',
      'getElement',
      'getElements',
    ]) {
      expect(
        runtime.evaluate('typeof java.$method').stringResult,
        'function',
        reason: 'java.$method 应存在',
      );
    }

    // put 同步返回写入值，get 同步读回
    expect(runtime.evaluate('java.put("token","abc")').stringResult, 'abc');
    expect(runtime.evaluate('java.get("token")').stringResult, 'abc');
    expect(runtime.evaluate('java.get("missing")').stringResult, '');
    expect(runtime.evaluate('java.getTag()').stringResult, '测试源');

    // 重复注入不应覆盖已有对象（页面导航后 onLoadStop 会重复注入）
    runtime.evaluate(
      RssWebViewJavaBridge.shimJs
          .replaceFirst('__JAVA_TAG__', "'另一个'")
          .replaceFirst('__JAVA_SOURCE__', 'null'),
    );
    expect(runtime.evaluate('java.getTag()').stringResult, '测试源');
  });

  test('请求/响应协议：postMessage 带 id/method/args，resolve 回填结果', () {
    final runtime = JsEngineManager.createRuntime();
    // 模拟 Dart 侧的 JavaScriptChannel
    runtime.evaluate('''
      var __sent = [];
      var LegadoJavaBridge = {
        postMessage: function(msg) { __sent.push(msg); }
      };
    ''');
    runtime.evaluate(
      RssWebViewJavaBridge.shimJs
          .replaceFirst('__JAVA_TAG__', "'源'")
          .replaceFirst('__JAVA_SOURCE__', 'null'),
    );

    // 调用 java.getString：应该往通道发一条 {id,m,a} 的 JSON
    runtime.evaluate('java.getString("a@text")');
    final sent = runtime.evaluate('__sent[0]');
    expect(sent.isError, isFalse);
    final text = sent.stringResult;
    expect(text, contains('"m":"getString"'));
    expect(text, contains('"a":["a@text"]'));
    expect(text, contains('"id":"r1"'));

    // 第二次调用 id 递增，且 args 正确
    runtime.evaluate('java.getStringList("li@text")');
    final second = runtime.evaluate('__sent[1]').stringResult;
    expect(second, contains('"id":"r2"'));
    expect(second, contains('"m":"getStringList"'));

    // resolve 未知 id 不应抛错（Dart 回填时可能已超时）
    final resolve = runtime.evaluate("__legadoJavaResolve('nope', 'x'); 1");
    expect(resolve.isError, isFalse);
  });
}
