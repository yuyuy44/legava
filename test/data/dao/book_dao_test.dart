import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/entities/book.dart' as b;

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

/// Counter to generate unique name+author pairs, avoiding the unique index
/// on (name, author) in the Books table.
int _bookCounter = 0;

/// Helper to create a test Book entity with sensible defaults.
/// Every book gets a unique name and author by default to avoid
/// the unique index constraint on (name, author).
b.Book _createBook({
  String? bookUrl,
  String? name,
  String? author,
  String origin = 'https://source.example.com',
  String originName = 'Test Source',
  String tocUrl = '',
  int type = 0,
  int group = 0,
  int durChapterTime = 0,
  int durChapterPos = 0,
  int durChapterIndex = 0,
  int totalChapterNum = 0,
  bool canUpdate = true,
  int order = 0,
  int originOrder = 0,
  int syncTime = 0,
  int latestChapterTime = 0,
  int lastCheckTime = 0,
  int lastCheckCount = 0,
  String? kind,
  String? coverUrl,
  String? intro,
  String? variable,
  String? wordCount,
  String? latestChapterTitle,
  String? durChapterTitle,
  String? charset,
  String? customTag,
  String? customCoverUrl,
  String? customIntro,
}) {
  _bookCounter++;
  final effectiveName = name ?? 'Book_$_bookCounter';
  final effectiveAuthor = author ?? 'Author_$_bookCounter';
  final effectiveBookUrl = bookUrl ?? 'https://example.com/book_$_bookCounter';
  return b.Book(
    bookUrl: effectiveBookUrl,
    name: effectiveName,
    author: effectiveAuthor,
    origin: origin,
    originName: originName,
    tocUrl: tocUrl,
    type: type,
    group: group,
    durChapterTime: durChapterTime,
    durChapterPos: durChapterPos,
    durChapterIndex: durChapterIndex,
    totalChapterNum: totalChapterNum,
    canUpdate: canUpdate,
    order: order,
    originOrder: originOrder,
    syncTime: syncTime,
    latestChapterTime: latestChapterTime,
    lastCheckTime: lastCheckTime,
    lastCheckCount: lastCheckCount,
    kind: kind,
    coverUrl: coverUrl,
    intro: intro,
    variable: variable,
    wordCount: wordCount,
    latestChapterTitle: latestChapterTitle,
    durChapterTitle: durChapterTitle,
    charset: charset,
    customTag: customTag,
    customCoverUrl: customCoverUrl,
    customIntro: customIntro,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late BookDao bookDao;

  setUp(() {
    _bookCounter = 0;
    db = createTestDb();
    bookDao = BookDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // ==================== Insert Tests ====================

  test('insertBook inserts a single book', () async {
    final book = _createBook();
    await bookDao.insertBook(book: book);

    final result = await bookDao.getBook(book.bookUrl);
    expect(result, isNotNull);
    expect(result!.bookUrl, equals(book.bookUrl));
    expect(result.name, equals(book.name));
    expect(result.author, equals(book.author));
  });

  test('getBookshelfBooks returns fields required by shelf UI', () async {
    final book = _createBook(
      name: '精简书架',
      author: '作者',
      type: BookType.local,
      group: 1,
      durChapterIndex: 3,
      durChapterPos: 12,
      totalChapterNum: 100,
      lastCheckCount: 4,
      durChapterTitle: '当前章',
      latestChapterTitle: '最新章',
    );
    book.persistedCoverUrl = '/tmp/persisted.jpg';
    await bookDao.insertBook(book: book);

    final rows = await bookDao.getBookshelfBooks();
    final row = rows.singleWhere((item) => item.bookUrl == book.bookUrl);
    expect(row.name, '精简书架');
    expect(row.durChapterIndex, 3);
    expect(row.durChapterPos, 12);
    expect(row.totalChapterNum, 100);
    expect(row.lastCheckCount, 4);
    expect(row.durChapterTitle, '当前章');
    expect(row.latestChapterTitle, '最新章');
    expect(row.getDisplayCover(), '/tmp/persisted.jpg');
    expect(row.isLocal, isTrue);
  });

  test('insertBook inserts a list of books', () async {
    final books = [
      _createBook(name: 'Book A'),
      _createBook(name: 'Book B'),
      _createBook(name: 'Book C'),
    ];
    await bookDao.insertBook(booksList: books);

    final allBooks = await bookDao.all;
    expect(allBooks.length, equals(3));
  });

  test('insertBook with both single and list inserts all', () async {
    final single = _createBook(name: 'Single');
    final list = [_createBook(name: 'List 1'), _createBook(name: 'List 2')];
    await bookDao.insertBook(book: single, booksList: list);

    final allBooks = await bookDao.all;
    expect(allBooks.length, equals(3));
  });

  test('insertBook replaces existing book with same bookUrl', () async {
    final book = _createBook(name: 'Original');
    await bookDao.insertBook(book: book);

    final updated = _createBook(
      bookUrl: book.bookUrl,
      name: 'Updated',
      author: book.author,
    );
    await bookDao.insertBook(book: updated);

    final result = await bookDao.getBook(book.bookUrl);
    expect(result!.name, equals('Updated'));
  });

  // ==================== Update Tests ====================

  test('updateBook updates a single book', () async {
    final book = _createBook(name: 'Original');
    await bookDao.insertBook(book: book);

    final updated = book.copyWith(name: 'Updated Name');
    await bookDao.updateBook(book: updated);

    final result = await bookDao.getBook(book.bookUrl);
    expect(result!.name, equals('Updated Name'));
  });

  test('updateBook updates a list of books', () async {
    final b1 = _createBook(name: 'Alpha');
    final b2 = _createBook(name: 'Beta');
    await bookDao.insertBook(booksList: [b1, b2]);

    await bookDao.updateBook(
      booksList: [
        b1.copyWith(name: 'AlphaUpdated'),
        b2.copyWith(name: 'BetaUpdated'),
      ],
    );

    final r1 = await bookDao.getBook(b1.bookUrl);
    final r2 = await bookDao.getBook(b2.bookUrl);
    expect(r1!.name, equals('AlphaUpdated'));
    expect(r2!.name, equals('BetaUpdated'));
  });

  // ==================== Delete Tests ====================

  test('deleteBook deletes a single book', () async {
    final book = _createBook();
    await bookDao.insertBook(book: book);
    expect(await bookDao.getBook(book.bookUrl), isNotNull);

    await bookDao.deleteBook(book: book);
    expect(await bookDao.getBook(book.bookUrl), isNull);
  });

  test('deleteBook deletes a list of books', () async {
    final b1 = _createBook(name: 'Del1');
    final b2 = _createBook(name: 'Del2');
    await bookDao.insertBook(booksList: [b1, b2]);

    await bookDao.deleteBook(booksList: [b1, b2]);

    final allBooks = await bookDao.all;
    expect(allBooks, isEmpty);
  });

  // ==================== Replace Tests ====================

  test('replaceBook replaces old book with new book', () async {
    final oldBook = _createBook(name: 'Old');
    await bookDao.insertBook(book: oldBook);

    final newBook = _createBook(
      bookUrl: oldBook.bookUrl,
      name: 'New',
      author: 'NewAuthor',
    );
    await bookDao.replaceBook(oldBook, newBook);

    final result = await bookDao.getBook(oldBook.bookUrl);
    expect(result, isNotNull);
    expect(result!.name, equals('New'));
    expect(result.author, equals('NewAuthor'));
  });

  // ==================== Query Tests ====================

  test('getBook returns null for non-existent book', () async {
    final result = await bookDao.getBook('nonexistent');
    expect(result, isNull);
  });

  test('getBookByNameAuthor finds book by name and author', () async {
    final book = _createBook(name: 'FindMe', author: 'AuthorX');
    await bookDao.insertBook(book: book);

    final result = await bookDao.getBookByNameAuthor('FindMe', 'AuthorX');
    expect(result, isNotNull);
    expect(result!.name, equals('FindMe'));
  });

  test('getBookByNameAuthor returns null when no match', () async {
    final result = await bookDao.getBookByNameAuthor('NoBook', 'NoAuthor');
    expect(result, isNull);
  });

  test('getBookByFileName finds book by originName', () async {
    final book = _createBook(originName: 'mybook.epub');
    await bookDao.insertBook(book: book);

    final result = await bookDao.getBookByFileName('mybook.epub');
    expect(result, isNotNull);
    expect(result!.originName, equals('mybook.epub'));
  });

  test('getBookByOrigin finds book by name and origin', () async {
    final book = _createBook(name: 'OriginBook', origin: 'https://src.com');
    await bookDao.insertBook(book: book);

    final result = await bookDao.getBookByOrigin(
      'OriginBook',
      'https://src.com',
    );
    expect(result, isNotNull);
    expect(result!.origin, equals('https://src.com'));
  });

  // ==================== Count / URL / Existence Tests ====================

  test('allBookCount returns correct count', () async {
    expect(await bookDao.allBookCount, equals(0));

    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'CountA'),
        _createBook(name: 'CountB'),
      ],
    );
    expect(await bookDao.allBookCount, equals(2));
  });

  test('allBookUrls returns all book URLs', () async {
    final b1 = _createBook(name: 'UrlA');
    final b2 = _createBook(name: 'UrlB');
    await bookDao.insertBook(booksList: [b1, b2]);
    final urls = await bookDao.allBookUrls;
    expect(urls, containsAll([b1.bookUrl, b2.bookUrl]));
  });

  test('has returns true for existing book, false otherwise', () async {
    final book = _createBook();
    await bookDao.insertBook(book: book);

    expect(await bookDao.has(book.bookUrl), isTrue);
    expect(await bookDao.has('missing_url'), isFalse);
  });

  // ==================== Type-based Query Tests ====================

  test(
    'getLastReadBook returns the text book with highest durChapterTime',
    () async {
      await bookDao.insertBook(
        booksList: [
          _createBook(
            name: 'OldRead',
            type: BookType.text,
            durChapterTime: 100,
          ),
          _createBook(
            name: 'RecentRead',
            type: BookType.text,
            durChapterTime: 500,
          ),
        ],
      );

      final result = await bookDao.getLastReadBook();
      expect(result, isNotNull);
      expect(result!.name, equals('RecentRead'));
    },
  );

  test('getLastReadBook returns null when no text books exist', () async {
    await bookDao.insertBook(book: _createBook(type: BookType.audio));

    final result = await bookDao.getLastReadBook();
    expect(result, isNull);
  });

  test('webBooks returns only non-local books', () async {
    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'WebBook', type: BookType.text),
        _createBook(name: 'LocalBook', type: BookType.text | BookType.local),
      ],
    );

    final result = await bookDao.webBooks;
    expect(result.length, equals(1));
    expect(result.first.name, equals('WebBook'));
  });

  test('hasUpdateBooks returns non-local books with canUpdate true', () async {
    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'Updatable', type: BookType.text),
        _createBook(
          name: 'NotUpdatable',
          type: BookType.text,
          canUpdate: false,
        ),
        _createBook(
          name: 'LocalUpdatable',
          type: BookType.text | BookType.local,
        ),
      ],
    );

    final result = await bookDao.hasUpdateBooks;
    expect(result.length, equals(1));
    expect(result.first.name, equals('Updatable'));
  });

  test(
    'lastReadBook returns text type book with highest durChapterTime',
    () async {
      await bookDao.insertBook(
        booksList: [
          _createBook(
            name: 'AudioBook',
            type: BookType.audio,
            durChapterTime: 999,
          ),
          _createBook(
            name: 'TextBook',
            type: BookType.text,
            durChapterTime: 300,
          ),
        ],
      );

      final result = await bookDao.lastReadBook;
      expect(result, isNotNull);
      expect(result!.name, equals('TextBook'));
    },
  );

  // ==================== Order Tests ====================

  test('minOrder and maxOrder return correct values', () async {
    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'OrderA', order: 5),
        _createBook(name: 'OrderB', order: 10),
        _createBook(name: 'OrderC', order: 3),
      ],
    );

    expect(await bookDao.minOrder, equals(3));
    expect(await bookDao.maxOrder, equals(10));
  });

  test('minOrder and maxOrder return 0 when no books exist', () async {
    expect(await bookDao.minOrder, equals(0));
    expect(await bookDao.maxOrder, equals(0));
  });

  // ==================== Progress / Group Update Tests ====================

  test('upProgress updates durChapterPos', () async {
    final book = _createBook();
    await bookDao.insertBook(book: book);

    await bookDao.upProgress(book.bookUrl, 42);

    final result = await bookDao.getBook(book.bookUrl);
    expect(result!.durChapterPos, equals(42));
  });

  test('upGroup updates group for matching books', () async {
    final g1 = _createBook(name: 'GroupA', group: 1);
    final g2 = _createBook(name: 'GroupB', group: 1);
    final g3 = _createBook(name: 'GroupC', group: 2);
    await bookDao.insertBook(booksList: [g1, g2, g3]);

    await bookDao.upGroup(1, 3);

    final r1 = await bookDao.getBook(g1.bookUrl);
    final r2 = await bookDao.getBook(g2.bookUrl);
    final r3 = await bookDao.getBook(g3.bookUrl);
    expect(r1!.group, equals(3));
    expect(r2!.group, equals(3));
    expect(r3!.group, equals(2));
  });

  // ==================== Delete Not Shelf / Find By Name Tests ====================

  test('deleteNotShelfBook removes books with notShelf type bit', () async {
    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'OnShelf', type: BookType.text),
        _createBook(
          name: 'NotOnShelf',
          type: BookType.text | BookType.notShelf,
        ),
      ],
    );

    await bookDao.deleteNotShelfBook();

    final allBooks = await bookDao.all;
    expect(allBooks.length, equals(1));
    expect(allBooks.first.name, equals('OnShelf'));
  });

  test('findByName returns books matching given names', () async {
    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'Alpha'),
        _createBook(name: 'Beta'),
        _createBook(name: 'Gamma'),
      ],
    );

    final result = await bookDao.findByName(['Alpha', 'Gamma']);
    expect(result.length, equals(2));
    final names = result.map((bk) => bk.name).toList();
    expect(names, containsAll(['Alpha', 'Gamma']));
  });

  test('findByName returns empty list for empty input', () async {
    final result = await bookDao.findByName([]);
    expect(result, isEmpty);
  });

  // ==================== getBooksByGroup Tests ====================

  test('getBooksByGroup returns books matching group bitmask', () async {
    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'InGroup', group: 5), // 0b101
        _createBook(name: 'NotInGroup', group: 2), // 0b010
        _createBook(name: 'AlsoInGroup', group: 7), // 0b111
      ],
    );

    // group=4 (0b100): matches InGroup (0b101 & 0b100 > 0) and AlsoInGroup (0b111 & 0b100 > 0)
    final result = await bookDao.getBooksByGroup(4);
    expect(result.length, equals(2));
    final names = result.map((bk) => bk.name).toList();
    expect(names, containsAll(['InGroup', 'AlsoInGroup']));
  });

  // ==================== getByTypeOnLine Tests ====================

  test('getByTypeOnLine returns online books of specified type', () async {
    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'OnlineAudio', type: BookType.audio),
        _createBook(name: 'LocalAudio', type: BookType.audio | BookType.local),
        _createBook(name: 'OnlineText', type: BookType.text),
      ],
    );

    final result = await bookDao.getByTypeOnLine(BookType.audio);
    expect(result.length, equals(1));
    expect(result.first.name, equals('OnlineAudio'));
  });

  // ==================== getWebBooks / getHasUpdateBooks Tests ====================

  test('getWebBooks returns non-local books', () async {
    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'Web', type: BookType.text),
        _createBook(name: 'Local', type: BookType.local),
      ],
    );

    final result = await bookDao.getWebBooks();
    expect(result.length, equals(1));
    expect(result.first.name, equals('Web'));
  });

  test('getHasUpdateBooks returns non-local updatable books', () async {
    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'CanUpdate', type: BookType.text),
        _createBook(
          name: 'CannotUpdate',
          type: BookType.text,
          canUpdate: false,
        ),
      ],
    );

    final result = await bookDao.getHasUpdateBooks();
    expect(result.length, equals(1));
    expect(result.first.name, equals('CanUpdate'));
  });

  // ==================== getAllBookUrls / getAllBookCount Tests ====================

  test('getAllBookUrls returns all URLs', () async {
    final b1 = _createBook(name: 'UrlX');
    final b2 = _createBook(name: 'UrlY');
    await bookDao.insertBook(booksList: [b1, b2]);
    final urls = await bookDao.getAllBookUrls();
    expect(urls, containsAll([b1.bookUrl, b2.bookUrl]));
  });

  test('getAllBookCount returns correct count', () async {
    await bookDao.insertBook(
      booksList: [
        _createBook(name: 'CountX'),
        _createBook(name: 'CountY'),
        _createBook(name: 'CountZ'),
      ],
    );
    expect(await bookDao.getAllBookCount(), equals(3));
  });

  // D-P1-1 给 Books 表加了这三列，但 _bookToCompanion / 行映射都漏了，
  // 表现为「写进去再读出来还是默认值」：
  //   persistedCoverUrl 不生效 → 网络封面过期后变空白
  //   durVolumeIndex / chapterInVolumeIndex 不生效 → 分卷进度丢失
  test('persistedCoverUrl 与分卷进度能往返', () async {
    final book = _createBook(bookUrl: 'https://example.com/persist_test')
      ..persistedCoverUrl = '/cache/covers/a.png'
      ..durVolumeIndex = 3
      ..chapterInVolumeIndex = 7;
    await bookDao.insertBook(book: book);

    final loaded = await bookDao.getBook('https://example.com/persist_test');
    expect(loaded, isNotNull);
    expect(loaded!.persistedCoverUrl, '/cache/covers/a.png');
    expect(loaded.durVolumeIndex, 3);
    expect(loaded.chapterInVolumeIndex, 7);
  });
}
