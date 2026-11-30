import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/ui/book/changesource/change_source_result_options.dart';

/// 对应上游 ChangeSourceResultOptionsTest：字数区间（绝对/相对）、
/// 响应时间排序、当前书源固定首项。
void main() {
  SearchBook book(
    String url, {
    int wordCount = -1,
    int respondTime = -1,
    String origin = 'o',
  }) => SearchBook(
    name: url,
    author: 'a',
    bookUrl: 'https://x/$url',
    origin: 'https://origin/$origin',
    chapterWordCount: wordCount,
    respondTime: respondTime,
  );

  /// 已测字数 + 已测响应时间（过滤只对「测过」的书生效，与上游
  /// hasMeasurement 的 both>=0 口径一致）
  SearchBook measured(
    String url, {
    required int wordCount,
    int respondTime = 0,
  }) => book(url, wordCount: wordCount, respondTime: respondTime);

  int byUrl(SearchBook a, SearchBook b) => a.bookUrl.compareTo(b.bookUrl);

  test('固定首项在最前，且不参与过滤与排序', () {
    final books = [
      measured('b', wordCount: 100),
      measured('cur', wordCount: 1), // 不达区间也要留在首项
      measured('c', wordCount: 300),
    ];
    final result = applyChangeSourceResultOptions(
      books: books,
      filterMode: ChangeSourceFilterMode.absolute,
      minimum: 100,
      maximum: 200,
      referenceWordCount: null,
      comparator: byUrl,
      pinnedBookUrl: 'https://x/cur',
    );
    expect(result.first.bookUrl, 'https://x/cur');
    expect(result.map((b) => b.name), ['cur', 'b']);
  });

  test('绝对字数区间：未测字数不过滤', () {
    final books = [
      measured('a', wordCount: 50),
      measured('b', wordCount: 150),
      book('c'), // 未测（-1）
      measured('d', wordCount: 500),
    ];
    final result = applyChangeSourceResultOptions(
      books: books,
      filterMode: ChangeSourceFilterMode.absolute,
      minimum: 100,
      maximum: 200,
      referenceWordCount: null,
      comparator: byUrl,
    );
    // b 命中区间；c 未测字数保留；a/d 被剔除
    expect(result.map((b) => b.name), ['b', 'c']);
  });

  test('绝对区间上下限写反时自动交换', () {
    final books = [measured('a', wordCount: 150)];
    final result = applyChangeSourceResultOptions(
      books: books,
      filterMode: ChangeSourceFilterMode.absolute,
      minimum: 200,
      maximum: 100,
      referenceWordCount: null,
      comparator: byUrl,
    );
    expect(result, hasLength(1));
  });

  test('相对区间：按参考字数百分比过滤', () {
    final books = [
      measured('a', wordCount: 50), // 50% 参考：低于 80% 下限
      measured('b', wordCount: 150), // 150% 参考：在 [80%, 200%] 内
      measured('c', wordCount: 500), // 500% 参考：高于 200% 上限
    ];
    final result = applyChangeSourceResultOptions(
      books: books,
      filterMode: ChangeSourceFilterMode.relative,
      minimum: 80,
      maximum: 200,
      referenceWordCount: 100,
      comparator: byUrl,
    );
    // 上游公式：count >= reference*lower && count <= reference*upper
    expect(result.map((b) => b.name), ['b']);
  });

  test('相对区间：参考字数为空/<=0 时退化为不过滤', () {
    final books = [measured('a', wordCount: 9999)];
    for (final reference in [null, 0, -5]) {
      final result = applyChangeSourceResultOptions(
        books: books,
        filterMode: ChangeSourceFilterMode.relative,
        minimum: 80,
        maximum: 120,
        referenceWordCount: reference,
        comparator: byUrl,
      );
      expect(result, hasLength(1));
    }
  });

  test('过滤关闭时只看排序', () {
    final books = [
      measured('b', wordCount: 10),
      measured('a', wordCount: 9999),
    ];
    final result = applyChangeSourceResultOptions(
      books: books,
      filterMode: ChangeSourceFilterMode.off,
      minimum: 0,
      maximum: 0,
      referenceWordCount: null,
      comparator: byUrl,
    );
    expect(result.map((b) => b.name), ['a', 'b']);
  });

  group('responseTimeComparator', () {
    test('双测量完成的排在未测之前', () {
      final books = [
        book('a', respondTime: 300),
        measured('b', wordCount: 100, respondTime: 300),
      ];
      final sorted = [...books]..sort(responseTimeComparator(byUrl));
      expect(sorted.first.name, 'b');
    });

    test('都已测响应按耗时升序', () {
      final books = [
        measured('slow', wordCount: 100, respondTime: 900),
        measured('fast', wordCount: 100, respondTime: 100),
      ];
      final sorted = [...books]..sort(responseTimeComparator(byUrl));
      expect(sorted.map((b) => b.name), ['fast', 'slow']);
    });

    test('响应时间相同走 fallback', () {
      final books = [
        measured('b', wordCount: 100, respondTime: 100),
        measured('a', wordCount: 100, respondTime: 100),
      ];
      final sorted = [...books]..sort(responseTimeComparator(byUrl));
      expect(sorted.map((b) => b.name), ['a', 'b']);
    });
  });

  group('measuredFirstComparator', () {
    test('双测量完成的在前，其余走 fallback', () {
      final books = [
        book('x', wordCount: 10),
        measured('y', wordCount: 10, respondTime: 0),
        measured('z', wordCount: 20, respondTime: 0),
      ];
      final sorted = [...books]..sort(measuredFirstComparator(byUrl));
      expect(sorted.map((b) => b.name), ['y', 'z', 'x']);
    });
  });
}
