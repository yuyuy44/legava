import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/rss_article.dart';

/// RSS文章数据访问对象 - 对应原 Android 项目的 RssArticleDao.kt
class RssArticleDao {
  static final RssArticleDao instance = RssArticleDao._();
  RssArticleDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  // ==================== 查询方法 ====================

  /// 根据 origin 和 link 获取文章
  Future<RssArticle?> get(String origin, String link) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssArticles',
      where: 'origin = ? AND link = ?',
      whereArgs: [origin, link],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return RssArticle.fromJson(maps.first);
  }

  /// 根据 origin 和 sort 获取文章列表（按 order 降序）
  /// 
  /// 注意：这个查询会 LEFT JOIN rssReadRecords 表来获取阅读状态
  Future<List<RssArticle>> flowByOriginSort(String origin, String sort) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT t1.link, t1.sort, t1.origin, t1.order, t1.title, t1.content,
             t1.description, t1.image, t1.group, t1.pubDate, t1.variable,
             COALESCE(t2.read, 0) as read
      FROM rssArticles AS t1
      LEFT JOIN rssReadRecords AS t2 ON t1.link = t2.record
      WHERE t1.origin = ? AND t1.sort = ?
      ORDER BY t1.order DESC
    ''', [origin, sort]);
    
    return maps.map((map) {
      // 处理 read 字段（从 JOIN 结果中）
      final articleMap = Map<String, dynamic>.from(map);
      articleMap['read'] = (articleMap['read'] as int? ?? 0) == 1;
      return RssArticle.fromJson(articleMap);
    }).toList();
  }

  // ==================== 插入方法 ====================

  /// 插入文章（冲突时替换）
  Future<void> insert(RssArticle rssArticle) async {
    final db = await _dbHelper.database;
    await db.insert(
      'rssArticles',
      rssArticle.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入文章（冲突时替换）
  Future<void> insertBatch(List<RssArticle> rssArticles) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final article in rssArticles) {
      batch.insert(
        'rssArticles',
        article.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 追加文章（冲突时忽略）
  Future<void> append(RssArticle rssArticle) async {
    final db = await _dbHelper.database;
    await db.insert(
      'rssArticles',
      rssArticle.toJson(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// 批量追加文章（冲突时忽略）
  Future<void> appendBatch(List<RssArticle> rssArticles) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final article in rssArticles) {
      batch.insert(
        'rssArticles',
        article.toJson(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  // ==================== 清理方法 ====================

  /// 清理旧文章（删除 order 小于指定值的文章）
  Future<void> clearOld(String origin, String sort, int order) async {
    final db = await _dbHelper.database;
    await db.delete(
      'rssArticles',
      where: 'origin = ? AND sort = ? AND `order` < ?',
      whereArgs: [origin, sort, order],
    );
  }

  // ==================== 更新方法 ====================

  /// 更新文章
  Future<void> update(RssArticle rssArticle) async {
    final db = await _dbHelper.database;
    await db.update(
      'rssArticles',
      rssArticle.toJson(),
      where: 'origin = ? AND link = ?',
      whereArgs: [rssArticle.origin, rssArticle.link],
    );
  }

  /// 批量更新文章
  Future<void> updateBatch(List<RssArticle> rssArticles) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final article in rssArticles) {
      batch.update(
        'rssArticles',
        article.toJson(),
        where: 'origin = ? AND link = ?',
        whereArgs: [article.origin, article.link],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新 origin（批量更新某个源的所有文章）
  Future<void> updateOrigin(String origin, String oldOrigin) async {
    final db = await _dbHelper.database;
    await db.update(
      'rssArticles',
      {'origin': origin},
      where: 'origin = ?',
      whereArgs: [oldOrigin],
    );
  }

  // ==================== 删除方法 ====================

  /// 删除指定源的所有文章
  Future<void> delete(String origin) async {
    final db = await _dbHelper.database;
    await db.delete(
      'rssArticles',
      where: 'origin = ?',
      whereArgs: [origin],
    );
  }

  /// 删除单篇文章
  Future<void> deleteArticle(String origin, String link) async {
    final db = await _dbHelper.database;
    await db.delete(
      'rssArticles',
      where: 'origin = ? AND link = ?',
      whereArgs: [origin, link],
    );
  }
}
