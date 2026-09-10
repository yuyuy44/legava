import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide Book;
import 'package:legava_flutter/data/dao/book_chapter_dao.dart';
import 'package:legava_flutter/data/dao/book_dao.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_chapter.dart';
import 'package:legava_flutter/data/repository/book_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late BookRepository repo;

  setUp(() {
    db = createTestDb();
    // 注入测试库的 DAO：Repository 默认走全局 appDb，测试时无法使用
    repo = BookRepository(bookDao: BookDao(db), chapterDao: BookChapterDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  Book sampleBook(String url) => Book(
        bookUrl: url,
        name: 'Book $url',
        author: 'author',
        origin: 'origin',
      );

  /// 生成测试章节
  ///
  /// 注意：章节主键为 (bookUrl, index)，必须显式给出递增的 index。
  /// 若省略 index，所有章节主键相同，insertOrReplace 会互相覆盖，
  /// 最终只留下 1 条（这是测试数据的坑，不是 Repository 的问题）。
  List<BookChapter> sampleChapters(String bookUrl, int count) =>
      List.generate(
        count,
        (i) => BookChapter(
          bookUrl: bookUrl,
          url: '$bookUrl-ch$i',
          title: 'Chapter $i',
          index: i,
        ),
      );

  group('BookRepository 基础读写', () {
    test('addToShelf 同时写入书籍与章节', () async {
      await repo.addToShelf(
        sampleBook('url1'),
        chapters: sampleChapters('url1', 3),
      );

      expect(await repo.findByUrl('url1'), isNotNull);
      expect(await repo.chapterList('url1'), hasLength(3));
    });

    test('addToShelf 不传章节时只写书籍', () async {
      await repo.addToShelf(sampleBook('url2'));

      expect(await repo.findByUrl('url2'), isNotNull);
      expect(await repo.chapterList('url2'), isEmpty);
    });

    test('findByUrl / existsByUrl 行为一致', () async {
      await repo.addToShelf(sampleBook('url3'));

      expect(await repo.findByUrl('url3'), isNotNull);
      expect(await repo.existsByUrl('url3'), isTrue);
      expect(await repo.findByUrl('missing'), isNull);
      expect(await repo.existsByUrl('missing'), isFalse);
    });
  });

  group('BookRepository 级联删除', () {
    // 这几个用例是重构的核心风险点：drift 未定义外键约束，级联必须手动完成。
    // 若 Repository 漏掉删章节那一步，章节表会留下永远访问不到的孤儿数据。
    test('removeFromShelf 级联删除章节，不留孤儿', () async {
      final book = sampleBook('url10');
      await repo.addToShelf(book, chapters: sampleChapters('url10', 4));
      expect(await repo.chapterList('url10'), hasLength(4));

      await repo.removeFromShelf(book);

      expect(await repo.findByUrl('url10'), isNull);
      // 关键断言：章节必须一并删除
      expect(await repo.chapterList('url10'), isEmpty);
    });

    test('removeFromShelfBatch 批量级联删除', () async {
      final b1 = sampleBook('url20');
      final b2 = sampleBook('url21');
      await repo.addToShelf(b1, chapters: sampleChapters('url20', 2));
      await repo.addToShelf(b2, chapters: sampleChapters('url21', 2));

      await repo.removeFromShelfBatch([b1, b2]);

      expect(await repo.findByUrl('url20'), isNull);
      expect(await repo.findByUrl('url21'), isNull);
      expect(await repo.chapterList('url20'), isEmpty);
      expect(await repo.chapterList('url21'), isEmpty);
    });

    test('removeFromShelfBatch 传入空列表不报错', () async {
      await repo.removeFromShelfBatch([]);
      expect(await repo.count(), 0);
    });
  });

  group('BookRepository 章节替换', () {
    test('replaceChapters 清旧插新', () async {
      await repo.addToShelf(
        sampleBook('url30'),
        chapters: sampleChapters('url30', 3),
      );

      await repo.replaceChapters(
        bookUrl: 'url30',
        chapters: sampleChapters('url30', 5),
      );

      // 旧章节被清空，替换为新的一批
      expect(await repo.chapterList('url30'), hasLength(5));
    });

    test('replaceChapters 传入空列表时清空章节但保留书籍', () async {
      await repo.addToShelf(
        sampleBook('url31'),
        chapters: sampleChapters('url31', 2),
      );

      await repo.replaceChapters(bookUrl: 'url31', chapters: []);

      expect(await repo.findByUrl('url31'), isNotNull);
      expect(await repo.chapterList('url31'), isEmpty);
    });
  });
}
