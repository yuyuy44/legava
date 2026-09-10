/// RSS 文章仓储 - 封装 RssArticle 聚合的数据访问
library;

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/dao/rss_article_dao.dart';
import 'package:legava_flutter/data/entities/rss_article.dart';

/// RSS 文章仓储
class RssArticleRepository {
  RssArticleRepository({RssArticleDao? dao})
    : _dao = dao ?? appDb.rssArticleDao;

  final RssArticleDao _dao;

  // ==================== 查询 ====================

  /// 按 源 + 链接 查询
  Future<RssArticle?> find(String origin, String link) =>
      _dao.get(origin, link);

  /// 订阅指定源与分类下的文章
  Stream<List<RssArticle>> watchByOriginSort(String origin, String sort) =>
      _dao.flowByOriginSort(origin, sort);

  // ==================== 写入 ====================

  /// 新增（覆盖式，支持单个 / 批量）
  Future<void> insert({RssArticle? article, List<RssArticle>? articleList}) =>
      _dao.insertRssArticle(article: article, articleList: articleList);

  /// 追加（支持单个 / 批量）
  Future<void> append({RssArticle? article, List<RssArticle>? articleList}) =>
      _dao.appendRssArticle(article: article, articleList: articleList);

  /// 更新（支持单个 / 批量）
  Future<void> update({RssArticle? article, List<RssArticle>? articleList}) =>
      _dao.updateRssArticle(article: article, articleList: articleList);

  /// 清理某分类下早于指定序号的旧文章
  Future<void> clearOld(String origin, String sort, int order) =>
      _dao.clearOld(origin, sort, order);

  /// 迁移书源地址
  Future<void> updateOrigin(String origin, String oldOrigin) =>
      _dao.updateOrigin(origin, oldOrigin);

  /// 按书源删除
  Future<void> removeByOrigin(String origin) => _dao.deleteByOrigin(origin);
}
