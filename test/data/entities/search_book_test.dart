import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/entities/search_book.dart';
import 'package:legava_flutter/constants/book_type.dart';
import 'package:legava_flutter/helpers/rule_big_data_help.dart';
import '../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  initTestI18n();
  RuleBigDataHelp.enableMemoryStorage();
  group('SearchBook', () {
    test('default constructor values', () {
      final book = SearchBook();
      expect(book.bookUrl, '');
      expect(book.origin, '');
      expect(book.originName, '');
      // type 默认值为 BookType.text (= 8)，与原项目一致
      // 原项目 SearchBook.kt: var type: Int = BookType.text (BookType.text = 0b1000 = 8)
      expect(book.type, BookType.text);
      expect(book.name, '');
      expect(book.author, '');
      expect(book.kind, isNull);
      expect(book.coverUrl, isNull);
      expect(book.intro, isNull);
      expect(book.tocUrl, '');
      expect(book.originOrder, 0);
      expect(book.chapterWordCount, -1);
      expect(book.respondTime, -1);
    });

    test('toBook converts to Book entity', () {
      final searchBook = SearchBook(
        bookUrl: 'https://example.com/book1',
        origin: 'https://source.com',
        originName: '源名称',
        name: '测试书名',
        author: '作者',
        type: 8,
        coverUrl: 'https://example.com/cover.jpg',
        intro: '简介',
      );
      final book = searchBook.toBook();
      expect(book.bookUrl, 'https://example.com/book1');
      expect(book.origin, 'https://source.com');
      expect(book.name, '测试书名');
      expect(book.author, '作者');
      expect(book.type, 8);
    });

    test('equality based on bookUrl', () {
      final book1 = SearchBook(bookUrl: 'https://example.com/book1');
      final book2 = SearchBook(bookUrl: 'https://example.com/book1', name: 'different');
      final book3 = SearchBook(bookUrl: 'https://example.com/book2');
      expect(book1 == book2, true);
      expect(book1 == book3, false);
    });

    test('compareTo orders by originOrder descending', () {
      final book1 = SearchBook(originOrder: 1);
      final book2 = SearchBook(originOrder: 2);
      expect(book1.compareTo(book2), greaterThan(0));
      expect(book2.compareTo(book1), lessThan(0));
    });

    test('origins set contains origin', () {
      final book = SearchBook(origin: 'https://source1.com');
      expect(book.origins, contains('https://source1.com'));
    });

    test('addOrigin adds to origins set', () {
      final book = SearchBook(origin: 'https://source1.com');
      book.addOrigin('https://source2.com');
      expect(book.origins, contains('https://source1.com'));
      expect(book.origins, contains('https://source2.com'));
    });

    test('getDisplayLastChapterTitle with value', () {
      final book = SearchBook(latestChapterTitle: '第100章');
      expect(book.getDisplayLastChapterTitle(), '第100章');
    });

    test('getDisplayLastChapterTitle with null', () {
      final book = SearchBook();
      expect(book.getDisplayLastChapterTitle(), '无最新章节');
    });

    test('getDisplayLastChapterTitle with empty', () {
      final book = SearchBook(latestChapterTitle: '');
      expect(book.getDisplayLastChapterTitle(), '无最新章节');
    });

    test('trimIntro with content', () {
      final book = SearchBook(intro: '这是一本好书');
      expect(book.trimIntro(), '简介: 这是一本好书');
    });

    test('trimIntro with null intro', () {
      final book = SearchBook();
      expect(book.trimIntro(), '简介为空');
    });

    test('trimIntro with empty intro', () {
      final book = SearchBook(intro: '');
      expect(book.trimIntro(), '简介为空');
    });

    test('trimIntro with whitespace intro', () {
      final book = SearchBook(intro: '   ');
      expect(book.trimIntro(), '简介为空');
    });

    test('releaseHtmlData clears html fields', () {
      final book = SearchBook(infoHtml: '<html>', tocHtml: '<toc>');
      book.releaseHtmlData();
      expect(book.infoHtml, isNull);
      expect(book.tocHtml, isNull);
    });

    test('primaryStr returns origin + bookUrl', () {
      final book = SearchBook(
        origin: 'https://source.com',
        bookUrl: 'https://example.com/book1',
      );
      expect(book.primaryStr(), 'https://source.comhttps://example.com/book1');
    });

    test('sameBookTypeLocal compares local type bits', () {
      final book = SearchBook(type: BookType.text | BookType.local);
      expect(book.sameBookTypeLocal(BookType.text | BookType.local), true);
      expect(book.sameBookTypeLocal(BookType.text), false);
    });

    test('getKindList with wordCount and kind', () {
      final book = SearchBook(wordCount: '100万字', kind: '玄幻');
      final list = book.getKindList();
      expect(list, ['100万字', '玄幻']);
    });

    test('getKindList with only wordCount', () {
      final book = SearchBook(wordCount: '100万字');
      final list = book.getKindList();
      expect(list, ['100万字']);
    });

    test('getKindList with null values', () {
      final book = SearchBook();
      expect(book.getKindList(), []);
    });

    test('putVariable and getVariable', () {
      final book = SearchBook();
      book.putVariable('key1', 'value1');
      expect(book.getVariable('key1'), 'value1');
    });

    test('putVariable with null removes key', () {
      final book = SearchBook();
      book.putVariable('key1', 'value1');
      book.putVariable('key1', null);
      expect(book.getVariable('key1'), '');
    });

    test('copyWith preserves values', () {
      final book = SearchBook(
        bookUrl: 'https://example.com/book1',
        name: '测试',
        author: '作者',
      );
      final copied = book.copyWith(name: '新名称');
      expect(copied.bookUrl, 'https://example.com/book1');
      expect(copied.name, '新名称');
      expect(copied.author, '作者');
    });

    test('toJson fromJson round-trip', () {
      final book = SearchBook(
        bookUrl: 'https://example.com/book1',
        name: '测试书名',
        author: '作者',
        type: 8,
      );
      final json = book.toJson();
      final restored = SearchBook.fromJson(json);
      expect(restored.bookUrl, book.bookUrl);
      expect(restored.name, book.name);
      expect(restored.author, book.author);
      expect(restored.type, book.type);
    });
  });
}
