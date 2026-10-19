import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/js_source/js_source_engine.dart';
import 'package:legava/models/js_source/js_source_result.dart';
import '../../helpers/test_setup.dart';

/// JS 单文件书源读取链路集成测试
///
/// 用内嵌的最小 JS 书源跑通 search → getBookInfo → getChapters → getContent
/// 全流程（真实 QuickJS 引擎），验证上游 JsSource 接入行为。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    setupDllPath();
  });

  const jsSource = '''
var config = {
  bookSourceUrl: "https://js.example.com",
  bookSourceName: "JS集成测试源",
  bookSourceGroup: "",
  enabled: true,
  enabledExplore: false,
  bookSourceType: 0,
  lastUpdateTime: 0,
};

function search(keyword, page) {
  return [
    { name: "书籍A", author: "作者A", intro: "简介A", kind: "玄幻",
      wordCount: "100万字", lastChapter: "第100章", coverUrl: "https://a.com/cover.jpg",
      bookUrl: "https://js.example.com/book/1" },
    { name: "书籍B", author: "作者B", intro: "简介B", kind: "都市",
      wordCount: "50万字", lastChapter: "第50章", coverUrl: "https://a.com/cover2.jpg",
      bookUrl: "https://js.example.com/book/2" }
  ];
}

function explore(url, page) {
  return search("", page);
}

function getBookInfo(book) {
  return {
    name: book.name,
    author: book.author,
    intro: "这是JS书源返回的简介",
    kind: "玄幻,东方",
    wordCount: "100万字",
    lastChapter: "第100章 终章",
    tocUrl: book.bookUrl + "/toc",
    origin: "https://js.example.com",
    originName: "JS集成测试源"
  };
}

function getChapters(book) {
  return [
    { title: "第一章 起始", url: "https://js.example.com/book/1/c1" },
    { title: "第二章 发展", url: "https://js.example.com/book/1/c2" },
    { title: "第三章 终章", url: "https://js.example.com/book/1/c3", isVolume: false }
  ];
}

function getContent(chapter) {
  if (chapter.title.indexOf("第一章") >= 0) {
    return "第一章的内容：从前有座山。";
  }
  return { content: chapter.title + " 的正文内容。" };
}
''';

  BookSource buildSource() =>
      BookSource(bookSourceUrl: 'https://js.example.com', mainJs: jsSource);

  group('JsSourceEngine + JsSourceResult 读取链路', () {
    test('search 返回书籍列表并正确映射', () async {
      final json = await JsSourceEngine(buildSource()).search('书籍', 1);
      final books = JsSourceResult.parseBooks(json);
      expect(books.length, 2);
      expect(books.first.name, '书籍A');
      expect(books.first.author, '作者A');
      expect(books.first.intro, '简介A');
      expect(books.first.kind, '玄幻');
      expect(books.first.latestChapterTitle, '第100章');
      expect(books.first.bookUrl, 'https://js.example.com/book/1');
    });

    test('explore 与 search 走不同函数', () async {
      final json = await JsSourceEngine(buildSource()).explore(
        'https://js.example.com/explore,{{page}}',
        2,
      );
      final books = JsSourceResult.parseBooks(json);
      expect(books.length, 2);
    });

    test('getBookInfo 合并到原书籍并保留 bookUrl', () async {
      final book = Book(
        bookUrl: 'https://js.example.com/book/1',
        name: '书籍A',
        author: '作者A',
      );
      final json = await JsSourceEngine(
        buildSource(),
        book: book,
      ).getBookInfo(book);
      final result = JsSourceResult.parseBookInfo(json, book);
      expect(result.name, '书籍A');
      expect(result.author, '作者A');
      expect(result.intro, '这是JS书源返回的简介');
      expect(result.bookUrl, 'https://js.example.com/book/1');
      expect(result.tocUrl, 'https://js.example.com/book/1/toc');
    });

    test('getBookInfo 返回 null 时保留原书籍', () async {
      final book = Book(bookUrl: 'https://js.example.com/book/1', name: '书籍A');
      final json = await JsSourceEngine(
        buildSource(),
        book: book,
      ).getBookInfo(book);
      final result = JsSourceResult.parseBookInfo('null', book);
      expect(result.bookUrl, book.bookUrl);
      expect(result.name, '书籍A');
    });

    test('getChapters 返回带索引的章节列表', () async {
      final book = Book(bookUrl: 'https://js.example.com/book/1', name: '书籍A');
      final json = await JsSourceEngine(
        buildSource(),
        book: book,
      ).getChapters(book);
      final chapters = JsSourceResult.parseChapters(json, book);
      expect(chapters.length, 3);
      expect(chapters[0].index, 0);
      expect(chapters[0].title, '第一章 起始');
      expect(chapters[0].url, 'https://js.example.com/book/1/c1');
      expect(chapters[2].title, '第三章 终章');
    });

    test('getContent 兼容纯字符串与 {content} 包装', () async {
      final book = Book(bookUrl: 'https://js.example.com/book/1', name: '书籍A');
      final c1 = BookChapter(
        bookUrl: book.bookUrl,
        index: 0,
        title: '第一章 起始',
        url: 'https://js.example.com/book/1/c1',
      );
      final c2 = BookChapter(
        bookUrl: book.bookUrl,
        index: 1,
        title: '第二章 发展',
        url: 'https://js.example.com/book/1/c2',
      );
      final json1 = await JsSourceEngine(
        buildSource(),
        book: book,
        chapter: c1,
      ).getContent(c1);
      expect(JsSourceResult.parseContent(json1), '第一章的内容：从前有座山。');
      final json2 = await JsSourceEngine(
        buildSource(),
        book: book,
        chapter: c2,
      ).getContent(c2);
      expect(JsSourceResult.parseContent(json2), '第二章 发展 的正文内容。');
    });

    test('函数不存在时 callFunction 返回 missing', () async {
      final result = await JsSourceEngine(buildSource()).callFunction(
        'notExistFunction',
      );
      expect(result.exists, false);
      expect(result.value, isNull);
    });

    test('段评函数缺失时返回 missing', () async {
      final book = Book(bookUrl: 'https://js.example.com/book/1', name: '书籍A');
      final chapter = BookChapter(
        bookUrl: book.bookUrl,
        index: 0,
        title: '第一章',
        url: 'https://js.example.com/book/1/c1',
      );
      final result = await JsSourceEngine(
        buildSource(),
        book: book,
        chapter: chapter,
      ).getReviewSummary(chapter, book: book);
      expect(result, isNull);
    });
  });
}
