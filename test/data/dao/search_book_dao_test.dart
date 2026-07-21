import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart';
import 'package:legava_flutter/data/dao/book_source_dao.dart';
import 'package:legava_flutter/data/dao/search_book_dao.dart';
import 'package:legava_flutter/data/entities/book_source.dart' as bs;
import 'package:legava_flutter/data/entities/search_book.dart' as sb;

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

/// Helper to create a [sb.SearchBook] with sensible defaults.
sb.SearchBook createTestSearchBook({
  String bookUrl = 'https://example.com/book1',
  String origin = 'https://source1.com',
  String originName = 'TestSource',
  int type = 0,
  String name = 'TestBook',
  String author = 'TestAuthor',
  String? kind,
  String? coverUrl,
  String? intro,
  String? wordCount,
  String? latestChapterTitle,
  String tocUrl = 'https://example.com/toc1',
  int time = 1000,
  String? variable,
  int originOrder = 0,
  String? chapterWordCountText,
  int chapterWordCount = -1,
  int respondTime = -1,
}) {
  return sb.SearchBook(
    bookUrl: bookUrl,
    origin: origin,
    originName: originName,
    type: type,
    name: name,
    author: author,
    kind: kind,
    coverUrl: coverUrl,
    intro: intro,
    wordCount: wordCount,
    latestChapterTitle: latestChapterTitle,
    tocUrl: tocUrl,
    time: time,
    variable: variable,
    originOrder: originOrder,
    chapterWordCountText: chapterWordCountText,
    chapterWordCount: chapterWordCount,
    respondTime: respondTime,
  );
}

/// Helper to create a [bs.BookSource] with sensible defaults.
bs.BookSource createTestBookSource({
  String url = 'https://source1.com',
  String name = 'TestSource',
  String? group,
  int type = 0,
  int customOrder = 0,
  bool enabled = true,
  bool enabledExplore = true,
  int lastUpdateTime = 0,
  int respondTime = 180000,
  int weight = 0,
}) {
  return bs.BookSource(
    bookSourceUrl: url,
    bookSourceName: name,
    bookSourceGroup: group,
    bookSourceType: type,
    customOrder: customOrder,
    enabled: enabled,
    enabledExplore: enabledExplore,
    lastUpdateTime: lastUpdateTime,
    respondTime: respondTime,
    weight: weight,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late SearchBookDao dao;
  late BookSourceDao sourceDao;

  setUp(() {
    db = createTestDb();
    dao = SearchBookDao(db);
    sourceDao = BookSourceDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // ==================== getSearchBook ====================

  group('getSearchBook', () {
    test('returns null when no search book exists', () async {
      final result = await dao.getSearchBook('https://nonexistent.com');
      expect(result, isNull);
    });

    test('returns search book by bookUrl', () async {
      final book = createTestSearchBook(
        bookUrl: 'https://example.com/book1',
        name: 'MyBook',
      );
      await dao.insertSearchBook(searchBook: book);
      final result = await dao.getSearchBook('https://example.com/book1');
      expect(result, isNotNull);
      expect(result!.name, 'MyBook');
      expect(result.bookUrl, 'https://example.com/book1');
    });

    test('returns null for non-matching bookUrl', () async {
      final book = createTestSearchBook(bookUrl: 'https://example.com/book1');
      await dao.insertSearchBook(searchBook: book);
      final result = await dao.getSearchBook('https://example.com/other');
      expect(result, isNull);
    });
  });

  // ==================== getFirstByNameAuthor ====================

  group('getFirstByNameAuthor', () {
    test('returns null when no matching search book exists', () async {
      final result = await dao.getFirstByNameAuthor('NoBook', 'NoAuthor');
      expect(result, isNull);
    });

    test(
      'returns null when search book exists but no matching book source',
      () async {
        final book = createTestSearchBook(
          name: 'Book1',
          author: 'Author1',
          origin: 'https://source1.com',
        );
        await dao.insertSearchBook(searchBook: book);
        // No book source inserted, so origin is not in book_sources table
        final result = await dao.getFirstByNameAuthor('Book1', 'Author1');
        expect(result, isNull);
      },
    );

    test(
      'returns first result matching name and author with enabled source',
      () async {
        await sourceDao.insertBookSource(
          bookSource: createTestBookSource(
            url: 'https://source1.com',
            customOrder: 10,
          ),
        );
        await sourceDao.insertBookSource(
          bookSource: createTestBookSource(
            url: 'https://source2.com',
            customOrder: 5,
          ),
        );
        await dao.insertSearchBook(
          searchBookList: [
            createTestSearchBook(
              bookUrl: 'https://example.com/book1',
              name: 'Book1',
              author: 'Author1',
              origin: 'https://source1.com',
              originOrder: 10,
            ),
            createTestSearchBook(
              bookUrl: 'https://example.com/book2',
              name: 'Book1',
              author: 'Author1',
              origin: 'https://source2.com',
              originOrder: 5,
            ),
          ],
        );
        final result = await dao.getFirstByNameAuthor('Book1', 'Author1');
        expect(result, isNotNull);
        // Ordered by originOrder, so source2 (originOrder=5) comes first
        expect(result!.origin, 'https://source2.com');
      },
    );
  });

  // ==================== changeSourceByGroup ====================

  group('changeSourceByGroup', () {
    test('returns empty list when no matching data exists', () async {
      final results = await dao.changeSourceByGroup(
        'NoBook',
        'NoAuthor',
        'Fantasy',
      );
      expect(results, isEmpty);
    });

    test('returns results matching name, author, and source group', () async {
      await sourceDao.insertBookSource(
        bookSourcesList: [
          createTestBookSource(
            url: 'https://source1.com',
            group: 'Fantasy,SciFi',
            customOrder: 2,
            enabled: true,
          ),
          createTestBookSource(
            url: 'https://source2.com',
            group: 'SciFi',
            customOrder: 1,
            enabled: true,
          ),
          createTestBookSource(
            url: 'https://source3.com',
            group: 'Horror',
            customOrder: 0,
            enabled: true,
          ),
        ],
      );
      await dao.insertSearchBook(
        searchBookList: [
          createTestSearchBook(
            bookUrl: 'https://example.com/book1',
            name: 'Book1',
            author: 'Author1',
            origin: 'https://source1.com',
          ),
          createTestSearchBook(
            bookUrl: 'https://example.com/book2',
            name: 'Book1',
            author: 'Author1',
            origin: 'https://source2.com',
          ),
          createTestSearchBook(
            bookUrl: 'https://example.com/book3',
            name: 'Book1',
            author: 'Author1',
            origin: 'https://source3.com',
          ),
        ],
      );
      // Only sources in 'SciFi' group should match
      final results = await dao.changeSourceByGroup(
        'Book1',
        'Author1',
        'SciFi',
      );
      expect(results.length, 2);
      // Ordered by customOrder: source2 (1) then source1 (2)
      expect(results[0].origin, 'https://source2.com');
      expect(results[1].origin, 'https://source1.com');
    });

    test('excludes disabled sources', () async {
      await sourceDao.insertBookSource(
        bookSourcesList: [
          createTestBookSource(
            url: 'https://source1.com',
            group: 'Fantasy',
            enabled: true,
          ),
          createTestBookSource(
            url: 'https://source2.com',
            group: 'Fantasy',
            enabled: false,
          ),
        ],
      );
      await dao.insertSearchBook(
        searchBookList: [
          createTestSearchBook(
            bookUrl: 'https://example.com/book1',
            name: 'Book1',
            author: 'Author1',
            origin: 'https://source1.com',
          ),
          createTestSearchBook(
            bookUrl: 'https://example.com/book2',
            name: 'Book1',
            author: 'Author1',
            origin: 'https://source2.com',
          ),
        ],
      );
      final results = await dao.changeSourceByGroup(
        'Book1',
        'Author1',
        'Fantasy',
      );
      expect(results.length, 1);
      expect(results[0].origin, 'https://source1.com');
    });
  });

  // ==================== changeSourceSearch ====================

  group('changeSourceSearch', () {
    test('returns empty list when no matching data exists', () async {
      final results = await dao.changeSourceSearch(
        'NoBook',
        'NoAuthor',
        'key',
        'Fantasy',
      );
      expect(results, isEmpty);
    });

    test(
      'returns results matching key in originName or latestChapterTitle',
      () async {
        await sourceDao.insertBookSource(
          bookSourcesList: [
            createTestBookSource(
              url: 'https://source1.com',
              name: 'SourceA',
              group: 'Fantasy',
              customOrder: 2,
              enabled: true,
            ),
            createTestBookSource(
              url: 'https://source2.com',
              name: 'SourceB',
              group: 'Fantasy',
              customOrder: 1,
              enabled: true,
            ),
          ],
        );
        await dao.insertSearchBook(
          searchBookList: [
            createTestSearchBook(
              bookUrl: 'https://example.com/book1',
              name: 'Book1',
              author: 'Author1',
              origin: 'https://source1.com',
              originName: 'SourceA',
              latestChapterTitle: 'Chapter 100',
            ),
            createTestSearchBook(
              bookUrl: 'https://example.com/book2',
              name: 'Book1',
              author: 'Author1',
              origin: 'https://source2.com',
              originName: 'SourceB',
              latestChapterTitle: 'Chapter 200',
            ),
          ],
        );
        // Key '100' matches latestChapterTitle of book1
        final results = await dao.changeSourceSearch(
          'Book1',
          'Author1',
          '100',
          'Fantasy',
        );
        expect(results.length, 1);
        expect(results[0].origin, 'https://source1.com');
      },
    );

    test('returns results matching key in originName', () async {
      await sourceDao.insertBookSource(
        bookSource: createTestBookSource(
          url: 'https://source1.com',
          name: 'AlphaSource',
          group: 'Fantasy',
          enabled: true,
        ),
      );
      await dao.insertSearchBook(
        searchBook: createTestSearchBook(
          bookUrl: 'https://example.com/book1',
          name: 'Book1',
          author: 'Author1',
          origin: 'https://source1.com',
          originName: 'AlphaSource',
        ),
      );
      final results = await dao.changeSourceSearch(
        'Book1',
        'Author1',
        'Alpha',
        'Fantasy',
      );
      expect(results.length, 1);
      expect(results[0].originName, 'AlphaSource');
    });
  });

  // ==================== getEnableHasCover ====================

  group('getEnableHasCover', () {
    test('returns empty list when no matching data exists', () async {
      final results = await dao.getEnableHasCover('NoBook', 'NoAuthor');
      expect(results, isEmpty);
    });

    test(
      'returns only results with non-empty coverUrl and enabled source',
      () async {
        await sourceDao.insertBookSource(
          bookSourcesList: [
            createTestBookSource(
              url: 'https://source1.com',
              customOrder: 1,
              enabled: true,
            ),
            createTestBookSource(
              url: 'https://source2.com',
              customOrder: 2,
              enabled: true,
            ),
            createTestBookSource(
              url: 'https://source3.com',
              customOrder: 3,
              enabled: true,
            ),
          ],
        );
        await dao.insertSearchBook(
          searchBookList: [
            createTestSearchBook(
              bookUrl: 'https://example.com/book1',
              name: 'Book1',
              author: 'Author1',
              origin: 'https://source1.com',
              coverUrl: 'https://cover1.com/img.jpg',
            ),
            createTestSearchBook(
              bookUrl: 'https://example.com/book2',
              name: 'Book1',
              author: 'Author1',
              origin: 'https://source2.com',
              coverUrl: '',
            ),
            createTestSearchBook(
              bookUrl: 'https://example.com/book3',
              name: 'Book1',
              author: 'Author1',
              origin: 'https://source3.com',
              coverUrl: null,
            ),
          ],
        );
        final results = await dao.getEnableHasCover('Book1', 'Author1');
        expect(results.length, 1);
        expect(results[0].coverUrl, 'https://cover1.com/img.jpg');
      },
    );

    test('excludes results from disabled sources', () async {
      await sourceDao.insertBookSource(
        bookSourcesList: [
          createTestBookSource(url: 'https://source1.com', enabled: false),
        ],
      );
      await dao.insertSearchBook(
        searchBook: createTestSearchBook(
          bookUrl: 'https://example.com/book1',
          name: 'Book1',
          author: 'Author1',
          origin: 'https://source1.com',
          coverUrl: 'https://cover1.com/img.jpg',
        ),
      );
      final results = await dao.getEnableHasCover('Book1', 'Author1');
      expect(results, isEmpty);
    });
  });

  // ==================== insertSearchBook ====================

  group('insertSearchBook', () {
    test('insert single search book', () async {
      final book = createTestSearchBook(
        bookUrl: 'https://example.com/book1',
        name: 'SingleBook',
      );
      await dao.insertSearchBook(searchBook: book);
      final result = await dao.getSearchBook('https://example.com/book1');
      expect(result, isNotNull);
      expect(result!.name, 'SingleBook');
    });

    test('insert multiple search books', () async {
      await dao.insertSearchBook(
        searchBookList: [
          createTestSearchBook(
            bookUrl: 'https://example.com/book1',
            name: 'Book1',
          ),
          createTestSearchBook(
            bookUrl: 'https://example.com/book2',
            name: 'Book2',
          ),
        ],
      );
      final result1 = await dao.getSearchBook('https://example.com/book1');
      final result2 = await dao.getSearchBook('https://example.com/book2');
      expect(result1, isNotNull);
      expect(result2, isNotNull);
      expect(result1!.name, 'Book1');
      expect(result2!.name, 'Book2');
    });

    test('insert both single and list at the same time', () async {
      await dao.insertSearchBook(
        searchBook: createTestSearchBook(
          bookUrl: 'https://example.com/book0',
          name: 'Book0',
        ),
        searchBookList: [
          createTestSearchBook(
            bookUrl: 'https://example.com/book1',
            name: 'Book1',
          ),
        ],
      );
      final result0 = await dao.getSearchBook('https://example.com/book0');
      final result1 = await dao.getSearchBook('https://example.com/book1');
      expect(result0, isNotNull);
      expect(result1, isNotNull);
    });

    test('insert replaces existing book with same bookUrl', () async {
      await dao.insertSearchBook(
        searchBook: createTestSearchBook(
          bookUrl: 'https://example.com/book1',
          name: 'Original',
        ),
      );
      await dao.insertSearchBook(
        searchBook: createTestSearchBook(
          bookUrl: 'https://example.com/book1',
          name: 'Replaced',
        ),
      );
      final result = await dao.getSearchBook('https://example.com/book1');
      expect(result!.name, 'Replaced');
    });
  });

  // ==================== clear ====================

  group('clear', () {
    test('deletes search books by name and author', () async {
      await dao.insertSearchBook(
        searchBookList: [
          createTestSearchBook(
            bookUrl: 'https://example.com/book1',
            name: 'Book1',
            author: 'Author1',
          ),
          createTestSearchBook(
            bookUrl: 'https://example.com/book2',
            name: 'Book1',
            author: 'Author2',
          ),
          createTestSearchBook(
            bookUrl: 'https://example.com/book3',
            name: 'Book2',
            author: 'Author1',
          ),
        ],
      );
      await dao.clear('Book1', 'Author1');
      final deleted = await dao.getSearchBook('https://example.com/book1');
      final kept1 = await dao.getSearchBook('https://example.com/book2');
      final kept2 = await dao.getSearchBook('https://example.com/book3');
      expect(deleted, isNull);
      expect(kept1, isNotNull);
      expect(kept2, isNotNull);
    });
  });

  // ==================== clearExpired ====================

  group('clearExpired', () {
    test('deletes search books with time less than threshold', () async {
      await dao.insertSearchBook(
        searchBookList: [
          createTestSearchBook(bookUrl: 'https://example.com/book1', time: 500),
          createTestSearchBook(
            bookUrl: 'https://example.com/book2',
            time: 1000,
          ),
          createTestSearchBook(
            bookUrl: 'https://example.com/book3',
            time: 1500,
          ),
        ],
      );
      await dao.clearExpired(1000);
      final result1 = await dao.getSearchBook('https://example.com/book1');
      final result2 = await dao.getSearchBook('https://example.com/book2');
      final result3 = await dao.getSearchBook('https://example.com/book3');
      expect(result1, isNull); // time 500 < 1000
      expect(result2, isNotNull); // time 1000 not < 1000
      expect(result3, isNotNull); // time 1500 not < 1000
    });
  });

  // ==================== updateSearchBook ====================

  group('updateSearchBook', () {
    test('updates a single search book', () async {
      await dao.insertSearchBook(
        searchBook: createTestSearchBook(
          bookUrl: 'https://example.com/book1',
          name: 'OldName',
          author: 'OldAuthor',
        ),
      );
      await dao.updateSearchBook(
        searchBook: createTestSearchBook(
          bookUrl: 'https://example.com/book1',
          name: 'NewName',
          author: 'NewAuthor',
        ),
      );
      final result = await dao.getSearchBook('https://example.com/book1');
      expect(result, isNotNull);
      expect(result!.name, 'NewName');
      expect(result.author, 'NewAuthor');
    });

    test('updates multiple search books', () async {
      await dao.insertSearchBook(
        searchBookList: [
          createTestSearchBook(
            bookUrl: 'https://example.com/book1',
            name: 'Old1',
          ),
          createTestSearchBook(
            bookUrl: 'https://example.com/book2',
            name: 'Old2',
          ),
        ],
      );
      await dao.updateSearchBook(
        searchBookList: [
          createTestSearchBook(
            bookUrl: 'https://example.com/book1',
            name: 'New1',
          ),
          createTestSearchBook(
            bookUrl: 'https://example.com/book2',
            name: 'New2',
          ),
        ],
      );
      final result1 = await dao.getSearchBook('https://example.com/book1');
      final result2 = await dao.getSearchBook('https://example.com/book2');
      expect(result1!.name, 'New1');
      expect(result2!.name, 'New2');
    });
  });

  // ==================== deleteSearchBook ====================

  group('deleteSearchBook', () {
    test('deletes a single search book', () async {
      final book = createTestSearchBook(bookUrl: 'https://example.com/book1');
      await dao.insertSearchBook(searchBook: book);
      await dao.deleteSearchBook(searchBook: book);
      final result = await dao.getSearchBook('https://example.com/book1');
      expect(result, isNull);
    });

    test('deletes multiple search books', () async {
      final book1 = createTestSearchBook(bookUrl: 'https://example.com/book1');
      final book2 = createTestSearchBook(bookUrl: 'https://example.com/book2');
      final book3 = createTestSearchBook(bookUrl: 'https://example.com/book3');
      await dao.insertSearchBook(searchBookList: [book1, book2, book3]);
      await dao.deleteSearchBook(searchBookList: [book1, book2]);
      final result1 = await dao.getSearchBook('https://example.com/book1');
      final result2 = await dao.getSearchBook('https://example.com/book2');
      final result3 = await dao.getSearchBook('https://example.com/book3');
      expect(result1, isNull);
      expect(result2, isNull);
      expect(result3, isNotNull);
    });

    test('does nothing when both parameters are null', () async {
      final book = createTestSearchBook(bookUrl: 'https://example.com/book1');
      await dao.insertSearchBook(searchBook: book);
      await dao.deleteSearchBook();
      final result = await dao.getSearchBook('https://example.com/book1');
      expect(result, isNotNull);
    });
  });
}
