import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `<useweb>` 简介页里的 java.open 桥：对应上游 WebView addJavascriptInterface
void main() {
  late String source;
  late String webViewUtils;
  setUp(() {
    source = File('lib/ui/book/info/book_intro_web_page.dart').readAsStringSync();
    webViewUtils = File('lib/helpers/webview/webview_utils.dart')
        .readAsStringSync();
  });

  test('简介 WebView 使用统一 JavaBridgeWebView', () {
    expect(source.contains('JavaBridgeWebView('), isTrue);
    expect(source.contains('sourceKey: widget.sourceKey'), isTrue);

    final bridge = File('lib/helpers/webview/java_bridge_web_view.dart')
        .readAsStringSync();
    expect(bridge.contains('Platform.isIOS || Platform.isAndroid'), isTrue);
    expect(bridge.contains('DsbridgeJavaBridgeWebView'), isTrue);
    expect(bridge.contains('PromiseJavaBridgeWebView'), isTrue);
    expect(bridge.contains("namespace: 'java'"), isTrue);
    expect(bridge.contains("dsBridge.call('java.' + name, args)"), isTrue);
    expect(bridge.contains('assets/js/dsbridge.js'), isTrue);
  });

  test('完整 RPC 桥包含上游所有 Promise 方法及 open', () {
    final bridge = File('lib/helpers/webview/web_js_rpc_bridge.dart')
        .readAsStringSync();
    for (final method in [
      'ajaxAwait',
      'connectAwait',
      'getAwait',
      'headAwait',
      'postAwait',
      'webViewAwait',
      'webViewGetSourceAwait',
      'decryptStrAwait',
      'encryptBase64Await',
      'encryptHexAwait',
      'createSignHexAwait',
      'downloadFileAwait',
      'readTxtFileAwait',
      'importScriptAwait',
      'getStringAwait',
    ]) {
      expect(bridge.contains("make('$method')"), isTrue, reason: '缺 $method');
      expect(bridge.contains("case '$method':"), isTrue, reason: '未实现 $method');
    }
    expect(bridge.contains("g.java.open = make('open')"), isTrue);
    expect(bridge.contains("case 'open':"), isTrue);
  });

  test('JS Channel 在 HTML 加载前注册', () {
    expect(
      webViewUtils.contains('final void Function(WebViewController controller)? onControllerReady'),
      isTrue,
    );
    expect(
      webViewUtils.contains('widget.onControllerReady?.call(controller);'),
      isTrue,
    );
    expect(
      webViewUtils.indexOf('widget.onControllerReady?.call(controller);') <
          webViewUtils.indexOf('await loadHtml(controller'),
      isTrue,
    );
  });
}
