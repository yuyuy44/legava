import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

/// 上游 ReadRssActivity / RssSortActivity / RssSourceEditActivity 的
/// onMenuOpened 都把 menu_login 设为 !loginUrl.isNullOrBlank()。
void main() {
  const pages = <String>[
    'lib/ui/rss/read/read_rss_activity.dart',
    'lib/ui/rss/read/rss_single_url_page.dart',
    'lib/ui/rss/article/rss_sort_activity.dart',
    'lib/ui/rss/source/edit/rss_source_edit_activity.dart',
  ];

  test('订阅源 4 个页面的登录菜单都带 loginUrl 条件', () {
    for (final path in pages) {
      final lines = File(path).readAsLinesSync();
      final index = lines.indexWhere((line) => line.contains("value: 'login'"));
      expect(index, greaterThan(0), reason: '$path 缺少登录菜单项');
      final before = lines
          .sublist(math.max(0, index - 6), index)
          .join('\n')
          .toLowerCase();
      expect(
        before.contains('loginurl'),
        isTrue,
        reason: '$path 登录菜单没有按 loginUrl 判断',
      );
      expect(
        before.contains('if ('),
        isTrue,
        reason: '$path 登录菜单无条件显示',
      );
    }
  });

  test('单 URL 页的登录动作仍指向 rssSource', () {
    final src = File(
      'lib/ui/rss/read/rss_single_url_page.dart',
    ).readAsStringSync();
    expect(src.contains("sourceType: 'rssSource'"), isTrue);
    expect(src.contains('sourceKey: widget.source.sourceUrl'), isTrue);
  });
}
