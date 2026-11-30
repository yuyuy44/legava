import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 搜索/换源模块六维度审查护栏（批次A + 已安全闭合的批次B项）
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('3 个全文搜索 preference 常量齐备且无裸字面量', () {
    final prefer = read('lib/constants/prefer_key.dart');
    final config = read('lib/helpers/config/app_config.dart');
    for (final key in [
      'contentSearchScope',
      'contentSearchReplace',
      'contentSearchRegex',
    ]) {
      expect(prefer.contains("'$key'"), isTrue, reason: key);
      expect(config.contains('PreferKey.$key'), isTrue, reason: key);
      expect(config.contains("'$key'"), isFalse, reason: key);
    }
  });

  test('字数测量开关按上游隐式开启，关闭时联动归零', () {
    final src = read('lib/helpers/config/app_config.dart');
    final start = src.indexOf('bool get changeSourceLoadWordCount');
    final body = src.substring(start, start + 700);
    expect(body.contains('changeSourceSortRespondTime'), isTrue);
    expect(body.contains('changeSourceWordCountFilterMode != 0'), isTrue);
    expect(body.contains('changeSourceWordCountFilterMode = 0'), isTrue);
  });

  test('换源迁移持久化封面，避免历史封面丢失', () {
    final src = read('lib/data/entities/book.dart');
    final start = src.indexOf('newBook.customCoverUrl = customCoverUrl');
    expect(
      src.substring(start, start + 200).contains('newBook.persistedCoverUrl'),
      isTrue,
    );
  });

  test('搜索范围弹窗空输入加载全部书源；失效范围自动回退', () {
    final dialog = read('lib/ui/book/search/search_scope_dialog.dart');
    expect(dialog.contains('flowEnabled().first'), isTrue);
    expect(dialog.contains('_sourceSearchText.trim().isEmpty'), isTrue);

    final activity = read('lib/ui/book/search/book_search_activity.dart');
    final start = activity.indexOf(
      'List<PopupMenuEntry<String>> _buildGroupMenuItems()',
    );
    final body = activity.substring(start, start + 700);
    expect(body.contains("_searchScope.update('')"), isTrue);
    expect(body.contains('_groups.contains(name)'), isTrue);
  });

  test('已读标识按 displayBookName + displayAuthor 集合匹配', () {
    final activity = read('lib/ui/book/search/book_search_activity.dart');
    expect(
      activity.contains('Map<String, Set<String>> _readRecordIndex'),
      isTrue,
    );
    expect(activity.contains('record.displayBookName.trim()'), isTrue);
    expect(activity.contains('record.displayAuthor.trim()'), isTrue);
    expect(
      activity.contains('authors.any((it) => it.isEmpty || it == author)'),
      isTrue,
    );
    expect(activity.contains('unawaited(_loadReadRecordIndex())'), isTrue);
  });

  test('/search 路由透传 keyword 与 searchScope', () {
    final router = read('lib/ui/app_router.dart');
    expect(router.contains("state.uri.queryParameters['keyword']"), isTrue);
    expect(router.contains("state.uri.queryParameters['searchScope']"), isTrue);
  });

  test('搜索范围移除分组会持久化', () {
    final scope = read('lib/ui/book/search/search_scope.dart');
    final start = scope.indexOf('void remove(String scopeToRemove)');
    final body = scope.substring(start, start + 320);
    expect(body.contains('save();'), isTrue);
  });

  test('目录搜索匹配数本地化且带总量', () {
    final src = read('lib/ui/book/toc/toc_activity.dart');
    expect(src.contains('I18nFmt.tocSearchMatchCount('), isTrue);
    expect(src.contains("'(\${tocState.chapterList.length})'"), isFalse);
  });

  test('换源结果列表有顶部/底部快速滚动', () {
    final src = read('lib/ui/book/changesource/change_book_source_dialog.dart');
    expect(src.contains('Icons.vertical_align_top'), isTrue);
    expect(src.contains('Icons.vertical_align_bottom'), isTrue);
    expect(src.contains('maxScrollExtent'), isTrue);
  });

  test('换源落库走事务替换：记录快照 + 备忘录，非删旧插新', () {
    final src = read('lib/view_models/read_book_parts.dart');
    final start = src.indexOf('Future<void> changeTo(');
    final body = src.substring(start, start + 2600);
    expect(body.contains('appDb.bookDao.replaceBook('), isTrue);
    expect(body.contains('_saveReadRecordOnSourceChange()'), isTrue);
    expect(body.contains('appDb.bookDao.deleteBook('), isFalse);

    final dao = read('lib/data/dao/book_dao.dart');
    final replace = dao.indexOf('Future<void> replaceBook(');
    expect(
      dao.substring(replace, replace + 500).contains('transaction('),
      isTrue,
    );
    expect(
      dao.substring(replace, replace + 500).contains('copyNewerMemo('),
      isTrue,
    );
  });

  test('删除当前源必须先换源成功再删，避免源丢失', () {
    final src = read('lib/ui/book/changesource/change_book_source_dialog.dart');
    final start = src.indexOf('final isCurrentSource =');
    final body = src.substring(start);
    expect(body.contains('if (!isCurrentSource)'), isTrue);
    final success = body.indexOf('await bookInfoNotifier.changeToSource(');
    expect(success, greaterThanOrEqualTo(0));
    final after = body.substring(
      success,
      (success + 700).clamp(0, body.length),
    );
    expect(after.contains('await notifier.deleteSource('), isTrue);
    expect(
      after.indexOf('navigator.pop(true)') > after.indexOf('deleteSource('),
      isTrue,
    );
  });

  test('2 个目录搜索文案在 8 语言齐备', () {
    for (final locale in [
      'zh',
      'en',
      'zh_TW',
      'zh_HK',
      'ja',
      'pt',
      'es',
      'vi',
    ]) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in ['toc_search_match_count', 'toc_volume_title_match']) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
  });
  test('操作后排序对齐上游：搜索四层、换源双测量、分段换源选项', () {
    final searchModel = read('lib/view_models/search_model.dart');
    expect(searchModel.contains('final tagsData = <SearchBook>[]'), isTrue);
    expect(searchModel.contains("book.kind?.contains(searchKey)"), isTrue);
    expect(searchModel.contains('stableByOriginCount(tagsData)'), isTrue);

    final filter = read('lib/view_models/web_book.dart');
    expect(
      filter.contains(
        'bool Function(String name, String author, String? kind)? filter',
      ),
      isTrue,
    );
    final bookList = read('lib/models/web_book/book_list.dart');
    expect(
      bookList.contains(
        'filter(searchBook.name, searchBook.author, searchBook.kind)',
      ),
      isTrue,
    );

    final options = read(
      'lib/ui/book/changesource/change_source_result_options.dart',
    );
    expect(
      RegExp(r'firstMeasured = first\.hasMeasurement').hasMatch(options),
      isTrue,
    );

    final chapter = read(
      'lib/ui/book/changesource/change_chapter_source_view_model.dart',
    );
    expect(chapter.contains('applyChangeSourceResultOptions('), isTrue);
    expect(
      chapter.contains('responseTimeComparator(_defaultComparator)'),
      isTrue,
    );
    expect(chapter.contains('pinnedBookUrl: state.book?.bookUrl'), isTrue);

    final chapterDialog = read(
      'lib/ui/book/changesource/change_chapter_source_dialog.dart',
    );
    expect(chapterDialog.contains("value: 'sort_respond_time'"), isTrue);
    expect(chapterDialog.contains("value: 'word_count_filter'"), isTrue);
  });
}
