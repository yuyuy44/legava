import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/rss_star.dart';

/// RSS收藏数据访问对象 - 对应原 Android 项目的 RssStarDao.kt
class RssStarDao {
  static final RssStarDao instance = RssStarDao._();
  RssStarDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  // ==================== 查询方法 ====================

  /// 获取所有收藏（按收藏时间降序）
  Future<List<RssStar>> get all async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssStars',
      orderBy: 'starTime DESC',
    );
    return maps.map((map) => RssStar.fromJson(map)).toList();
  }

  /// 获取所有收藏（Flow版本）
  Future<List<RssStar>> liveAll() async {
    return all;
  }

  /// 获取分组列表
  Future<List<String>> flowGroups() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT `group` FROM rssStars
      GROUP BY `group`
      ORDER BY `group`
    ''');
    return maps
        .map((map) => map['group'] as String?)
        .where((group) => group != null && group.isNotEmpty)
        .cast<String>()
        .toList();
  }

  /// 根据分组获取收藏
  Future<List<RssStar>> flowByGroup(String group) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssStars',
      where: '`group` = ?',
      whereArgs: [group],
      orderBy: 'starTime DESC',
    );
    return maps.map((map) => RssStar.fromJson(map)).toList();
  }

  /// 根据 origin 和 link 获取收藏
  Future<RssStar?> get(String origin, String link) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssStars',
      where: 'origin = ? AND link = ?',
      whereArgs: [origin, link],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return RssStar.fromJson(maps.first);
  }

  // ==================== 插入/更新方法 ====================

  /// 插入收藏（冲突时替换）
  Future<void> insert(RssStar rssStar) async {
    final db = await _dbHelper.database;
    await db.insert(
      'rssStars',
      rssStar.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入收藏
  Future<void> insertBatch(List<RssStar> rssStars) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final star in rssStars) {
      batch.insert(
        'rssStars',
        star.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新收藏
  Future<void> update(RssStar rssStar) async {
    final db = await _dbHelper.database;
    await db.update(
      'rssStars',
      rssStar.toJson(),
      where: 'origin = ? AND link = ?',
      whereArgs: [rssStar.origin, rssStar.link],
    );
  }

  /// 批量更新收藏
  Future<void> updateBatch(List<RssStar> rssStars) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final star in rssStars) {
      batch.update(
        'rssStars',
        star.toJson(),
        where: 'origin = ? AND link = ?',
        whereArgs: [star.origin, star.link],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新 origin
  Future<void> updateOrigin(String origin, String oldOrigin) async {
    final db = await _dbHelper.database;
    await db.update(
      'rssStars',
      {'origin': origin},
      where: 'origin = ?',
      whereArgs: [oldOrigin],
    );
  }

  // ==================== 删除方法 ====================

  /// 删除指定源的所有收藏
  Future<void> delete(String origin) async {
    final db = await _dbHelper.database;
    await db.delete(
      'rssStars',
      where: 'origin = ?',
      whereArgs: [origin],
    );
  }

  /// 删除单个收藏
  Future<void> deleteOne(String origin, String link) async {
    final db = await _dbHelper.database;
    await db.delete(
      'rssStars',
      where: 'origin = ? AND link = ?',
      whereArgs: [origin, link],
    );
  }

  /// 根据分组删除收藏
  Future<void> deleteByGroup(String group) async {
    final db = await _dbHelper.database;
    await db.delete(
      'rssStars',
      where: '`group` = ?',
      whereArgs: [group],
    );
  }

  /// 删除所有收藏
  Future<void> deleteAll() async {
    final db = await _dbHelper.database;
    await db.delete('rssStars');
  }
}
