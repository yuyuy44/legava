import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 书源事件回调的 UI 接线护栏
/// 对应上游 BookInfoActivity / AudioPlayActivity / AudioPlay /
/// ReadBook / ExploreShowViewModel / BookRepository 的调用点
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('书籍详情：分享、复制两个 URL、自定义按钮', () {
    final source = read('lib/ui/book/info/book_info_activity.dart');
    expect(source.contains('SourceCallBack.clickShareBook'), isTrue);
    expect(source.contains('SourceCallBack.clickCopyBookUrl'), isTrue);
    expect(source.contains('SourceCallBack.clickCopyTocUrl'), isTrue);
    expect(source.contains('SourceCallBack.clickCustomButton'), isTrue);
    expect(source.contains('customButton == true'), isTrue);
    // 三态结果：handled / discarded 都跳过默认动作
    expect(
      source.contains('if (outcome.skipsDefaultAction || !mounted) return;'),
      isTrue,
    );
    expect(source.contains('if (await _handledBySource('), isTrue);
    expect(source.contains('outcome.skipsDefaultAction'), isTrue);
  });

  test('阅读保存进度：SAVE_READ', () {
    final source = read('lib/view_models/read_book.dart');
    expect(source.contains('SourceCallBack.saveRead'), isTrue);
    expect(source.contains('SourceCallBack.isEnabled(state.bookSource)'), isTrue);
  });

  test('音频：START_READ / SAVE_READ / END_READ / 自定义按钮', () {
    final model = read('lib/view_models/audio_play.dart');
    expect(model.contains('SourceCallBack.startRead'), isTrue);
    expect(model.contains('SourceCallBack.saveRead'), isTrue);

    final page = read('lib/ui/book/audio/audio_play_activity.dart');
    expect(page.contains('SourceCallBack.endRead'), isTrue);
    expect(page.contains('SourceCallBack.clickCustomButton'), isTrue);
    expect(page.contains('BookType.audio'), isTrue);
    expect(page.contains('customButton == true'), isTrue);
  });

  test('书架增删：ADD_BOOK_SHELF / DEL_BOOK_SHELF 放在仓储层', () {
    final source = read('lib/data/repository/book_repository.dart');
    expect(source.contains('SourceCallBack.addBookShelf'), isTrue);
    expect(source.contains('SourceCallBack.delBookShelf'), isTrue);
    expect(source.contains('removeFromShelfBatch'), isTrue);
    expect(source.contains('SourceCallBack.isEnabled(source)'), isTrue);
  });

  test('8 语言补齐 custom_button，中文照搬上游', () {
    const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];
    for (final locale in locales) {
      final map = jsonDecode(
        read('assets/i18n/$locale.json'),
      ) as Map<String, dynamic>;
      expect(map['custom_button'], isA<String>(), reason: '$locale 缺 key');
      expect((map['custom_button'] as String).trim(), isNotEmpty);
    }
    final zh = jsonDecode(read('assets/i18n/zh.json')) as Map<String, dynamic>;
    expect(zh['custom_button'], '定制按钮');
  });
}
