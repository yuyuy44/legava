// 书架阅读进度条回归：公式必须与上游 Book.readProgress() 一致
//
// 上游：未读判定看 durChapterIndex==0 && durChapterPos==0；
// 分母用 simulatedTotalChapterNum()（阅读模拟时是已解锁章数，不是总章数）。
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/main/bookshelf/bookshelf_read_progress.dart';
import 'package:legava/ui/main/bookshelf/style1/books/base_books_adapter.dart';

BookItem item({
  required int index,
  int pos = 0,
  required int total,
  int simulated = 0,
}) {
  return BookItem(
    bookUrl: 'test',
    name: 'test',
    author: '',
    durChapterIndex: index,
    durChapterPos: pos,
    totalChapterNum: total,
    simulatedTotalChapterNum: simulated,
  );
}

void main() {
  test('完全未读不显示进度条', () {
    expect(BookshelfReadProgress.progressFraction(
      item(index: 0, pos: 0, total: 10),
    ), isNull);
  });

  test('第一章内读过（durChapterPos>0）也显示进度条', () {
    expect(BookshelfReadProgress.progressFraction(
      item(index: 0, pos: 100, total: 10),
    ), 0.0);
  });

  test('进度按 (章节序号 / 章数-1) 计算', () {
    expect(BookshelfReadProgress.progressFraction(
      item(index: 5, total: 11),
    ), closeTo(0.5, 0.001));
  });

  test('单章书直接满格', () {
    expect(BookshelfReadProgress.progressFraction(
      item(index: 0, pos: 1, total: 1),
    ), 1.0);
  });

  test('阅读模拟时分母用已解锁章数而非总章数', () {
    // 解锁到第 5 章（章数=6），读到第 3 章 → 3/5 = 0.6
    expect(BookshelfReadProgress.progressFraction(
      item(index: 3, total: 100, simulated: 6),
    ), closeTo(0.6, 0.001));
  });

  test('模拟章数未填时退回真实章数（兼容旧构造点）', () {
    expect(BookshelfReadProgress.progressFraction(
      item(index: 3, total: 6),
    ), closeTo(0.6, 0.001));
  });
}
