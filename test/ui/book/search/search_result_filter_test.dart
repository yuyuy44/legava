import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/ui/book/search/search_result_filter.dart';

/// 对应上游 SearchActivityTest 的 filterSearchResults：
/// 一行一词、去空去重、命中书名/作者/分类（忽略大小写）即剔除。
void main() {
  SearchBook book(
    String name, {
    String author = '',
    String? kind,
  }) => SearchBook(
    name: name,
    author: author,
    bookUrl: 'https://x/$name',
    kind: kind,
  );

  test('空过滤词原样返回', () {
    final books = [book('甲'), book('乙')];
    expect(filterSearchResults(books, ''), same(books));
    expect(filterSearchResults(books, '   \n  '), same(books));
  });

  test('命中书名即剔除（忽略大小写）', () {
    final books = [book('ABC小说'), book('别的')];
    final result = filterSearchResults(books, 'abc');
    expect(result.map((b) => b.name), ['别的']);
  });

  test('命中作者即剔除', () {
    final books = [book('甲', author: '鲁迅'), book('乙', author: '张爱玲')];
    final result = filterSearchResults(books, '张爱玲');
    expect(result.map((b) => b.name), ['甲']);
  });

  test('命中分类即剔除', () {
    final books = [book('甲', kind: '玄幻'), book('乙', kind: '都市')];
    final result = filterSearchResults(books, '玄幻');
    expect(result.map((b) => b.name), ['乙']);
  });

  test('多行多词按「任一命中」剔除', () {
    final books = [
      book('甲'),
      book('乙', author: '鲁迅'),
      book('丙', kind: '都市'),
      book('丁'),
    ];
    final result = filterSearchResults(books, '甲\n鲁迅');
    expect(result.map((b) => b.name), ['丙', '丁']);
  });

  test('忽略空行与重复词', () {
    final books = [book('甲'), book('乙')];
    final result = filterSearchResults(books, '甲\n\n甲\n  \n甲');
    expect(result.map((b) => b.name), ['乙']);
  });

  test('kind 为 null 时不炸', () {
    final books = [book('甲'), book('乙', kind: null)];
    final result = filterSearchResults(books, '玄幻');
    expect(result, hasLength(2));
  });
}
