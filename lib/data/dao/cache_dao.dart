import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/cache.dart';

/// 缓存数据访问对象 - 对应原 Android 项目的 CacheDao.kt
class CacheDao {
  static final CacheDao instance = CacheDao._();
  CacheDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 获取缓存
  Future<Cache?> get(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'caches',
      where: '`key` = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Cache.fromJson(maps.first);
  }

  /// 获取未过期的缓存值
  Future<String?> getUnexpired(String key) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final List<Map<String, dynamic>> maps = await db.query(
      'caches',
      columns: ['value'],
      where: '`key` = ? AND (deadline = 0 OR deadline > ?)',
      whereArgs: [key, now],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return maps.first['value'] as String?;
  }

  /// 插入缓存
  Future<void> insert(Cache cache) async {
    final db = await _dbHelper.database;
    await db.insert(
      'caches',
      cache.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入缓存
  Future<void> insertAll(List<Cache> caches) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final cache in caches) {
      batch.insert(
        'caches',
        cache.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除缓存
  Future<void> delete(String key) async {
    final db = await _dbHelper.database;
    await db.delete('caches', where: '`key` = ?', whereArgs: [key]);
  }

  /// 删除书源相关变量
  Future<void> deleteSourceVariables(String key) async {
    final db = await _dbHelper.database;
    await db.delete(
      'caches',
      where:
          "`key` LIKE 'v_' || ? || '_%' OR `key` = 'userInfo_' || ? OR `key` = 'loginHeader_' || ? OR `key` = 'sourceVariable_' || ?",
      whereArgs: [key, key, key, key],
    );
  }

  /// 清理过期缓存（对应原项目 Line 85-93）
  Future<void> clearExpired() async {
    final db = await _dbHelper.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.delete(
      'caches',
      where: 'deadline > 0 AND deadline < ?',
      whereArgs: [now],
    );
  }

  /// 清除过期缓存（对应原项目 CacheDao.clearDeadline(now) Line 32-33）
  ///
  /// **参数**：
  /// - `now`: 当前时间戳（毫秒）
  ///
  /// **SQL**：`delete from caches where deadline > 0 and deadline < :now`
  Future<void> clearDeadline(int now) async {
    final db = await _dbHelper.database;
    await db.delete(
      'caches',
      where: 'deadline > 0 AND deadline < ?',
      whereArgs: [now],
    );
  }
}
