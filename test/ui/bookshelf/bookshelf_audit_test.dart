import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 书架/书籍详情模块六维度审查护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('6 个书架 preference 常量齐备且业务不再用裸字符串', () {
    final keys = [
      'showBookshelfReadProgress',
      'bookshelfReadProgressMode',
      'showBookshelfRecentReading',
      'showBookshelfStats',
      'showBooknameLayout',
      'bookshelfMargin',
    ];
    final prefer = read('lib/constants/prefer_key.dart');
    final config = read('lib/helpers/config/app_config.dart');
    for (final key in keys) {
      expect(prefer.contains("'$key'"), isTrue, reason: key);
      // showBookshelfReadProgress 本端由三档 mode 覆盖，无业务读取
      if (key != 'showBookshelfReadProgress') {
        expect(config.contains('PreferKey.$key'), isTrue, reason: key);
        expect(config.contains("'$key'"), isFalse, reason: key);
      }
    }
  });

  test('Video 分组常量与管理名分支', () {
    final src = read('lib/data/entities/book_group.dart');
    expect(src.contains('idVideo = -6'), isTrue);
    expect(src.contains("AppI18n.t('video_type')"), isTrue);
  });

  test('ReadConfig 补 4 个持久化字段与 Book 代理', () {
    final src = read('lib/data/entities/book.dart');
    for (final field in [
      'reverseTocDisplay',
      'tocExpanded',
      'playMode',
      'playSpeed',
    ]) {
      expect(
        src.contains('bool $field;') ||
            src.contains('int $field;') ||
            src.contains('double $field;'),
        isTrue,
        reason: field,
      );
      final cap = field[0].toUpperCase() + field.substring(1);
      expect(src.contains('get$cap'), isTrue, reason: 'getter $field');
      expect(src.contains('set$cap'), isTrue, reason: 'setter $field');
    }
  });

  test('封面同源 Referer：顶层函数 + Book 方法 + 详情页接入', () {
    final src = read('lib/data/entities/book.dart');
    expect(src.contains('String? coverSourceOrigin('), isTrue);
    expect(src.contains('String? getCoverSourceOrigin()'), isTrue);
    final info = read('lib/ui/book/info/book_info_activity.dart');
    expect(info.contains('book.getCoverSourceOrigin()'), isTrue);
    expect(info.contains('sourceOrigin: book.origin,'), isFalse);
  });

  test('批量管理：移出分组 / 恢复两种封面 / cron 输入', () {
    final page = read('lib/ui/book/manage/bookshelf_manage_activity.dart');
    for (final action in [
      'remove_to_group',
      'restore_network_covers',
      'restore_source_covers',
      'auto_task_refresh',
    ]) {
      expect(page.contains("case '$action':"), isTrue, reason: action);
    }
    expect(page.contains('_removeFromGroupRequestCode'), isTrue);
    expect(page.contains('book.group & ~groupId'), isTrue);
    expect(page.contains('CronSchedule.parse('), isTrue);
    expect(page.contains('_promptAndGenerateAutoTasks'), isTrue);

    final vm = read('lib/ui/book/manage/bookshelf_manage_view_model.dart');
    expect(vm.contains('Future<int> restoreNetworkCovers('), isTrue);
    expect(vm.contains('Future<int> restoreSourceCovers('), isTrue);
  });

  test('书籍详情单本任务菜单有上游显隐条件', () {
    final src = read('lib/ui/book/info/book_info_activity.dart');
    final idx = src.indexOf("value: 'auto_task_refresh'");
    final before = src.substring(idx - 250, idx);
    for (final cond in [
      'state.inBookshelf',
      'state.bookSource != null',
      '!book.isLocal',
      'book.canUpdate',
    ]) {
      expect(before.contains(cond), isTrue, reason: cond);
    }
  });

  test('新增 8 个书架文案在 8 语言齐备', () {
    const keys = [
      'restore_network_covers',
      'restore_network_covers_confirm',
      'restore_source_covers',
      'restore_source_covers_confirm',
      'persist_network_covers',
      'update_book_info_toc',
      'update_book_info_toc_submitted',
      'create_book_update_task',
    ];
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
      for (final key in keys) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
  });
  test('书架状态使用精简查询，写回仍回读完整实体', () {
    final vm = File('lib/ui/main/bookshelf/bookshelf_view_model.dart')
        .readAsStringSync();
    expect(vm.contains('final List<BookshelfBook> books;'), isTrue);
    expect(vm.contains('_books.watchBookshelfBooks()'), isTrue);
    expect(vm.contains('_books.getBookshelfBooks()'), isTrue);
    expect(vm.contains('List<BookshelfBook> books,'), isTrue);

    final style2 = File('lib/ui/main/bookshelf/style2/bookshelf_fragment2.dart')
        .readAsStringSync();
    final start = style2.indexOf('Future<void> _updateBookOrder');
    final section = style2.substring(start);
    expect(section.contains('getBooksByBookUrls'), isTrue);
  });

  test('书架本地文件检查异步化并忽略过期结果', () {
    final src = File('lib/ui/main/bookshelf/bookshelf_view_model.dart')
        .readAsStringSync();
    final start = src.indexOf('Future<void> _checkLocalBookFiles');
    final nextMethod = src.indexOf('\n  Future<void> ', start + 10);
    final section = nextMethod < 0
        ? src.substring(start)
        : src.substring(start, nextMethod);
    expect(section.contains('existsSync()'), isFalse);
    expect(section.contains('File(book.bookUrl).exists()'), isTrue);
    expect(section.contains('Future.wait<bool>'), isTrue);
    expect(section.contains('_fileCheckGeneration'), isTrue);
    expect(section.contains('generation != _fileCheckGeneration'), isTrue);
  });
}
