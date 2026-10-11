import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_highlight.dart';
import 'package:legava/ui/book/toc/highlight_fragment.dart';

void main() {
  BookHighlight hl({
    int time = 0,
    int chapterIndex = 0,
    int chapterPos = 0,
    String bookText = '',
  }) =>
      BookHighlight(
        time: time,
        chapterIndex: chapterIndex,
        chapterPos: chapterPos,
        bookText: bookText,
      );

  test('按章节序号排序', () {
    final list = [
      hl(time: 1, chapterIndex: 2),
      hl(time: 2, chapterIndex: 0),
      hl(time: 3, chapterIndex: 1),
    ];
    final sorted = sortHighlightsForToc(list);
    expect(sorted.map((e) => e.chapterIndex).toList(), [0, 1, 2]);
  });

  test('同章节按正文位置排序', () {
    final list = [
      hl(time: 1, chapterPos: 30),
      hl(time: 2, chapterPos: 10),
      hl(time: 3, chapterPos: 20),
    ];
    final sorted = sortHighlightsForToc(list);
    expect(sorted.map((e) => e.chapterPos).toList(), [10, 20, 30]);
  });

  test('章节与位置都相同时按创建时间排序', () {
    final list = [
      hl(time: 3, chapterPos: 5),
      hl(time: 1, chapterPos: 5),
      hl(time: 2, chapterPos: 5),
    ];
    final sorted = sortHighlightsForToc(list);
    expect(sorted.map((e) => e.time).toList(), [1, 2, 3]);
  });

  test('不修改原列表', () {
    final list = [hl(time: 2, chapterIndex: 1), hl(time: 1, chapterIndex: 0)];
    sortHighlightsForToc(list);
    expect(list.first.chapterIndex, 1, reason: '排序应返回新列表');
  });

  test('空列表不报错', () {
    expect(sortHighlightsForToc(const []), isEmpty);
  });
}
