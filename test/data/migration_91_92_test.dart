// 91 → 92 迁移的回归测试
//
// 背景：上游用 book_source_check_states 表存校验状态（含 revision 乐观锁），
// 本端此前只用 cache 模拟，DAO 视图 JOIN 不到校验详情。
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

  test('91 → 92：建出 book_source_check_states 表且幂等', () async {
    await db.customStatement('DROP TABLE IF EXISTS book_source_check_states');

    await DatabaseMigrations.migrate(db, 91, 92);
    // 幂等
    await DatabaseMigrations.migrate(db, 91, 92);

    final rows = await db.customSelect('PRAGMA table_info(book_source_check_states)').get();
    final columns = rows.map((r) => r.read<String>('name')).toSet();
    for (final col in [
      'book_source_url',
      'revision',
      'source_revision',
      'status',
      'checked_at',
      'detail',
    ]) {
      expect(columns, contains(col), reason: col);
    }
  });

  test('新表默认值与主键约束', () async {
    await db.customStatement(
      "INSERT INTO book_source_check_states (book_source_url) VALUES ('https://x')",
    );
    final rows = await db
        .customSelect('SELECT * FROM book_source_check_states')
        .get();
    expect(rows, hasLength(1));
    expect(rows.first.data['status'], 'NEEDS_CHECK');
    expect(rows.first.data['revision'], '');
    expect(rows.first.data['checked_at'], 0);
  });
}
