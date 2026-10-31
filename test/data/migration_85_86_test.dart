// 85 → 86 迁移的回归测试
//
// 背景：迁移里把表名写死成 `txtTocRules`（camelCase），而 drift 建库用的是
// snake_case 的 `txt_toc_rules`，升级时直接 `no such table` 让启动崩溃。
// 这里用「先建好新库 → 删掉新列 → 跑 85→86」的方式复现旧库结构，
// 同时覆盖 camelCase 老库（从 Android 导入的库）的情况。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/database_migrations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<Set<String>> columnsOf(String table) async {
    final rows = await db.customSelect('PRAGMA table_info($table)').get();
    return rows.map((row) => row.read<String>('name')).toSet();
  }

  /// 把库退回到 85 的结构：删掉本次新增的 4 列
  Future<void> rollbackTo85() async {
    await db.customStatement(
      'ALTER TABLE txt_toc_rules DROP COLUMN replacement',
    );
    await db.customStatement(
      'ALTER TABLE read_records DROP COLUMN display_book_name',
    );
    await db.customStatement(
      'ALTER TABLE read_records DROP COLUMN display_author',
    );
    await db.customStatement(
      'ALTER TABLE read_records DROP COLUMN metadata_edited_at',
    );
  }

  test('85 → 86：按真实表名补列，不再 no such table', () async {
    await rollbackTo85();
    expect(await columnsOf('txt_toc_rules'), isNot(contains('replacement')));

    await DatabaseMigrations.migrate(db, 85, 86);

    expect(await columnsOf('txt_toc_rules'), contains('replacement'));
    final readColumns = await columnsOf('read_records');
    expect(readColumns, containsAll(<String>['display_book_name',
        'display_author', 'metadata_edited_at']));
  });

  test('85 → 86：回填旧数据的展示名', () async {
    await rollbackTo85();
    // 直接写入旧结构（没有展示列）
    await db.customStatement(
      "INSERT INTO read_records (device_id, book_name, author, read_time, "
      "last_read, last_chapter_index, last_chapter_pos) "
      "VALUES ('dev', '旧书', '', 100, 1000, 0, 0)",
    );
    await db.customStatement(
      "UPDATE read_records SET resolved_author = '补全作者' "
      "WHERE book_name = '旧书'",
    );

    await DatabaseMigrations.migrate(db, 85, 86);

    final row = await db
        .customSelect(
          'SELECT display_book_name, display_author FROM read_records '
          "WHERE book_name = '旧书'",
        )
        .getSingle();
    expect(row.read<String>('display_book_name'), '旧书');
    // 作者为空 → 退回 resolved_author
    expect(row.read<String>('display_author'), '补全作者');
  });

  test('85 → 86：camelCase 老库也能补列', () async {
    // 从 Android 导入的库可能仍是 txtTocRules
    await db.customStatement('ALTER TABLE txt_toc_rules RENAME TO txtTocRules');
    await db.customStatement(
      'ALTER TABLE txtTocRules DROP COLUMN replacement',
    );

    await DatabaseMigrations.migrate(db, 85, 86);

    expect(await columnsOf('txtTocRules'), contains('replacement'));
  });

  test('85 → 86：表缺失时跳过而不是抛异常', () async {
    await db.customStatement('DROP TABLE txt_toc_rules');
    await db.customStatement('DROP TABLE read_records');

    // 不抛异常即为通过（升级不能因为缺表中断）
    await DatabaseMigrations.migrate(db, 85, 86);
  });
}
