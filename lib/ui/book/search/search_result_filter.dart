/// 搜索结果屏蔽词过滤
///
/// 对应原项目 ui/book/search/SearchActivity.kt 的
/// `internal fun filterSearchResults(books, rawWords)`。
///
/// 单独成库（而不是塞进 activity 的 part 文件）是为了可单测：这条规则
/// 决定「哪些书能被看到」，写错（比如误用 || ）会让过滤形同虚设。
library;

import 'package:legava/data/entities/search_book.dart';

/// 按屏蔽词过滤搜索结果
///
/// 规则与上游一致：
/// - 一行一个词，去掉空行，去重；
/// - 命中**书名 / 作者 / 分类**任意一个（忽略大小写）即整条剔除；
/// - 过滤词为空时原样返回（同一个 List 实例，避免无意义重建）。
List<SearchBook> filterSearchResults(
  List<SearchBook> books,
  String rawWords,
) {
  if (rawWords.trim().isEmpty) return books;
  final words = rawWords
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toSet()
      .toList();
  if (words.isEmpty) return books;
  final lowerWords = words.map((w) => w.toLowerCase()).toList();
  return books.where((book) {
    final name = book.name.toLowerCase();
    final author = book.author.toLowerCase();
    final kind = book.kind?.toLowerCase();
    return !lowerWords.any(
      (word) =>
          name.contains(word) ||
          author.contains(word) ||
          (kind != null && kind.contains(word)),
    );
  }).toList();
}
