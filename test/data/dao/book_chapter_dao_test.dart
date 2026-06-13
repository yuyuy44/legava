import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database_schema.dart';
import 'package:legado_flutter/data/dao/book_chapter_dao.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

/// Counter to generate unique url+bookUrl pairs, avoiding the composite
/// primary key constraint on (url, bookUrl) in the Chapters table.
int _chapterCounter = 0;

/// Helper to create a test BookChapter entity with sensible defaults.
BookChapter _createChapter({
  String? url,
  String? bookUrl,
  String title = 'Chapter',
  bool isVolume = false,
  String baseUrl = 'https://example.com',
  int index = 0,
  bool isVip = false,
  bool isPay = false,
  String? resourceUrl,
  String? tag,
  String? wordCount,
  int? start,
  int? end,
  String? variable,
}) {
  _chapterCounter++;
  final effectiveUrl = url ?? 'https://example.com/chapter_$_chapterCounter';
  final effectiveBookUrl =
      bookUrl ?? 'https://example.com/book_$_chapterCounter';
  return BookChapter(
    url: effectiveUrl,
    bookUrl: effectiveBookUrl,
    title: title,
    isVolume: isVolume,
    baseUrl: baseUrl,
    index: index,
    isVip: isVip,
    isPay: isPay,
    resourceUrl: resourceUrl,
    tag: tag,
    wordCount: wordCount,
    start: start,
    end: end,
    variable: variable,
  );
}

void main() {
  late AppDatabase db;
  late BookChapterDao dao;

  setUp(() {
    _chapterCounter = 0;
    db = createTestDb();
    dao = BookChapterDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // ==================== Insert Tests ====================

  test('insertChapter inserts a single chapter', () async {
    final chapter = _createChapter(title: 'Chapter 1', index: 0);
    await dao.insertChapter(chapter: chapter);

    final result = await dao.getChapterByIndex(chapter.bookUrl, 0);
    expect(result, isNotNull);
    expect(result!.url, equals(chapter.url));
    expect(result.title, equals('Chapter 1'));
    expect(result.index, equals(0));
  });

  test('insertChapter inserts a list of chapters', () async {
    const bookUrl = 'https://example.com/mybook';
    final chapters = [
      _createChapter(bookUrl: bookUrl, title: 'Ch1', index: 0),
      _createChapter(bookUrl: bookUrl, title: 'Ch2', index: 1),
      _createChapter(bookUrl: bookUrl, title: 'Ch3', index: 2),
    ];
    await dao.insertChapter(chaptersList: chapters);

    final list = await dao.getChapterList(bookUrl);
    expect(list.length, equals(3));
  });

  test('insertChapter with both single and list inserts all', () async {
    const bookUrl = 'https://example.com/mybook';
    final single = _createChapter(bookUrl: bookUrl, title: 'Single', index: 0);
    final list = [
      _createChapter(bookUrl: bookUrl, title: 'List1', index: 1),
      _createChapter(bookUrl: bookUrl, title: 'List2', index: 2),
    ];
    await dao.insertChapter(chapter: single, chaptersList: list);

    final result = await dao.getChapterList(bookUrl);
    expect(result.length, equals(3));
  });

  test('insertChapter replaces existing chapter with same url and bookUrl',
      () async {
    const bookUrl = 'https://example.com/mybook';
    const chapterUrl = 'https://example.com/ch1';
    final original = _createChapter(
      url: chapterUrl,
      bookUrl: bookUrl,
      title: 'Original',
      index: 0,
    );
    await dao.insertChapter(chapter: original);

    final updated = _createChapter(
      url: chapterUrl,
      bookUrl: bookUrl,
      title: 'Updated',
      index: 0,
    );
    await dao.insertChapter(chapter: updated);

    final result = await dao.getChapterByIndex(bookUrl, 0);
    expect(result!.title, equals('Updated'));
  });

  // ==================== Get Chapter List Tests ====================

  test('getChapterList returns chapters ordered by index', () async {
    const bookUrl = 'https://example.com/mybook';
    final chapters = [
      _createChapter(bookUrl: bookUrl, title: 'Ch2', index: 2),
      _createChapter(bookUrl: bookUrl, title: 'Ch0', index: 0),
      _createChapter(bookUrl: bookUrl, title: 'Ch1', index: 1),
    ];
    await dao.insertChapter(chaptersList: chapters);

    final result = await dao.getChapterList(bookUrl);
    expect(result.length, equals(3));
    expect(result[0].title, equals('Ch0'));
    expect(result[1].title, equals('Ch1'));
    expect(result[2].title, equals('Ch2'));
  });

  test('getChapterList returns empty list for non-existent book', () async {
    final result = await dao.getChapterList('https://example.com/nonexistent');
    expect(result, isEmpty);
  });

  test('getChapterListWithRange returns chapters within index range', () async {
    const bookUrl = 'https://example.com/mybook';
    final chapters = List.generate(
      5,
      (i) => _createChapter(bookUrl: bookUrl, title: 'Ch$i', index: i),
    );
    await dao.insertChapter(chaptersList: chapters);

    final result = await dao.getChapterListWithRange(bookUrl, 1, 3);
    expect(result.length, equals(3));
    expect(result[0].index, equals(1));
    expect(result[1].index, equals(2));
    expect(result[2].index, equals(3));
  });

  test('getChapterListWithRange returns empty when no chapters in range',
      () async {
    const bookUrl = 'https://example.com/mybook';
    await dao.insertChapter(
      chapter: _createChapter(bookUrl: bookUrl, title: 'Ch0', index: 0),
    );

    final result = await dao.getChapterListWithRange(bookUrl, 5, 10);
    expect(result, isEmpty);
  });

  // ==================== Get Chapter By Index / Title Tests ====================

  test('getChapterByIndex returns the correct chapter', () async {
    const bookUrl = 'https://example.com/mybook';
    await dao.insertChapter(
      chaptersList: [
        _createChapter(bookUrl: bookUrl, title: 'First', index: 0),
        _createChapter(bookUrl: bookUrl, title: 'Second', index: 1),
      ],
    );

    final result = await dao.getChapterByIndex(bookUrl, 1);
    expect(result, isNotNull);
    expect(result!.title, equals('Second'));
  });

  test('getChapterByIndex returns null for non-existent index', () async {
    const bookUrl = 'https://example.com/mybook';
    await dao.insertChapter(
      chapter: _createChapter(bookUrl: bookUrl, title: 'Only', index: 0),
    );

    final result = await dao.getChapterByIndex(bookUrl, 99);
    expect(result, isNull);
  });

  test('getChapterByTitle returns the correct chapter', () async {
    const bookUrl = 'https://example.com/mybook';
    await dao.insertChapter(
      chaptersList: [
        _createChapter(bookUrl: bookUrl, title: 'Alpha', index: 0),
        _createChapter(bookUrl: bookUrl, title: 'Beta', index: 1),
      ],
    );

    final result = await dao.getChapterByTitle(bookUrl, 'Beta');
    expect(result, isNotNull);
    expect(result!.title, equals('Beta'));
    expect(result.index, equals(1));
  });

  test('getChapterByTitle returns null for non-existent title', () async {
    const bookUrl = 'https://example.com/mybook';
    await dao.insertChapter(
      chapter: _createChapter(bookUrl: bookUrl, title: 'Alpha', index: 0),
    );

    final result = await dao.getChapterByTitle(bookUrl, 'NonExistent');
    expect(result, isNull);
  });

  // ==================== Search Tests ====================

  test('search returns chapters matching title keyword', () async {
    const bookUrl = 'https://example.com/mybook';
    await dao.insertChapter(
      chaptersList: [
        _createChapter(bookUrl: bookUrl, title: 'Introduction', index: 0),
        _createChapter(bookUrl: bookUrl, title: 'Chapter One', index: 1),
        _createChapter(bookUrl: bookUrl, title: 'Intro to Dart', index: 2),
      ],
    );

    final result = await dao.search(bookUrl, 'Intro');
    expect(result.length, equals(2));
    final titles = result.map((c) => c.title).toList();
    expect(titles, containsAll(['Introduction', 'Intro to Dart']));
  });

  test('search returns empty list when no matches', () async {
    const bookUrl = 'https://example.com/mybook';
    await dao.insertChapter(
      chapter: _createChapter(bookUrl: bookUrl, title: 'Chapter One', index: 0),
    );

    final result = await dao.search(bookUrl, 'NonExistent');
    expect(result, isEmpty);
  });

  test('searchWithRange returns chapters matching keyword within index range',
      () async {
    const bookUrl = 'https://example.com/mybook';
    await dao.insertChapter(
      chaptersList: [
        _createChapter(
          bookUrl: bookUrl,
          title: 'Intro Chapter',
          index: 0,
        ),
        _createChapter(
          bookUrl: bookUrl,
          title: 'Main Intro',
          index: 1,
        ),
        _createChapter(
          bookUrl: bookUrl,
          title: 'Intro Summary',
          index: 5,
        ),
      ],
    );

    final result = await dao.searchWithRange(bookUrl, 'Intro', 0, 2);
    expect(result.length, equals(2));
    expect(result[0].index, equals(0));
    expect(result[1].index, equals(1));
  });

  // ==================== Count Tests ====================

  test('getChapterCount returns correct count for a book', () async {
    const bookUrl = 'https://example.com/mybook';
    await dao.insertChapter(
      chaptersList: [
        _createChapter(bookUrl: bookUrl, title: 'Ch0', index: 0),
        _createChapter(bookUrl: bookUrl, title: 'Ch1', index: 1),
        _createChapter(bookUrl: bookUrl, title: 'Ch2', index: 2),
      ],
    );

    expect(await dao.getChapterCount(bookUrl), equals(3));
  });

  test('getChapterCount returns 0 for non-existent book', () async {
    expect(await dao.getChapterCount('https://example.com/nonexistent'), equals(0));
  });

  // ==================== Update Tests ====================

  test('updateChapter updates an existing chapter', () async {
    const bookUrl = 'https://example.com/mybook';
    final chapter = _createChapter(
      bookUrl: bookUrl,
      title: 'Original',
      index: 0,
    );
    await dao.insertChapter(chapter: chapter);

    final updated = chapter.copyWith(title: 'Updated Title');
    await dao.updateChapter(updated);

    final result = await dao.getChapterByIndex(bookUrl, 0);
    expect(result, isNotNull);
    expect(result!.title, equals('Updated Title'));
  });

  // ==================== Delete Tests ====================

  test('deleteByBook removes all chapters for a book', () async {
    const bookUrl = 'https://example.com/mybook';
    const otherBookUrl = 'https://example.com/otherbook';
    await dao.insertChapter(
      chaptersList: [
        _createChapter(bookUrl: bookUrl, title: 'Ch0', index: 0),
        _createChapter(bookUrl: bookUrl, title: 'Ch1', index: 1),
        _createChapter(bookUrl: otherBookUrl, title: 'OtherCh0', index: 0),
      ],
    );

    await dao.deleteByBook(bookUrl);

    expect(await dao.getChapterList(bookUrl), isEmpty);
    expect(await dao.getChapterList(otherBookUrl), isNotEmpty);
  });

  // ==================== upWordCount Tests ====================

  test('upWordCount updates wordCount for a specific chapter', () async {
    const bookUrl = 'https://example.com/mybook';
    final chapter = _createChapter(
      bookUrl: bookUrl,
      title: 'Ch0',
      index: 0,
      wordCount: '1000',
    );
    await dao.insertChapter(chapter: chapter);

    await dao.upWordCount(bookUrl, chapter.url, '2500');

    final result = await dao.getChapterByIndex(bookUrl, 0);
    expect(result, isNotNull);
    expect(result!.wordCount, equals('2500'));
  });

  // ==================== Boolean Field Mapping Tests ====================

  test('isVolume, isVip, isPay are correctly mapped from database', () async {
    const bookUrl = 'https://example.com/mybook';
    final chapter = _createChapter(
      bookUrl: bookUrl,
      title: 'Special Chapter',
      index: 0,
      isVolume: true,
      isVip: true,
      isPay: true,
    );
    await dao.insertChapter(chapter: chapter);

    final result = await dao.getChapterByIndex(bookUrl, 0);
    expect(result, isNotNull);
    expect(result!.isVolume, isTrue);
    expect(result.isVip, isTrue);
    expect(result.isPay, isTrue);
  });

  test('nullable fields are correctly stored and retrieved', () async {
    const bookUrl = 'https://example.com/mybook';
    final chapter = _createChapter(
      bookUrl: bookUrl,
      title: 'Full Chapter',
      index: 0,
      resourceUrl: 'https://cdn.example.com/res',
      tag: 'important',
      wordCount: '3000',
      start: 100,
      end: 500,
      variable: '{"key":"value"}',
    );
    await dao.insertChapter(chapter: chapter);

    final result = await dao.getChapterByIndex(bookUrl, 0);
    expect(result, isNotNull);
    expect(result!.resourceUrl, equals('https://cdn.example.com/res'));
    expect(result.tag, equals('important'));
    expect(result.wordCount, equals('3000'));
    expect(result.start, equals(100));
    expect(result.end, equals(500));
    expect(result.variable, equals('{"key":"value"}'));
  });
}
