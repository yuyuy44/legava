// 92 → 93 迁移回归测试：RSS 文章主键加入 sort。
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

  Future<void> insertLegacy(String sort, int order) {
    return db.customStatement(
      'INSERT INTO rssArticles '
      '(origin, sort, title, "order", link, type, "group", read, dur_pos) '
      "VALUES ('origin', '$sort', 'title-$sort', $order, 'same-link', 0, '默认分组', 0, 0)",
    );
  }

  test('92 → 93：同一链接可存在于不同分类', () async {
    await db.customStatement('DELETE FROM rssArticles');
    await insertLegacy('分类A', 1);

    await DatabaseMigrations.migrate(db, 92, 93);
    await insertLegacy('分类B', 2);

    final rows = await db
        .customSelect('SELECT sort FROM rssArticles ORDER BY sort')
        .get();
    expect(rows.map((row) => row.read<String>('sort')), ['分类A', '分类B']);
  });

  test('迁移保留 type 与 dur_pos 字段', () async {
    await db.customStatement('DELETE FROM rssArticles');
    await db.customStatement(
      'INSERT INTO rssArticles '
      '(origin, sort, title, "order", link, type, "group", read, dur_pos) '
      "VALUES ('origin', '分类A', 'title', 1, 'link', 2, '默认分组', 0, 123)",
    );

    await DatabaseMigrations.migrate(db, 92, 93);

    final rows = await db
        .customSelect('SELECT type, dur_pos FROM rssArticles')
        .get();
    expect(rows, hasLength(1));
    expect(rows.first.read<int>('type'), 2);
    expect(rows.first.read<int>('dur_pos'), 123);
  });
}
