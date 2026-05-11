import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/cookie.dart';

/// Cookie数据访问对象 - 对应原 Android 项目的 CookieDao.kt
class CookieDao {
  static final CookieDao instance = CookieDao._();
  CookieDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 获取Cookie
  Future<Cookie?> get(String url) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'cookies',
      where: 'url = ?',
      whereArgs: [url],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Cookie.fromJson(maps.first);
  }

  /// 获取OkHttp Cookies（URL包含'|'的）
  Future<List<Cookie>> getOkHttpCookies() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'cookies',
      where: 'url LIKE ?',
      whereArgs: ['%|%'],
    );
    return List.generate(maps.length, (i) => Cookie.fromJson(maps[i]));
  }

  /// 插入Cookie
  Future<void> insert(Cookie cookie) async {
    final db = await _dbHelper.database;
    await db.insert(
      'cookies',
      cookie.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入Cookie
  Future<void> insertAll(List<Cookie> cookies) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final cookie in cookies) {
      batch.insert(
        'cookies',
        cookie.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新Cookie
  Future<void> update(Cookie cookie) async {
    final db = await _dbHelper.database;
    await db.update(
      'cookies',
      cookie.toJson(),
      where: 'url = ?',
      whereArgs: [cookie.url],
    );
  }

  /// 删除Cookie
  Future<void> delete(String url) async {
    final db = await _dbHelper.database;
    await db.delete(
      'cookies',
      where: 'url = ?',
      whereArgs: [url],
    );
  }

  /// 删除OkHttp Cookies
  Future<void> deleteOkHttp() async {
    final db = await _dbHelper.database;
    await db.delete(
      'cookies',
      where: 'url LIKE ?',
      whereArgs: ['%|%'],
    );
  }
}
