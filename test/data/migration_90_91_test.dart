// 90 → 91 迁移的回归测试
//
// 背景：RSS 阅读记录/收藏/规则订阅三张表缺列，导致按源筛选失效、
// 记录项无法还原文章、订阅自动更新配置存不下（六维度审查报告维度4）。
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

  Future<void> dropNewColumns() async {
    for (final col in [
      'origin',
      'sort',
      'image',
      'type',
      'dur_pos',
      'pub_date',
    ]) {
      await db.customStatement('ALTER TABLE rssReadRecords DROP COLUMN $col');
    }
    for (final col in ['type', 'dur_pos']) {
      await db.customStatement('ALTER TABLE rssStars DROP COLUMN $col');
    }
    for (final col in [
      'update_interval',
      'silent_update',
      'js',
      'show_rule',
      'source_url',
    ]) {
      await db.customStatement('ALTER TABLE rule_subs DROP COLUMN $col');
    }
  }

  test('90 → 91：补齐三张表的新列且幂等', () async {
    // SQLite 3.35+ 支持 DROP COLUMN；本端 drift 使用的 sqlite3 版本满足。
    await dropNewColumns();

    await DatabaseMigrations.migrate(db, 90, 91);
    // 再跑一次不应报错（幂等）
    await DatabaseMigrations.migrate(db, 90, 91);

    final records = await columnsOf('rssReadRecords');
    for (final col in [
      'origin',
      'sort',
      'image',
      'type',
      'dur_pos',
      'pub_date',
    ]) {
      expect(records, contains(col), reason: 'rssReadRecords.$col');
    }

    final stars = await columnsOf('rssStars');
    expect(stars, contains('type'));
    expect(stars, contains('dur_pos'));

    final subs = await columnsOf('rule_subs');
    for (final col in [
      'update_interval',
      'silent_update',
      'js',
      'show_rule',
      'source_url',
    ]) {
      expect(subs, contains(col), reason: 'ruleSubs.$col');
    }
  });

  test('既有行的新列有默认值，不产生 NULL', () async {
    await db.customStatement(
      "INSERT INTO rssReadRecords (record, title, read_time, read) "
      "VALUES ('https://x', 't', 123, 1)",
    );
    await dropNewColumns();
    await DatabaseMigrations.migrate(db, 90, 91);

    final rows = await db
        .customSelect('SELECT origin, type, dur_pos FROM rssReadRecords')
        .get();
    expect(rows, hasLength(1));
    expect(rows.first.data['origin'], '');
    expect(rows.first.data['type'], 0);
    expect(rows.first.data['dur_pos'], 0);
  });
}
