import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/entities/book.dart' as b;

/// 「发现页阅读但未加入书架」的书籍类型落库/查询链路
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late BookDao dao;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dao = BookDao(db);
  });

  tearDown(() async => db.close());

  b.Book tempBook() => b.Book(
        bookUrl: 'https://x.com/book/1',
        tocUrl: 'https://x.com/book/1',
        origin: 'https://x.com',
        originName: '源',
        name: '书',
        author: '作者',
        type: BookType.text | BookType.notShelf,
      );

  test('insertBook 会写入 type（含 notShelf）', () async {
    await dao.insertBook(book: tempBook());

    final row = await dao.getBook('https://x.com/book/1');
    expect(row, isNotNull);
    expect(row!.isNotShelf, isTrue, reason: 'type 应保留 notShelf');

    final raw = await db
        .customSelect("SELECT type FROM books WHERE book_url = 'https://x.com/book/1'")
        .getSingle();
    expect(raw.data['type'], BookType.text | BookType.notShelf);
  });

  test('书架查询（flowByGroup / getByGroup）都不包含临时书籍', () async {
    await dao.insertBook(book: tempBook());
    await dao.insertBook(
      book: b.Book(
        bookUrl: 'https://x.com/book/2',
        tocUrl: 'https://x.com/book/2',
        origin: 'https://x.com',
        originName: '源',
        name: '书架书',
        author: '作者',
        type: BookType.text,
      ),
    );

    final streamList = await dao.flowByGroup(-1).first;
    expect(streamList.map((e) => e.bookUrl), ['https://x.com/book/2']);

    final oneShot = await dao.getByGroup(-1);
    expect(oneShot.map((e) => e.bookUrl), ['https://x.com/book/2']);
  });

  test('updateBook 保留 type（阅读中保存进度不会丢 notShelf）', () async {
    await dao.insertBook(book: tempBook());
    final book = await dao.getBook('https://x.com/book/1');
    book!.durChapterIndex = 3;
    book.durChapterTitle = '第3章';
    await dao.updateBook(book: book);

    final again = await dao.getBook('https://x.com/book/1');
    expect(again!.isNotShelf, isTrue);
    expect(again.durChapterIndex, 3);
  });
}
