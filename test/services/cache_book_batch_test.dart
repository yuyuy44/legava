import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rule/content_rule.dart';

/// 缓存下载的批量正文门槛（对应上游 CacheBook.download 的批量分支）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Book book() => Book(
        bookUrl: 'https://a.com/book/1',
        tocUrl: 'https://a.com/toc',
        origin: 'https://a.com',
        originName: '测试源',
        name: '测试书',
        author: '作者',
      );

  BookChapter chapter(int index, {bool volume = false}) => BookChapter(
        url: volume ? 'volume$index' : 'https://a.com/c/$index',
        title: '第$index章',
        index: index,
        bookUrl: 'https://a.com/book/1',
        isVolume: volume,
      );

  BookSource source({
    int maxBatchSize = 0,
    String? contentBatch,
  }) =>
      BookSource(
        bookSourceUrl: 'https://a.com',
        bookSourceName: '测试源',
        ruleContent: ContentRule(
          content: 'p@text',
          maxBatchSize: maxBatchSize,
          contentBatch: contentBatch,
        ),
      );

  /// 复刻 CacheBookService 的批量门槛判断（与实现保持一致）
  bool shouldTryBatch(BookSource source, List<BookChapter> pending) =>
      source.supportContentBatch() && pending.length >= 2;

  group('批量正文触发门槛', () {
    test('书源不支持批量时不走批量（退回单章）', () {
      final s = source(maxBatchSize: 1, contentBatch: '<js>a</js>');
      expect(s.supportContentBatch(), isFalse);
      expect(shouldTryBatch(s, [chapter(1), chapter(2)]), isFalse);
    });

    test('书源支持但只剩 1 章时不走批量（上游要求 >= 2）', () {
      final s = source(maxBatchSize: 3, contentBatch: '<js>a</js>');
      expect(s.supportContentBatch(), isTrue);
      expect(shouldTryBatch(s, [chapter(1)]), isFalse);
    });

    test('书源支持且 >= 2 章时走批量，批量大小受限制', () {
      final s = source(maxBatchSize: 3, contentBatch: '<js>a</js>');
      expect(shouldTryBatch(s, [chapter(1), chapter(2)]), isTrue);
      expect(s.contentBatchSize(), 3);

      // 批次上限：5 章但批量大小为 3 → 本批只取 3 章
      final pending = [
        chapter(1),
        chapter(2),
        chapter(3),
        chapter(4),
        chapter(5),
      ];
      final batch = pending.take(s.contentBatchSize()).toList();
      expect(batch, hasLength(3));
    });

    test('卷章节不进本批（上游过滤 isVolume）', () {
      final pending = [
        chapter(1, volume: true),
        chapter(2),
        chapter(3),
      ].where((c) => !c.isVolume).toList();
      expect(pending.map((c) => c.index), [2, 3]);
    });
  });
}
