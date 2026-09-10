/// 搜索结果仓储 - 封装 SearchBook 聚合的数据访问
library;

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/dao/search_book_dao.dart';
import 'package:legava_flutter/data/entities/search_book.dart';

/// 搜索结果仓储
class SearchBookRepository {
  SearchBookRepository({SearchBookDao? dao})
    : _dao = dao ?? appDb.searchBookDao;

  final SearchBookDao _dao;

  // ==================== 查询 ====================

  /// 按 bookUrl 查询
  Future<SearchBook?> findByUrl(String bookUrl) => _dao.getSearchBook(bookUrl);

  /// 按 书名 + 作者 取第一条
  Future<SearchBook?> findFirstByNameAuthor(String name, String author) =>
      _dao.getFirstByNameAuthor(name, author);

  /// 换源：按分组取候选
  Future<List<SearchBook>> changeSourceByGroup(
    String name,
    String author,
    String sourceGroup,
  ) => _dao.changeSourceByGroup(name, author, sourceGroup);

  /// 换源：按关键字 + 分组搜索候选
  Future<List<SearchBook>> changeSourceSearch(
    String name,
    String author,
    String key,
    String sourceGroup,
  ) => _dao.changeSourceSearch(name, author, key, sourceGroup);

  /// 取已启用且有封面的候选
  Future<List<SearchBook>> getEnableHasCover(String name, String author) =>
      _dao.getEnableHasCover(name, author);

  // ==================== 写入 ====================

  /// 新增（支持单个 / 批量）
  Future<void> insert({
    SearchBook? searchBook,
    List<SearchBook>? searchBookList,
  }) => _dao.insertSearchBook(
    searchBook: searchBook,
    searchBookList: searchBookList,
  );

  /// 更新（支持单个 / 批量）
  Future<void> update({
    SearchBook? searchBook,
    List<SearchBook>? searchBookList,
  }) => _dao.updateSearchBook(
    searchBook: searchBook,
    searchBookList: searchBookList,
  );

  /// 删除（支持单个 / 批量）
  Future<void> remove({
    SearchBook? searchBook,
    List<SearchBook>? searchBookList,
  }) => _dao.deleteSearchBook(
    searchBook: searchBook,
    searchBookList: searchBookList,
  );

  /// 清空某本书的搜索结果
  Future<void> clear(String name, String author) => _dao.clear(name, author);

  /// 按书源删除（批量：单条 SQL）
  Future<void> removeByOrigins(List<String> origins) =>
      _dao.deleteByOrigins(origins);

  /// 按书源删除（单个）
  Future<void> removeByOrigin(String origin) => _dao.deleteByOrigin(origin);

  /// 清理过期结果
  Future<void> clearExpired(int time) => _dao.clearExpired(time);
}
