import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/app_paths.dart';

void main() {
  setUp(() {
    AppPaths.setRootForTest(Directory.systemTemp.path);
  });

  tearDown(() {
    AppPaths.setRootForTest(null);
  });

  test('导出目录位于应用数据根目录下', () async {
    final dir = await AppPaths.exportDir;
    expect(dir, contains('export'));
    expect(Directory(dir).existsSync(), isTrue);
  });

  test('封面目录位于应用数据根目录下', () async {
    final dir = await AppPaths.coversDir;
    expect(dir, contains('covers'));
    expect(Directory(dir).existsSync(), isTrue);
  });

  test('封面迁移不受旧总体迁移标记阻断', () {
    final src = File('lib/utils/app_paths.dart').readAsStringSync();
    final start = src.indexOf('static Future<void> migrateLegacyLayout()');
    final cover = src.indexOf('_migrateLegacyCovers()', start);
    final marker = src.indexOf('if (await marker.exists()) return;', start);
    expect(cover, greaterThan(start));
    expect(marker, greaterThan(start));
    expect(cover, lessThan(marker), reason: '后来加入的封面迁移必须独立于早期 .migrated 标记执行');
  });

  test('封面路径生成点统一走 AppPaths.coversDir', () {
    for (final path in [
      'lib/models/local_book/epub_file.dart',
      'lib/models/local_book/pdf_file.dart',
      'lib/models/local_book/mobi_file.dart',
      'lib/models/local_book/umd_file.dart',
      'lib/view_models/local_book.dart',
      'lib/ui/config/cover_config_fragment.dart',
      'lib/ui/config/welcome_config_fragment.dart',
      'lib/ui/book/group/group_edit_dialog.dart',
      'lib/ui/book/info/edit/book_info_edit_activity.dart',
      'lib/ui/book/manage/bookshelf_manage_view_model.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(src.contains('AppPaths.coversDir'), isTrue, reason: path);
      if (path == 'lib/view_models/local_book.dart') {
        final start = src.indexOf('static Future<String> _getCoverPathByUrl');
        final section = src.substring(start);
        expect(section.contains('AppPaths.coversDir'), isTrue);
        expect(section.contains('getExternalStorageDirectory()'), isFalse);
      } else {
        expect(
          src.contains('getApplicationDocumentsDirectory()'),
          isFalse,
          reason: path,
        );
        expect(
          src.contains('getExternalStorageDirectory()'),
          isFalse,
          reason: path,
        );
      }
    }
  });
}
