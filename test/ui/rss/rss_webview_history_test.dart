import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 订阅源阅读页的 WebView 历史必须与浏览器页一致：
/// onPageStarted 记录地址并截断前进分支，onPageFinished 回填标题，
/// 且必须设置 titleProvider，否则历史条目只有 URL、连续跳转还会错位。
void main() {
  const pages = <String>[
    'lib/ui/rss/read/read_rss_activity.dart',
    'lib/ui/rss/read/rss_single_url_page.dart',
  ];

  test('两个阅读页都在 onPageStarted 记录历史', () {
    for (final path in pages) {
      final src = File(path).readAsStringSync();
      // 以 _history.onPageStarted 为锚点，确认它位于 onPageStarted 回调内：
      // 页面可能有多处 onPageStarted（导航拦截 / delegate），不能只取第一处。
      final historyCall = src.indexOf('_history.onPageStarted(');
      expect(historyCall, greaterThan(0), reason: path);
      final precedingCallback = src.lastIndexOf('onPageStarted:', historyCall);
      expect(precedingCallback, greaterThan(0), reason: path);
      expect(
        historyCall - precedingCallback < 400,
        isTrue,
        reason: '$path 的 _history.onPageStarted 不在 onPageStarted 回调内',
      );
    }
  });

  test('两个阅读页都在 onPageFinished 回填历史标题', () {
    for (final path in pages) {
      final src = File(path).readAsStringSync();
      final historyCall = src.indexOf('_history.onPageFinished(');
      expect(historyCall, greaterThan(0), reason: path);
      final precedingCallback = src.lastIndexOf('onPageFinished:', historyCall);
      expect(precedingCallback, greaterThan(0), reason: path);
      expect(
        historyCall - precedingCallback < 400,
        isTrue,
        reason: '$path 的 _history.onPageFinished 不在 onPageFinished 回调内',
      );
    }
  });

  test('两个阅读页都设置了 titleProvider', () {
    for (final path in pages) {
      final src = File(path).readAsStringSync();
      expect(
        src.contains('_history.titleProvider ='),
        isTrue,
        reason: '$path 未设置 titleProvider，历史条目拿不到标题',
      );
    }
  });
}
