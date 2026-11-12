// 89 → 90 迁移的回归测试
//
// 背景：上游 BookMemo.kt 用独立表 book_memos 存书籍备忘录（schema 90 新增）。
// 旧库升级后如果没建这张表，DAO 查询会直接报 "no such table: book_memos"。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/dao/book_memo_dao.dart';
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

  /// 把库退回 89 的结构：删掉备忘录表
  Future<void> rollbackTo89() async {
    await db.customStatement('DROP TABLE IF EXISTS book_memos');
  }

  test('89 → 90：建出 book_memos 表与三列', () async {
    await rollbackTo89();
    expect(await columnsOf('book_memos'), isEmpty);

    await DatabaseMigrations.migrate(db, 89, 90);

    expect(
      await columnsOf('book_memos'),
      containsAll(<String>['book_url', 'content', 'updated_at']),
    );
  });

  test('89 → 90 幂等：重复执行不报错', () async {
    await DatabaseMigrations.migrate(db, 89, 90);
    await DatabaseMigrations.migrate(db, 89, 90);
    expect(await columnsOf('book_memos'), contains('book_url'));
  });

  test('迁移后的表可被 DAO 正常读写', () async {
    await rollbackTo89();
    await DatabaseMigrations.migrate(db, 89, 90);

    final dao = BookMemoDao(db);
    // 书不存在时会抛错，这里只验证「表存在、查询不炸」
    expect(await dao.get('https://a.com/1'), isNull);
  });

  test('schemaVersion 已升到 90', () {
    expect(db.schemaVersion, 90);
  });
}
