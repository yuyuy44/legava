import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 阅读记录接线护栏：
/// RSS 页面必须用 RSS 的 ReadRecordDialog，不能误跳书籍阅读统计页；
/// 每个调用点都要传 onRecordTap，否则点记录只关对话框不打开文章。
void main() {
  const rssEntries = <String>[
    'lib/ui/main/rss/rss_page.dart',
    'lib/ui/rss/article/rss_sort_activity.dart',
    'lib/ui/rss/read/read_rss_activity.dart',
    'lib/ui/rss/read/rss_single_url_page.dart',
  ];

  test('RSS 页面不引用书籍阅读统计页', () {
    final files = Directory('lib/ui/rss')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    for (final file in files) {
      final src = file.readAsStringSync();
      expect(
        src.contains('about/read_record_activity.dart'),
        isFalse,
        reason: '${file.path} 误用了书籍阅读统计页',
      );
    }
  });

  test('每个阅读记录入口都传 onRecordTap', () {
    for (final path in rssEntries) {
      final src = File(path).readAsStringSync();
      expect(src.contains('ReadRecordDialog('), isTrue, reason: path);
      expect(
        src.contains('onRecordTap:'),
        isTrue,
        reason: '$path 漏传 onRecordTap，点记录不会打开文章',
      );
      expect(
        src.contains('openRssReadRecord('),
        isTrue,
        reason: '$path 未使用共享打开逻辑',
      );
    }
  });

  test('单 URL 页传 origin 且不再 push 书籍统计页', () {
    final src = File('lib/ui/rss/read/rss_single_url_page.dart')
        .readAsStringSync();
    expect(src.contains('origin: widget.source.sourceUrl'), isTrue);
    expect(src.contains('ReadRecordActivity()'), isFalse);
    expect(src.contains('article/read_record_dialog.dart'), isTrue);
  });

  test('共享打开逻辑覆盖视频记录并带标题', () {
    final src = File('lib/ui/rss/article/rss_read_record_navigator.dart')
        .readAsStringSync();
    expect(src.contains('article.type == 2'), isTrue);
    expect(src.contains('videoTitle: article.title'), isTrue);
    expect(src.contains('ReadRssActivity('), isTrue);
  });
}
