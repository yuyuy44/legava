import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/dao/bookmark_dao.dart';
import 'package:legava/data/entities/bookmark.dart' as b;

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

/// Helper to create a Bookmark with deterministic time
b.Bookmark makeBookmark({
  int time = 1000,
  String bookName = 'TestBook',
  String bookAuthor = 'TestAuthor',
  int chapterIndex = 1,
  int chapterPos = 0,
  String chapterName = 'Chapter 1',
  String bookText = 'Some text',
  String content = 'Bookmark content',
}) {
  return b.Bookmark(
    time: time,
    bookName: bookName,
    bookAuthor: bookAuthor,
    chapterIndex: chapterIndex,
    chapterPos: chapterPos,
    chapterName: chapterName,
    bookText: bookText,
    content: content,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late BookmarkDao dao;

  setUp(() {
    db = createTestDb();
    dao = BookmarkDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // ==================== all ====================

  test('all returns empty list when no bookmarks exist', () async {
    final result = await dao.all;
    expect(result, isEmpty);
  });

  test('all returns all inserted bookmarks ordered by bookName, bookAuthor, chapterIndex, chapterPos', () async {
    final b1 = makeBookmark(
      time: 1,
      bookName: 'BBook',
      bookAuthor: 'AuthorA',
      chapterIndex: 2,
      chapterPos: 10,
    );
    final b2 = makeBookmark(
      time: 2,
      bookName: 'ABook',
      bookAuthor: 'AuthorB',
      chapterPos: 5,
    );
    final b3 = makeBookmark(
      time: 3,
      bookName: 'ABook',
      bookAuthor: 'AuthorA',
      chapterPos: 3,
    );
    await dao.insertBookmark(bookmarks: [b1, b2, b3]);

    final result = await dao.all;
    expect(result.length, 3);
    // Ordered by bookName asc, then bookAuthor asc, then chapterIndex asc, then chapterPos asc
    expect(result[0].time, 3); // ABook, AuthorA
    expect(result[1].time, 2); // ABook, AuthorB
    expect(result[2].time, 1); // BBook, AuthorA
  });

  // ==================== getByBook ====================

  test('getByBook returns bookmarks matching bookName and bookAuthor ordered by chapterIndex', () async {
    final b1 = makeBookmark(
      time: 10,
      bookName: 'MyBook',
      bookAuthor: 'Auth',
      chapterIndex: 3,
    );
    final b2 = makeBookmark(time: 11, bookName: 'MyBook', bookAuthor: 'Auth');
    final b3 = makeBookmark(
      time: 12,
      bookName: 'OtherBook',
      bookAuthor: 'Auth',
      chapterIndex: 2,
    );
    await dao.insertBookmark(bookmarks: [b1, b2, b3]);

    final result = await dao.getByBook('MyBook', 'Auth');
    expect(result.length, 2);
    expect(result[0].chapterIndex, 1);
    expect(result[1].chapterIndex, 3);
  });

  test('getByBook returns empty list when no match', () async {
    await dao.insertBookmark(
      bookmark: makeBookmark(bookName: 'MyBook', bookAuthor: 'Auth'),
    );
    final result = await dao.getByBook('NoBook', 'NoAuth');
    expect(result, isEmpty);
  });

  // ==================== search ====================

  test('search finds bookmarks matching key in chapterName', () async {
    final b1 = makeBookmark(
      time: 20,
      bookName: 'Book1',
      bookAuthor: 'Auth1',
      chapterName: 'The Dragon Awakens',
      content: 'Some text',
    );
    final b2 = makeBookmark(
      time: 21,
      bookName: 'Book1',
      bookAuthor: 'Auth1',
      chapterName: 'The Hero Falls',
      content: 'Dragon mentioned here',
    );
    final b3 = makeBookmark(
      time: 22,
      bookName: 'Book1',
      bookAuthor: 'Auth1',
      chapterName: 'Quiet Night',
      content: 'Nothing special',
    );
    await dao.insertBookmark(bookmarks: [b1, b2, b3]);

    final result = await dao.search('Book1', 'Auth1', 'Dragon');
    expect(result.length, 2);
    expect(result.any((bm) => bm.time == 20), isTrue);
    expect(result.any((bm) => bm.time == 21), isTrue);
  });

  test('search finds bookmarks matching key in content', () async {
    final b1 = makeBookmark(
      time: 30,
      bookName: 'Book2',
      bookAuthor: 'Auth2',
      chapterName: 'Chapter A',
      content: 'The sword of truth',
    );
    final b2 = makeBookmark(
      time: 31,
      bookName: 'Book2',
      bookAuthor: 'Auth2',
      chapterName: 'Chapter B',
      content: 'A peaceful day',
    );
    await dao.insertBookmark(bookmarks: [b1, b2]);

    final result = await dao.search('Book2', 'Auth2', 'sword');
    expect(result.length, 1);
    expect(result[0].time, 30);
  });

  test('search returns empty when key does not match', () async {
    await dao.insertBookmark(
      bookmark: makeBookmark(
        time: 40,
        bookName: 'Book3',
        bookAuthor: 'Auth3',
        chapterName: 'Hello',
        content: 'World',
      ),
    );
    final result = await dao.search('Book3', 'Auth3', 'missing');
    expect(result, isEmpty);
  });

  test('search only searches within the specified book and author', () async {
    final b1 = makeBookmark(
      time: 50,
      bookName: 'BookA',
      bookAuthor: 'AuthA',
      chapterName: 'Dragon',
      content: 'text',
    );
    final b2 = makeBookmark(
      time: 51,
      bookName: 'BookB',
      bookAuthor: 'AuthB',
      chapterName: 'Dragon',
      content: 'text',
    );
    await dao.insertBookmark(bookmarks: [b1, b2]);

    final result = await dao.search('BookA', 'AuthA', 'Dragon');
    expect(result.length, 1);
    expect(result[0].bookName, 'BookA');
  });

  // ==================== insertBookmark ====================

  test('insertBookmark inserts a single bookmark', () async {
    final bookmark = makeBookmark(time: 100, bookName: 'Single');
    await dao.insertBookmark(bookmark: bookmark);

    final result = await dao.all;
    expect(result.length, 1);
    expect(result[0].bookName, 'Single');
  });

  test('insertBookmark inserts multiple bookmarks', () async {
    final bookmarks = <b.Bookmark>[
      makeBookmark(time: 200, bookName: 'Multi1'),
      makeBookmark(time: 201, bookName: 'Multi2'),
    ];
    await dao.insertBookmark(bookmarks: bookmarks);

    final result = await dao.all;
    expect(result.length, 2);
  });

  test('insertBookmark inserts both single and batch bookmarks', () async {
    await dao.insertBookmark(
      bookmark: makeBookmark(time: 300, bookName: 'Single'),
      bookmarks: <b.Bookmark>[
        makeBookmark(time: 301, bookName: 'Batch1'),
        makeBookmark(time: 302, bookName: 'Batch2'),
      ],
    );

    final result = await dao.all;
    expect(result.length, 3);
  });

  test(
    'insertBookmark replaces existing bookmark with same time (upsert)',
    () async {
      final original = makeBookmark(
        time: 400,
        bookName: 'Original',
        content: 'Old content',
      );
      await dao.insertBookmark(bookmark: original);

      final updated = makeBookmark(
        time: 400,
        bookName: 'Updated',
        content: 'New content',
      );
      await dao.insertBookmark(bookmark: updated);

      final result = await dao.all;
      expect(result.length, 1);
      expect(result[0].bookName, 'Updated');
      expect(result[0].content, 'New content');
    },
  );

  // ==================== updateBookmark ====================

  test('updateBookmark updates an existing bookmark', () async {
    final original = makeBookmark(
      time: 500,
      bookName: 'BeforeUpdate',
      content: 'Old',
    );
    await dao.insertBookmark(bookmark: original);

    final updated = original.copyWith(bookName: 'AfterUpdate', content: 'New');
    await dao.updateBookmark(updated);

    final result = await dao.all;
    expect(result.length, 1);
    expect(result[0].bookName, 'AfterUpdate');
    expect(result[0].content, 'New');
  });

  test('updateBookmark returns 0 when no matching bookmark exists', () async {
    final bookmark = makeBookmark(time: 999, bookName: 'Ghost');
    final affected = await dao.updateBookmark(bookmark);
    expect(affected, 0);
  });

  // ==================== deleteBookmark ====================

  test('deleteBookmark deletes a single bookmark', () async {
    final b1 = makeBookmark(time: 600, bookName: 'ToDelete');
    final b2 = makeBookmark(time: 601, bookName: 'ToKeep');
    await dao.insertBookmark(bookmarks: [b1, b2]);

    await dao.deleteBookmark(bookmark: b1);

    final result = await dao.all;
    expect(result.length, 1);
    expect(result[0].bookName, 'ToKeep');
  });

  test('deleteBookmark deletes multiple bookmarks', () async {
    final b1 = makeBookmark(time: 700, bookName: 'Del1');
    final b2 = makeBookmark(time: 701, bookName: 'Del2');
    final b3 = makeBookmark(time: 702, bookName: 'Keep');
    await dao.insertBookmark(bookmarks: [b1, b2, b3]);

    await dao.deleteBookmark(bookmarks: [b1, b2]);

    final result = await dao.all;
    expect(result.length, 1);
    expect(result[0].bookName, 'Keep');
  });

  test('deleteBookmark deletes both single and batch bookmarks', () async {
    final b1 = makeBookmark(time: 800, bookName: 'SingleDel');
    final b2 = makeBookmark(time: 801, bookName: 'BatchDel1');
    final b3 = makeBookmark(time: 802, bookName: 'BatchDel2');
    final b4 = makeBookmark(time: 803, bookName: 'Survivor');
    await dao.insertBookmark(bookmarks: [b1, b2, b3, b4]);

    await dao.deleteBookmark(bookmark: b1, bookmarks: [b2, b3]);

    final result = await dao.all;
    expect(result.length, 1);
    expect(result[0].bookName, 'Survivor');
  });

  // ==================== flowAll ====================

  test('flowAll emits initial empty list and updates on insert', () async {
    final stream = dao.flowAll();

    // Expect initial empty emission
    final firstEmission = await stream.first;
    expect(firstEmission, isEmpty);

    // Insert and re-listen
    await dao.insertBookmark(
      bookmark: makeBookmark(time: 900, bookName: 'StreamBook'),
    );
    final secondEmission = await stream.first;
    expect(secondEmission.length, 1);
    expect(secondEmission[0].bookName, 'StreamBook');
  });

  // ==================== flowByBook ====================

  test('flowByBook emits bookmarks for specified book', () async {
    await dao.insertBookmark(
      bookmark: makeBookmark(bookName: 'FlowBook', bookAuthor: 'FlowAuth'),
    );
    final stream = dao.flowByBook('FlowBook', 'FlowAuth');

    final emission = await stream.first;
    expect(emission.length, 1);
    expect(emission[0].bookName, 'FlowBook');
  });

  test('flowByBook does not emit bookmarks from other books', () async {
    await dao.insertBookmark(
      bookmark: makeBookmark(
        time: 1100,
        bookName: 'FlowBook',
        bookAuthor: 'FlowAuth',
      ),
    );
    await dao.insertBookmark(
      bookmark: makeBookmark(
        time: 1101,
        bookName: 'OtherBook',
        bookAuthor: 'FlowAuth',
      ),
    );
    final stream = dao.flowByBook('FlowBook', 'FlowAuth');

    final emission = await stream.first;
    expect(emission.length, 1);
    expect(emission[0].bookName, 'FlowBook');
  });

  // ==================== flowSearch ====================

  test(
    'flowSearch emits bookmarks matching key in chapterName or content',
    () async {
      await dao.insertBookmark(
        bookmarks: <b.Bookmark>[
          makeBookmark(
            time: 1200,
            bookName: 'SBook',
            bookAuthor: 'SAuth',
            chapterName: 'Fire Storm',
            content: 'text',
          ),
          makeBookmark(
            time: 1201,
            bookName: 'SBook',
            bookAuthor: 'SAuth',
            chapterName: 'Calm',
            content: 'Fire and ice',
          ),
          makeBookmark(
            time: 1202,
            bookName: 'SBook',
            bookAuthor: 'SAuth',
            chapterName: 'Wind',
            content: 'Breeze',
          ),
        ],
      );
      final stream = dao.flowSearch('SBook', 'SAuth', 'Fire');

      final emission = await stream.first;
      expect(emission.length, 2);
      expect(emission.any((bm) => bm.chapterName == 'Fire Storm'), isTrue);
      expect(emission.any((bm) => bm.content == 'Fire and ice'), isTrue);
    },
  );

  test('renameBook 同步书名作者，只影响匹配的行', () async {
    await dao.insertBookmark(
      bookmarks: [
        makeBookmark(time: 1, bookName: '旧名', bookAuthor: '旧作者'),
        makeBookmark(time: 2, bookName: '别的书', bookAuthor: '旧作者'),
      ],
    );

    final affected = await dao.renameBook('旧名', '旧作者', '新名', '新作者');
    expect(affected, 1);

    final all = await dao.all;
    final renamed = all.firstWhere((b) => b.time == 1);
    expect(renamed.bookName, '新名');
    expect(renamed.bookAuthor, '新作者');

    // 同名不同书的不该被改
    final untouched = all.firstWhere((b) => b.time == 2);
    expect(untouched.bookName, '别的书');
    expect(untouched.bookAuthor, '旧作者');
  });
}
