/// RssArticleDao - 使用 Drift ORM 实现
///
/// 对应原项目的 RssArticleDao.kt
library;

import 'dart:async';
import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/rss_article.dart' as ra;

part 'rss_article_dao.g.dart';

/// RssArticleDao 使用 Drift 实现
@DriftAccessor(tables: [RssArticles, RssReadRecords])
class RssArticleDao extends DatabaseAccessor<AppDatabase>
    with _$RssArticleDaoMixin {
  RssArticleDao(super.db);

  // ==================== 查询方法 ====================

  /// 根据 origin 和 link 获取 RSS 文章（对应原项目 get）
  Future<ra.RssArticle?> get(String origin, String link) async {
    // 对应原项目 RssArticleDao.kt Line 10-11
    // select * from rssArticles where origin = :origin and link = :link
    final row =
        await (select(rssArticles)
              ..where((t) => t.origin.equals(origin) & t.link.equals(link)))
            .getSingleOrNull();

    if (row == null) {
      return null;
    }

    return _mapToRssArticle(row);
  }

  /// 流式获取指定源和分类的 RSS 文章（对应原项目 flowByOriginSort）
  Stream<List<ra.RssArticle>> flowByOriginSort(String origin, String sort) {
    // 对应原项目 RssArticleDao.kt Line 13-20
    // select t1.link, t1.sort, t1.origin, t1.`order`, t1.title, t1.content,
    //        t1.description, t1.image, t1.`group`, t1.pubDate, t1.variable,
    //        ifNull(t2.read, 0) as read
    // from rssArticles as t1 left join rssReadRecords as t2
    // on t1.link = t2.record
    // where origin = :origin and sort = :sort
    // order by `order` desc
    final query = customSelect(
      '''
      SELECT t1.link, t1.sort, t1.origin, t1."order", t1.title, t1.content,
             t1.description, t1.image, t1."group", t1.pubDate, t1.variable,
             COALESCE(t2.read, 0) as read
      FROM rssArticles as t1
      LEFT JOIN rssReadRecords as t2 ON t1.link = t2.record
      WHERE t1.origin = ? AND t1.sort = ?
      ORDER BY t1."order" DESC
      ''',
      variables: [Variable.withString(origin), Variable.withString(sort)],
      readsFrom: {rssArticles, rssReadRecords},
    );

    return query.watch().map((rows) {
      return rows.map((row) {
        return ra.RssArticle(
          origin: row.data['origin'] as String? ?? '',
          sort: row.data['sort'] as String? ?? '',
          title: row.data['title'] as String? ?? '',
          order: row.data['order'] as int? ?? 0,
          link: row.data['link'] as String? ?? '',
          pubDate: row.data['pubDate'] as String?,
          description: row.data['description'] as String?,
          content: row.data['content'] as String?,
          image: row.data['image'] as String?,
          group: row.data['group'] as String? ?? '默认分组',
          read: (row.data['read'] as int? ?? 0) == 1,
          variable: row.data['variable'] as String?,
        );
      }).toList();
    });
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入 RSS 文章（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入，冲突时替换：
  /// - 单个插入：insertRssArticle(article: article1)
  /// - 批量插入：insertRssArticle(articleList: [article1, article2])
  /// - 同时传入：insertRssArticle(article: a1, articleList: [a2, a3]) - 都执行
  Future<void> insertRssArticle({
    ra.RssArticle? article,
    List<ra.RssArticle>? articleList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg + REPLACE）
    await transaction(() async {
      if (article != null) {
        await into(rssArticles).insert(
          _rssArticleToCompanion(article),
          mode: InsertMode.insertOrReplace,
        );
      }

      if (articleList != null && articleList.isNotEmpty) {
        for (final item in articleList) {
          await into(rssArticles).insert(
            _rssArticleToCompanion(item),
            mode: InsertMode.insertOrReplace,
          );
        }
      }
    });
  }

  /// 追加 RSS 文章（对应原项目 append）
  ///
  /// 支持单个追加和批量追加，冲突时忽略：
  /// - 单个追加：appendRssArticle(article: article1)
  /// - 批量追加：appendRssArticle(articleList: [article1, article2])
  /// - 同时传入：appendRssArticle(article: a1, articleList: [a2, a3]) - 都执行
  Future<void> appendRssArticle({
    ra.RssArticle? article,
    List<ra.RssArticle>? articleList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg + IGNORE）
    await transaction(() async {
      if (article != null) {
        await into(rssArticles).insert(
          _rssArticleToCompanion(article),
          mode: InsertMode.insertOrIgnore,
        );
      }

      if (articleList != null && articleList.isNotEmpty) {
        for (final item in articleList) {
          await into(rssArticles).insert(
            _rssArticleToCompanion(item),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }
    });
  }

  /// 清除旧文章（对应原项目 clearOld）
  Future<void> clearOld(String origin, String sort, int order) async {
    // 对应原项目 RssArticleDao.kt Line 28-29
    // delete from rssArticles where origin = :origin and sort = :sort and `order` < :order
    await (delete(rssArticles)..where(
          (t) =>
              t.origin.equals(origin) &
              t.sort.equals(sort) &
              t.order.isSmallerThanValue(order),
        ))
        .go();
  }

  /// 更新 RSS 文章（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateRssArticle(article: article1)
  /// - 批量更新：updateRssArticle(articleList: [article1, article2])
  /// - 同时传入：updateRssArticle(article: a1, articleList: [a2, a3]) - 都执行
  Future<void> updateRssArticle({
    ra.RssArticle? article,
    List<ra.RssArticle>? articleList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (article != null) {
        await update(rssArticles).write(_rssArticleToCompanion(article));
      }

      if (articleList != null && articleList.isNotEmpty) {
        for (final item in articleList) {
          await update(rssArticles).write(_rssArticleToCompanion(item));
        }
      }
    });
  }

  /// 更新源的 origin（对应原项目 updateOrigin）
  Future<void> updateOrigin(String origin, String oldOrigin) async {
    // 对应原项目 RssArticleDao.kt Line 34-35
    // update rssArticles set origin = :origin where origin = :oldOrigin
    await (update(rssArticles)..where((t) => t.origin.equals(oldOrigin))).write(
      RssArticlesCompanion(origin: Value(origin)),
    );
  }

  /// 删除指定源的所有文章（对应原项目 delete）
  Future<void> deleteByOrigin(String origin) async {
    // 对应原项目 RssArticleDao.kt Line 37-38
    // delete from rssArticles where origin = :origin
    await (delete(rssArticles)..where((t) => t.origin.equals(origin))).go();
  }

  /// 批量插入 RSS 文章（对应原项目 insert）
  ///
  /// 对应原项目 RssArticleDao.kt Line 23:
  /// fun insert(vararg rssArticle: RssArticle)
  Future<void> insertBatch(List<ra.RssArticle> articles) async {
    if (articles.isEmpty) return;
    
    await transaction(() async {
      for (final article in articles) {
        await into(rssArticles).insert(
          RssArticlesCompanion.insert(
            origin: article.origin,
            sort: article.sort,
            title: article.title,
            order: article.order,
            link: Value(article.link),
            pubDate: Value(article.pubDate),
            description: Value(article.description),
            content: Value(article.content),
            image: Value(article.image),
            group: Value(article.group),
            variable: Value(article.variable),
          ),
          mode: InsertMode.replace,
        );
      }
    });
  }

  /// 批量追加 RSS 文章（对应原项目 append）
  ///
  /// 对应原项目 RssArticleDao.kt Line 26:
  /// fun append(vararg rssArticle: RssArticle)
  Future<void> appendBatch(List<ra.RssArticle> articles) async {
    if (articles.isEmpty) return;
    
    await transaction(() async {
      for (final article in articles) {
        await into(rssArticles).insert(
          RssArticlesCompanion.insert(
            origin: article.origin,
            sort: article.sort,
            title: article.title,
            order: article.order,
            link: Value(article.link),
            pubDate: Value(article.pubDate),
            description: Value(article.description),
            content: Value(article.content),
            image: Value(article.image),
            group: Value(article.group),
            variable: Value(article.variable),
          ),
          mode: InsertMode.insert, // 不替换，如果存在则忽略
        );
      }
    });
  }

  // ==================== 辅助方法 ====================

  /// 将 Drift 行数据映射到 RssArticle 实体
  ra.RssArticle _mapToRssArticle(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final origin = row.origin;
    final sort = row.sort;
    final title = row.title;
    final order = row.order;
    final link = row.link;
    final pubDate = row.pubDate;
    final description = row.description;
    final content = row.content;
    final image = row.image;
    final group = row.group;
    final read = row.read;
    final variable = row.variable;

    return ra.RssArticle(
      origin: origin is String ? origin : '',
      sort: sort is String ? sort : '',
      title: title is String ? title : '',
      order: order is int ? order : 0,
      link: link is String ? link : '',
      pubDate: pubDate is String ? pubDate : null,
      description: description is String ? description : null,
      content: content is String ? content : null,
      image: image is String ? image : null,
      group: group is String ? group : '默认分组',
      read: read is int ? read == 1 : false,
      variable: variable is String ? variable : null,
    );
  }

  /// 将 RssArticle 实体转换为 Drift Companion
  RssArticlesCompanion _rssArticleToCompanion(ra.RssArticle article) {
    return RssArticlesCompanion(
      origin: Value(article.origin),
      sort: Value(article.sort),
      title: Value(article.title),
      order: Value(article.order),
      link: Value(article.link),
      pubDate: Value(article.pubDate),
      description: Value(article.description),
      content: Value(article.content),
      image: Value(article.image),
      group: Value(article.group),
      read: Value(article.read ? 1 : 0),
      variable: Value(article.variable),
    );
  }
}
