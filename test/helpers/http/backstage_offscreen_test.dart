import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 后台 WebView 离屏会话与 request delegate 资源嗅探
void main() {
  final helper = File('lib/helpers/http/backstage_webview_helper.dart')
      .readAsStringSync();
  final runner =
      File('lib/helpers/http/backstage_webview.dart').readAsStringSync();

  test('优先使用 OffscreenWebViewSession，Overlay 仅作回退', () {
    expect(helper.contains('OffscreenWebViewSession.fromController'), isTrue);
    expect(helper.contains('BackstageWebViewRunner('), isTrue);
    expect(helper.contains('_executeWithOverlay'), isTrue);
    expect(helper.contains('on UnsupportedError'), isTrue);
  });

  test('request delegate 是资源嗅探主路径', () {
    expect(runner.contains('getNetworkCapabilities()'), isTrue);
    expect(runner.contains('caps.httpInterception'), isTrue);
    expect(runner.contains('setRequestDelegate('), isTrue);
    expect(runner.contains("urlPatterns: const <String>['*']"), isTrue);
    expect(runner.contains('WebViewRequestDecision.block()'), isTrue);
    expect(runner.contains('request.isForMainFrame == true'), isTrue);
  });

  test('performance entries 保留为 request delegate 不可用时的兜底', () {
    expect(runner.contains('_requestDelegateInstalled'), isTrue);
    expect(
      runner.contains('if (!_requestDelegateInstalled)'),
      isTrue,
    );
    expect(
      runner.contains('performance.getEntriesByType("resource")'),
      isTrue,
    );
  });
}
