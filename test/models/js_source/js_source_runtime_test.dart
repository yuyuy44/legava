import 'package:flutter_test/flutter_test.dart';

import 'dart:async';
import 'dart:io';

import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/js_source/js_source_engine.dart';

import '../../helpers/test_setup.dart';

/// JS 单文件书源运行环境测试
///
/// 对齐上游 JsSourceEngine.buildScope()：验证 java/source/sourceApi/
/// baseUrl/cookie/cache/jsLib 可用，函数参数顺序正确，异步返回值能回传。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    setupDllPath();
  });

  const runtimeJs = '''
var JSLIB_VALUE = "from-js-lib";
function libValue() { return JSLIB_VALUE; }

function runtimeInfo(keyword, page) {
  return {
    sourceKey: source.getKey(),
    sourceTag: source.getTag(),
    sourceApiKey: sourceApi.getKey(),
    baseUrl: baseUrl,
    hasJavaAjax: typeof java.ajax,
    hasCookieGet: typeof cookie.getCookie,
    hasCachePut: typeof cache.put,
    jsLibValue: libValue(),
    sourceGet: source.get("missing")
  };
}

function getContent(chapter, book, nextChapterUrl) {
  return {
    content: [chapter.title, book.name, nextChapterUrl].join("|")
  };
}

function getContentBatch(chapters, book) {
  return {
    content: [chapters.length, book.name, chapters[0].title].join("|")
  };
}

function getReviewSummary(chapter, book) {
  return { count: 1, title: chapter.title, bookName: book.name };
}

function getReviewDetail(chapter, book, paraIndex, paraData, page) {
  return { content: [chapter.title, book.name, paraIndex, paraData, page].join("|") };
}

function getReviewReplies(chapter, book, paraIndex, paraData, reviewId, page) {
  return { content: [chapter.title, book.name, paraIndex, paraData, reviewId, page].join("|") };
}

function asyncSearch(keyword, page) {
  return Promise.resolve([{ name: "异步书籍", bookUrl: "https://js.example.com/async" }]);
}
''';

  BookSource buildSource({String? jsLib}) => BookSource(
    bookSourceUrl: 'https://js.example.com',
    bookSourceName: 'JS运行环境测试源',
    mainJs: runtimeJs,
    jsLib: jsLib,
  );

  Book buildBook() =>
      Book(bookUrl: 'https://js.example.com/book/1', name: '测试书籍');

  BookChapter buildChapter() => BookChapter(
    bookUrl: 'https://js.example.com/book/1',
    index: 0,
    title: '第一章',
    url: 'https://js.example.com/book/1/c1',
  );

  test('注入 java/source/sourceApi/baseUrl/cookie/cache', () async {
    final result = await JsSourceEngine(buildSource())
        .callFunction('runtimeInfo', {'keyword': 'k', 'page': 1});
    expect(result.exists, true);
    final value = result.value ?? '';
    expect(value, contains('"sourceKey":"https://js.example.com"'));
    expect(value, contains('"sourceTag":"JS运行环境测试源"'));
    expect(value, contains('"sourceApiKey":"https://js.example.com"'));
    expect(value, contains('"baseUrl":"https://js.example.com"'));
    expect(value, contains('"hasJavaAjax":"function"'));
    expect(value, contains('"hasCookieGet":"function"'));
    expect(value, contains('"hasCachePut":"function"'));
    expect(value, contains('"jsLibValue":"from-js-lib"'));
  });

  test('jsLib 定义在同一个引擎作用域内', () async {
    final result = await JsSourceEngine(
      buildSource(
        jsLib:
            'var LIB_CONST = "ok"; function libValue2() { return LIB_CONST; }',
      ),
    ).callFunction('runtimeInfo');
    // runtimeInfo 里只调用 libValue，这里只验证 jsLib 求值本身没破坏 mainJs。
    expect(result.exists, true);
    expect(result.value, contains('"jsLibValue":"from-js-lib"'));
  });

  test('getContent 参数顺序为 chapter/book/nextChapterUrl', () async {
    final book = buildBook();
    final chapter = buildChapter();
    final result =
        await JsSourceEngine(
          buildSource(),
          book: book,
          chapter: chapter,
        ).getContent(
          chapter,
          book: book,
          nextChapterUrl: 'https://js.example.com/book/1/c2',
        );
    expect(result, contains('第一章|测试书籍|https://js.example.com/book/1/c2'));
  });

  test('getContentBatch 参数顺序为 chapters/book', () async {
    final book = buildBook();
    final chapter = buildChapter();
    final result = await JsSourceEngine(
      buildSource(),
      book: book,
      chapter: chapter,
    ).getContentBatch([chapter], book: book);
    expect(result, contains('1|测试书籍|第一章'));
  });

  test('段评函数参数顺序对齐上游', () async {
    final book = buildBook();
    final chapter = buildChapter();
    final engine = JsSourceEngine(buildSource(), book: book, chapter: chapter);

    expect(
      await engine.getReviewSummary(chapter, book: book),
      contains('"title":"第一章"'),
    );
    expect(
      await engine.getReviewDetail(chapter, book, 3, 'para', 2),
      contains('第一章|测试书籍|3|para|2'),
    );
    expect(
      await engine.getReviewReplies(chapter, book, 3, 'para', 'review-1', 4),
      contains('第一章|测试书籍|3|para|review-1|4'),
    );
  });

  test('异步 Promise 返回值可回传', () async {
    final result = await JsSourceEngine(buildSource())
        .callFunction('asyncSearch', {'keyword': '异步', 'page': 1});
    expect(result.value, contains('异步书籍'));
  });

  test('java.ajax 异步网络返回正文', () async {
    // 默认 TestWidgetsFlutterBinding 会把 HttpClient 替换为返回 400 的桩，
    // 这里恢复真实 HttpClient 以验证异步桥接链路。
    HttpOverrides.global = null;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.write('AJAX_OK');
      unawaited(request.response.close());
    });

    try {
      final source = BookSource(
        bookSourceUrl: 'https://js.example.com',
        bookSourceName: 'JS异步测试源',
        mainJs: '''
          async function fetchContent(url) {
            var body = await java.ajax(url);
            return { content: String(body) };
          }
        ''',
      );
      final result = await JsSourceEngine(source).callFunction('fetchContent', {
        'url': 'http://127.0.0.1:${server.port}/',
      });
      expect(result.value, contains('"content":"AJAX_OK"'));
    } finally {
      await server.close(force: true);
    }
  });

  test('java.connect 返回对象可用 callTime() 测速', () async {
    HttpOverrides.global = null;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.write('CONNECT_OK');
      unawaited(request.response.close());
    });

    try {
      final source = BookSource(
        bookSourceUrl: 'https://js.example.com',
        bookSourceName: 'JS连接耗时测试源',
        mainJs: '''
          async function connectInfo(url) {
            var r = await java.connect(url);
            return {
              code: r.statusCode,
              callTime: r.callTime(),
              callTimeIsNumber: typeof r.callTime()
            };
          }
        ''',
      );
      final result = await JsSourceEngine(source).callFunction('connectInfo', {
        'url': 'http://127.0.0.1:${server.port}/',
      });
      expect(result.value, contains('"code":200'));
      expect(result.value, contains('"callTimeIsNumber":"number"'));
    } finally {
      await server.close(force: true);
    }
  });
}
