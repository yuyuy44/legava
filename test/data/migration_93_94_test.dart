// 93 → 94 迁移回归测试：上游历史数据回填与阅读记录索引。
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

  Future<void> insertBook(
    String url,
    String name,
    String author, {
    int type = 0,
    String? customCoverUrl,
  }) {
    return db.customStatement(
      'INSERT INTO books (book_url, name, author, type, custom_cover_url) '
      "VALUES ('$url', '$name', '$author', $type, "
      "${customCoverUrl == null ? 'NULL' : "'$customCoverUrl'"})",
    );
  }

  test('93 → 94：回填标注的 bookUrl/chapterUrl', () async {
    await insertBook('book-1', '书名', '作者');
    await db.customStatement(
      'INSERT INTO chapters (url, title, is_volume, base_url, book_url, '
      '"index", is_vip, is_pay) '
      "VALUES ('chapter-1', '第一章', 0, '', 'book-1', 1, 0, 0)",
    );
    await db.customStatement(
      'INSERT INTO highlights (time, book_url, chapter_url, book_name, '
      'book_author, chapter_index, chapter_name, book_text, style, note) '
      "VALUES (1, '', '', '书名', '作者', 1, '第一章', '文本', '', '')",
    );

    await DatabaseMigrations.migrate(db, 93, 94);

    final rows = await db
        .customSelect('SELECT book_url, chapter_url FROM highlights')
        .get();
    expect(rows.single.read<String>('book_url'), 'book-1');
    expect(rows.single.read<String>('chapter_url'), 'chapter-1');
  });

  test('93 → 94：唯一作者时回填阅读记录作者', () async {
    await insertBook('book-1', '书名', '作者');
    await db.customStatement(
      'INSERT INTO read_records (device_id, book_name, author, read_time, '
      'last_read, last_chapter_index, last_chapter_pos) '
      "VALUES ('device', '书名', '', 0, 0, -1, 0)",
    );

    await DatabaseMigrations.migrate(db, 93, 94);

    final rows = await db.customSelect('SELECT author FROM read_records').get();
    expect(rows.single.read<String>('author'), '作者');
  });

  test('93 → 94：旧持久化封面路径迁移并补索引', () async {
    const cover = 'C:/root/covers/0123456789abcdef0123456789abcdef.cover';
    await insertBook('book-1', '书名', '作者', customCoverUrl: cover);

    await DatabaseMigrations.migrate(db, 93, 94);

    final rows = await db
        .customSelect('SELECT custom_cover_url, persisted_cover_url FROM books')
        .get();
    expect(rows.single.read<String?>('custom_cover_url'), isNull);
    expect(rows.single.read<String?>('persisted_cover_url'), cover);

    final indexes = await db
        .customSelect("PRAGMA index_list('read_records')")
        .get();
    expect(
      indexes.map((row) => row.read<String>('name')),
      contains('index_read_records_snapshot_order'),
    );
  });
}
