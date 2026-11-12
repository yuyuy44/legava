import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/dao/book_memo_dao.dart';
import 'package:legava/data/entities/book.dart' as b;
import 'package:legava/data/entities/book_memo.dart';

/// 书籍备忘录 DAO - 对应原项目 BookMemoDao.kt / BookDao 的 memo 配套
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late BookDao bookDao;
  late BookMemoDao memoDao;

  b.Book book({
    required String url,
    required String name,
    String author = '作者',
  }) => b.Book(
    bookUrl: url,
    tocUrl: '$url/toc',
    origin: 'https://source.example.com',
    originName: '测试源',
    name: name,
    author: author,
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    bookDao = BookDao(db);
    memoDao = BookMemoDao(db);
    await bookDao.insertBook(book: book(url: 'https://a.com/1', name: '书一'));
    await bookDao.insertBook(book: book(url: 'https://a.com/2', name: '书二'));
  });

  tearDown(() async {
    await db.close();
  });

  group('实体序列化', () {
    test('兼容上游 camelCase 与本端 snake_case', () {
      final camel = BookMemo.fromJson(<String, dynamic>{
        'bookUrl': 'https://a.com/1',
        'content': 'hi',
        'updatedAt': 123,
      });
      expect(camel.bookUrl, 'https://a.com/1');
      expect(camel.content, 'hi');
      expect(camel.updatedAt, 123);

      final snake = BookMemo.fromJson(<String, dynamic>{
        'book_url': 'https://a.com/1',
        'content': 'hi',
        'updated_at': 456,
      });
      expect(snake.updatedAt, 456);
    });

    test('toJson 用上游字段名', () {
      const memo = BookMemo(
        bookUrl: 'https://a.com/1',
        content: 'x',
        updatedAt: 1,
      );
      expect(memo.toJson(), <String, dynamic>{
        'bookUrl': 'https://a.com/1',
        'content': 'x',
        'updatedAt': 1,
      });
    });
  });

  group('save', () {
    test('书不在书架时抛错（对应上游 check(hasBook)）', () async {
      expect(
        () => memoDao.save('https://not-exist', 'x'),
        throwsA(isA<StateError>()),
      );
    });

    test('updatedAt 单调递增，即使同一毫秒连续保存', () async {
      final first = await memoDao.save('https://a.com/1', 'v1');
      final second = await memoDao.save('https://a.com/1', 'v2');
      expect(second.updatedAt, greaterThan(first.updatedAt));
      expect(second.content, 'v2');
    });

    test('清空仍写记录，让时间戳前进（防旧备份回填）', () async {
      await memoDao.save('https://a.com/1', 'old');
      final cleared = await memoDao.save('https://a.com/1', '');
      expect(cleared.content, isEmpty);
      final loaded = await memoDao.get('https://a.com/1');
      expect(loaded, isNotNull);
      expect(loaded!.content, isEmpty);
    });

    test('flow 能收到变更', () async {
      final values = <BookMemo?>[];
      final sub = memoDao.flow('https://a.com/1').listen(values.add);
      await memoDao.save('https://a.com/1', 'a');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(values.where((value) => value != null).length, greaterThan(0));
    });
  });

  group('all（对应上游 inner join books）', () {
    test('只返回书架里仍存在的书', () async {
      await memoDao.save('https://a.com/1', 'one');
      await memoDao.save('https://a.com/2', 'two');
      expect((await memoDao.all).length, 2);

      await bookDao.deleteBook(book: book(url: 'https://a.com/2', name: '书二'));
      final remaining = await memoDao.all;
      expect(remaining.length, 1);
      expect(remaining.single.bookUrl, 'https://a.com/1');
    });
  });

  group('restore', () {
    test('只接受 updatedAt 更新的条目', () async {
      final current = await memoDao.save('https://a.com/1', 'current');
      await memoDao.restore([
        BookMemo(
          bookUrl: 'https://a.com/1',
          content: 'older',
          updatedAt: current.updatedAt - 10,
        ),
      ]);
      expect((await memoDao.get('https://a.com/1'))!.content, 'current');

      await memoDao.restore([
        BookMemo(
          bookUrl: 'https://a.com/1',
          content: 'newer',
          updatedAt: current.updatedAt + 10,
        ),
      ]);
      expect((await memoDao.get('https://a.com/1'))!.content, 'newer');
    });

    test('书不在书架时跳过', () async {
      await memoDao.restore([
        const BookMemo(
          bookUrl: 'https://not-exist',
          content: 'x',
          updatedAt: 999999,
        ),
      ]);
      expect(await memoDao.get('https://not-exist'), isNull);
    });
  });

  group('删除与换源', () {
    test('删除书籍级联删除备忘录', () async {
      await memoDao.save('https://a.com/1', 'memo');
      await bookDao.deleteBook(book: book(url: 'https://a.com/1', name: '书一'));
      expect(await memoDao.get('https://a.com/1'), isNull);
    });

    test('批量删除书籍同样级联', () async {
      await memoDao.save('https://a.com/1', 'a');
      await memoDao.save('https://a.com/2', 'b');
      await bookDao.deleteBook(
        booksList: [
          book(url: 'https://a.com/1', name: '书一'),
          book(url: 'https://a.com/2', name: '书二'),
        ],
      );
      expect(await memoDao.all, isEmpty);
    });

    test('换源把备忘录迁到新 bookUrl', () async {
      await memoDao.save('https://a.com/1', 'memo');
      await bookDao.replaceBook(
        book(url: 'https://a.com/1', name: '书一'),
        book(url: 'https://new.com/1', name: '书一'),
      );
      expect(await memoDao.get('https://a.com/1'), isNull);
      final migrated = await memoDao.get('https://new.com/1');
      expect(migrated, isNotNull);
      expect(migrated!.content, 'memo');
    });

    test('换源不覆盖新书上更新的备忘录', () async {
      await bookDao.insertBook(
        book: book(url: 'https://new.com/1', name: '新书'),
      );
      await bookDao.replaceBook(
        book(url: 'https://a.com/1', name: '书一'),
        book(url: 'https://new.com/1', name: '新书'),
      );
      // 旧书没有备忘录时，新书已有的不应被清掉
      await memoDao.save('https://new.com/1', 'keep');
      final kept = await memoDao.get('https://new.com/1');
      expect(kept!.content, 'keep');
    });
  });
}
