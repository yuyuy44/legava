import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iOS 非破坏性页面允许系统边缘右滑返回', () {
    final src = File('lib/helpers/ui/ios_back_gesture.dart').readAsStringSync();
    expect(
      src.contains(
        'defaultTargetPlatform == TargetPlatform.iOS || androidCanPop',
      ),
      isTrue,
    );
    final reader = File('lib/ui/book/read/read_book_activity.dart')
        .readAsStringSync();
    expect(
      reader.contains(
        'if (isIOS && (_isShowingSearchResult || _showMenu)) return true;',
      ),
      isTrue,
    );
  });

  test('搜索/多选/菜单/阅读等页面已接入 iOS 返回策略', () {
    for (final f in [
      'lib/ui/book/source/manage/book_source_activity.dart',
      'lib/ui/rss/source/manage/rss_source_activity.dart',
      'lib/ui/file/file_manage_activity.dart',
      'lib/ui/browser/web_view_activity.dart',
      'lib/ui/rss/read/read_rss_activity.dart',
      'lib/ui/book/audio/audio_play_activity.dart',
      'lib/ui/book/manga/read_manga_activity.dart',
      'lib/ui/book/info/book_info_activity_parts.dart',
      'lib/ui/book/toc/toc_activity.dart',
    ]) {
      expect(
        File(f).readAsStringSync().contains('allowIosSystemBack('),
        isTrue,
        reason: f,
      );
    }
  });
}
