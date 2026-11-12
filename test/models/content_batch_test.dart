import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/web_book/book_content.dart';

/// 批量正文（对应上游 BookSource.supportContentBatch / contentBatchSize
/// 与 BookContent.analyzeContentBatch）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BookSource source({
    int maxBatchSize = 0,
    String? contentBatch,
    bool jsSource = false,
  }) => BookSource(
    bookSourceUrl: 'https://a.com',
    bookSourceName: '测试源',
    mainJs: jsSource
        ? 'function getContentBatch(chapters, book) { return ""; }'
        : null,
    ruleContent: ContentRule(
      content: 'p@text',
      maxBatchSize: maxBatchSize,
      contentBatch: contentBatch,
    ),
  );

  BookChapter chapter(int index) => BookChapter(
    url: 'https://a.com/c/$index',
    title: '第$index章',
    index: index,
    bookUrl: 'https://a.com/book/1',
  );

  Book book() => Book(
    bookUrl: 'https://a.com/book/1',
    tocUrl: 'https://a.com/toc',
    origin: 'https://a.com',
    originName: '测试源',
    name: '测试书',
    author: '作者',
  );

  group('supportContentBatch', () {
    test('批量上限 <= 1 时不支持', () {
      expect(
        source(
          maxBatchSize: 1,
          contentBatch: '<js>a</js>',
        ).supportContentBatch(),
        isFalse,
      );
      expect(
        source(
          maxBatchSize: 0,
          contentBatch: '<js>a</js>',
        ).supportContentBatch(),
        isFalse,
      );
    });

    test('JS 源：有 maxBatchSize 即支持（不看 contentBatch）', () {
      expect(
        source(maxBatchSize: 3, jsSource: true).supportContentBatch(),
        isTrue,
      );
    });

    test('普通源：需要 contentBatch 规则', () {
      expect(
        source(
          maxBatchSize: 3,
          contentBatch: '<js>a</js>',
        ).supportContentBatch(),
        isTrue,
      );
      expect(source(maxBatchSize: 3).supportContentBatch(), isFalse);
      expect(
        source(maxBatchSize: 3, contentBatch: '  ').supportContentBatch(),
        isFalse,
      );
    });
  });

  group('contentBatchSize', () {
    test('不支持时为 1', () {
      expect(source(maxBatchSize: 1).contentBatchSize(), 1);
    });

    test('限制在 1..50（上游 MAX_CONTENT_BATCH_SIZE = 50）', () {
      expect(
        source(maxBatchSize: 5, contentBatch: '<js>a</js>').contentBatchSize(),
        5,
      );
      expect(
        source(
          maxBatchSize: 500,
          contentBatch: '<js>a</js>',
        ).contentBatchSize(),
        50,
      );
    });
  });

  group('analyzeContentBatch', () {
    test('未配置批量规则时报错（上游 NoStackTraceException）', () async {
      expect(
        () => BookContentParser.analyzeContentBatch(
          bookSource: source(maxBatchSize: 3),
          book: book(),
          chapters: [chapter(1)],
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('章节为空时直接返回空列表', () async {
      final missing = await BookContentParser.analyzeContentBatch(
        bookSource: source(maxBatchSize: 3, contentBatch: '<js>a</js>'),
        book: book(),
        chapters: const <BookChapter>[],
      );
      expect(missing, isEmpty);
    });

    test('非 JavaScript 规则时报错（上游拒绝普通规则）', () async {
      expect(
        () => BookContentParser.analyzeContentBatch(
          bookSource: source(maxBatchSize: 3, contentBatch: 'p@text'),
          book: book(),
          chapters: [chapter(1)],
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}
