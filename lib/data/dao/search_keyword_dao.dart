/// SearchKeywordDao - 使用 Drift ORM 实现
///
/// 对应原项目的 SearchKeywordDao.kt
library;

import 'dart:async';
import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/search_keyword.dart' as sk;

part 'search_keyword_dao.g.dart';

/// SearchKeywordDao 使用 Drift 实现
@DriftAccessor(tables: [SearchKeywords])
class SearchKeywordDao extends DatabaseAccessor<AppDatabase>
    with _$SearchKeywordDaoMixin {
  SearchKeywordDao(super.db);

  // ==================== 查询方法 ====================

  /// 获取所有搜索关键词（对应原项目 val all）
  ///
  /// 对应原项目 SearchKeywordDao.kt Line 12:
  /// @get:Query("SELECT * FROM search_keywords")
  /// val all: List< SearchKeyword >
  Future<List<sk.SearchKeyword>> get all async {
    // 对应原项目 SearchKeywordDao.kt Line 11-12
    // SELECT * FROM search_keywords
    final rows = await select(searchKeywords).get();
    return rows.map((row) => _mapToSearchKeyword(row)).toList();
  }

  /// 流式获取搜索关键词（按使用次数降序）（对应原项目 flowByUsage）
  Stream<List<sk.SearchKeyword>> flowByUsage() {
    // 对应原项目 SearchKeywordDao.kt Line 14-15
    // SELECT * FROM search_keywords ORDER BY usage DESC
    return (select(searchKeywords)
          ..orderBy([(t) => OrderingTerm.desc(t.usage)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToSearchKeyword(row)).toList());
  }

  /// 流式获取搜索关键词（按最后使用时间降序）（对应原项目 flowByTime）
  Stream<List<sk.SearchKeyword>> flowByTime() {
    // 对应原项目 SearchKeywordDao.kt Line 17-18
    // SELECT * FROM search_keywords ORDER BY lastUseTime DESC
    return (select(searchKeywords)
          ..orderBy([(t) => OrderingTerm.desc(t.lastUseTime)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToSearchKeyword(row)).toList());
  }

  /// 流式搜索关键词（按使用次数降序）（对应原项目 flowSearch）
  Stream<List<sk.SearchKeyword>> flowSearch(String key) {
    // 对应原项目 SearchKeywordDao.kt Line 20-21
    // SELECT * FROM search_keywords where word like '%'||:key||'%' ORDER BY usage DESC
    return (select(searchKeywords)
          ..where((t) => t.word.like('%$key%'))
          ..orderBy([(t) => OrderingTerm.desc(t.usage)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToSearchKeyword(row)).toList());
  }

  /// 根据关键词获取搜索记录（对应原项目 get）
  Future<sk.SearchKeyword?> get(String key) async {
    // 对应原项目 SearchKeywordDao.kt Line 23-24
    // select * from search_keywords where word = :key
    final row = await (select(
      searchKeywords,
    )..where((t) => t.word.equals(key))).getSingleOrNull();

    if (row == null) {
      return null;
    }

    return _mapToSearchKeyword(row);
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入搜索关键词（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入，冲突时替换：
  /// - 单个插入：insertKeyword(keyword: keyword1)
  /// - 批量插入：insertKeyword(keywordList: [keyword1, keyword2])
  /// - 同时传入：insertKeyword(keyword: k1, keywordList: [k2, k3]) - 都执行
  Future<void> insertKeyword({
    sk.SearchKeyword? keyword,
    List<sk.SearchKeyword>? keywordList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg + REPLACE）
    await transaction(() async {
      if (keyword != null) {
        await into(
          searchKeywords,
        ).insert(_searchKeywordToCompanion(keyword), mode: InsertMode.replace);
      }

      if (keywordList != null && keywordList.isNotEmpty) {
        await batch((b) {
          b.insertAll(
            searchKeywords,
            keywordList.map((item) => _searchKeywordToCompanion(item)).toList(),
            mode: InsertMode.replace,
          );
        });
      }
    });
  }

  /// 更新搜索关键词（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateKeyword(keyword: keyword1)
  /// - 批量更新：updateKeyword(keywordList: [keyword1, keyword2])
  /// - 同时传入：updateKeyword(keyword: k1, keywordList: [k2, k3]) - 都执行
  Future<void> updateKeyword({
    sk.SearchKeyword? keyword,
    List<sk.SearchKeyword>? keywordList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (keyword != null) {
        await update(
          searchKeywords,
        ).replace(_searchKeywordToCompanion(keyword));
      }

      if (keywordList != null && keywordList.isNotEmpty) {
        await batch((b) {
          for (final item in keywordList) {
            b.replace(searchKeywords, _searchKeywordToCompanion(item));
          }
        });
      }
    });
  }

  /// 删除搜索关键词（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteKeyword(keyword: keyword1)
  /// - 批量删除：deleteKeyword(keywordList: [keyword1, keyword2])
  /// - 同时传入：deleteKeyword(keyword: k1, keywordList: [k2, k3]) - 都执行
  Future<void> deleteKeyword({
    sk.SearchKeyword? keyword,
    List<sk.SearchKeyword>? keywordList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (keyword != null) {
        await (delete(
          searchKeywords,
        )..where((t) => t.word.equals(keyword.word))).go();
      }

      if (keywordList != null && keywordList.isNotEmpty) {
        await batch((b) {
          for (final item in keywordList) {
            b.delete(searchKeywords, _searchKeywordToCompanion(item));
          }
        });
      }
    });
  }

  /// 删除所有搜索关键词（对应原项目 deleteAll）
  Future<void> deleteAll() async {
    // 对应原项目 SearchKeywordDao.kt Line 35-36
    // DELETE FROM search_keywords
    await delete(searchKeywords).go();
  }

  /// 根据关键词文字删除（对应原项目 delete(searchKeyword) 简化调用）
  Future<void> deleteByWord(String word) async {
    await (delete(searchKeywords)..where((t) => t.word.equals(word))).go();
  }

  // ==================== 辅助方法 ====================

  /// 将 Drift 行数据映射到 SearchKeyword 实体
  sk.SearchKeyword _mapToSearchKeyword(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final word = row.word;
    final usage = row.usage;
    final lastUseTime = row.lastUseTime;

    return sk.SearchKeyword(
      word: word is String ? word : '',
      usage: usage is int ? usage : 1,
      lastUseTime: lastUseTime is int
          ? lastUseTime
          : DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// 将 SearchKeyword 实体转换为 Drift Companion
  SearchKeywordsCompanion _searchKeywordToCompanion(sk.SearchKeyword keyword) {
    return SearchKeywordsCompanion(
      word: Value(keyword.word),
      usage: Value(keyword.usage),
      lastUseTime: Value(keyword.lastUseTime),
    );
  }
}
