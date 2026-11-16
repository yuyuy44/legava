import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 半屏 WebView 接线护栏 - 对应上游 BottomWebViewDialog.kt
void main() {
  test('组件具备加载 url/html、进度、错误重试与关闭', () {
    final source = File(
      'lib/ui/widget/dialog/bottom_web_view_sheet.dart',
    ).readAsStringSync();

    expect(source.contains('showModalBottomSheet<void>'), isTrue);
    // 上游是 0.75 半屏；本端允许 JS 覆盖高度但限制在 0.2..1.0。
    expect(source.contains('double heightFactor = 0.75,'), isTrue);
    expect(source.contains('heightFactor: heightFactor.clamp(0.2, 1.0)'), isTrue);
    expect(source.contains('wv.createWebViewController'), isTrue);
    expect(source.contains('loadHtmlString'), isTrue);
    expect(source.contains('wv.loadUrl'), isTrue);
    expect(source.contains('onProgress'), isTrue);
    expect(source.contains('onWebResourceError'), isTrue);
    // 子框架错误忽略，只在主框架失败时提示
    expect(source.contains('isForMainFrame == false'), isTrue);
    expect(source.contains("'retry'.getString(context)"), isTrue);
    expect(source.contains("'copied_to_clipboard'.getString(context)"), isTrue);
  });

  test('java.open 的浏览器形态走半屏，而不是静默丢弃', () {
    final actions = File(
      'lib/ui/rss/read/rss_js_actions_impl.dart',
    ).readAsStringSync();
    expect(actions.contains('showBottomWebViewSheet'), isTrue);
    // default 分支必须有，否则未知 name 的 url 会被忽略
    expect(actions.contains('default:'), isTrue);
  });
}
