// 87 → 88 迁移的回归测试
//
// 背景：本次补齐了上游实体里有、本端此前缺失的持久化字段。缺列会让导入
// 上游备份后「分卷位置 / 章节配图 / RSS 开关 / 文章播放进度 / 分组只更新已读」
// 无处可写，恢复即丢失。
//
// 覆盖两种库形态：
// - drift 新建库（snake_case 表名）
// - 从 Android 导入的老库（camelCase 表名，如 rssSources / rssArticles）
import 'package:drift/drift.dart' show Variable;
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

  /// 把库退回 87 的结构：删掉本次新增的 9 列
  Future<void> rollbackTo87() async {
    for (final entry in <String, List<String>>{
      'books': [
        'persisted_cover_url',
        'dur_volume_index',
        'chapter_in_volume_index',
      ],
      'chapters': ['img_url'],
      // RSS 表的真实名是 camelCase（schema 里显式 tableName）
      'rssSources': ['preload', 'enable_read_record', 'show_web_log'],
      'rssArticles': ['dur_pos'],
      'book_groups': ['only_update_read'],
    }.entries) {
      for (final column in entry.value) {
        await db.customStatement(
          'ALTER TABLE ${entry.key} DROP COLUMN $column',
        );
      }
    }
  }

  test('87 → 88：补齐 9 个字段', () async {
    await rollbackTo87();
    expect(await columnsOf('books'), isNot(contains('persisted_cover_url')));

    await DatabaseMigrations.migrate(db, 87, 88);

    expect(
      await columnsOf('books'),
      containsAll(<String>[
        'persisted_cover_url',
        'dur_volume_index',
        'chapter_in_volume_index',
      ]),
    );
    expect(await columnsOf('chapters'), contains('img_url'));
    expect(
      await columnsOf('rssSources'),
      containsAll(<String>['preload', 'enable_read_record', 'show_web_log']),
    );
    expect(await columnsOf('rssArticles'), contains('dur_pos'));
    expect(await columnsOf('book_groups'), contains('only_update_read'));
  });

  test('87 → 88：重复执行不报错（幂等）', () async {
    await rollbackTo87();
    await DatabaseMigrations.migrate(db, 87, 88);
    // 再跑一次：列已存在，应直接跳过
    await DatabaseMigrations.migrate(db, 87, 88);
    expect(await columnsOf('books'), contains('persisted_cover_url'));
  });

  test('87 → 88：表名是 snake_case 的老库同样能补列', () async {
    await rollbackTo87();
    // 迁移里用候选表名探测：把 RSS 表改成下划线形式，模拟另一种库形态
    await db.customStatement('ALTER TABLE rssSources RENAME TO rss_sources');
    await db.customStatement('ALTER TABLE rssArticles RENAME TO rss_articles');

    await DatabaseMigrations.migrate(db, 87, 88);

    expect(
      await columnsOf('rss_sources'),
      containsAll(<String>['preload', 'enable_read_record', 'show_web_log']),
    );
    expect(await columnsOf('rss_articles'), contains('dur_pos'));
  });

  test('新列默认值正确', () async {
    await db.customStatement(
      "INSERT INTO books (book_url, name, author, origin) "
      "VALUES ('u1', '书', '作者', 'o')",
    );
    final row = await db
        .customSelect(
          'SELECT dur_volume_index, chapter_in_volume_index, '
          'persisted_cover_url FROM books WHERE book_url = ?',
          variables: [Variable.withString('u1')],
        )
        .getSingle();
    expect(row.read<int>('dur_volume_index'), 0);
    expect(row.read<int>('chapter_in_volume_index'), 0);
    expect(row.read<String?>('persisted_cover_url'), isNull);
  });
}
