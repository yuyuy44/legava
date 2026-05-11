import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/server.dart';

/// 服务器配置数据访问对象 - 对应原 Android 项目的 ServerDao.kt
class ServerDao {
  static final ServerDao instance = ServerDao._();
  ServerDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  // ==================== 查询方法 ====================

  /// 获取所有服务器配置（按排序号排序）
  Future<List<Server>> get all async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'servers',
      orderBy: 'sortNumber',
    );
    return maps.map((map) => Server.fromJson(map)).toList();
  }

  /// 获取所有服务器配置（Flow版本）
  Future<List<Server>> observeAll() async {
    return all;
  }

  /// 根据 ID 获取服务器配置
  Future<Server?> get(int id) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'servers',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Server.fromJson(maps.first);
  }

  // ==================== CRUD 操作 ====================

  /// 插入服务器配置（冲突时替换）
  Future<void> insert(Server server) async {
    final db = await _dbHelper.database;
    await db.insert(
      'servers',
      server.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入服务器配置
  Future<void> insertBatch(List<Server> servers) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final server in servers) {
      batch.insert(
        'servers',
        server.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新服务器配置（冲突时替换）
  Future<void> update(Server server) async {
    final db = await _dbHelper.database;
    await db.update(
      'servers',
      server.toJson(),
      where: 'id = ?',
      whereArgs: [server.id],
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量更新服务器配置
  Future<void> updateBatch(List<Server> servers) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final server in servers) {
      batch.update(
        'servers',
        server.toJson(),
        where: 'id = ?',
        whereArgs: [server.id],
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除服务器配置
  Future<void> delete(Server server) async {
    final db = await _dbHelper.database;
    await db.delete(
      'servers',
      where: 'id = ?',
      whereArgs: [server.id],
    );
  }

  /// 根据 ID 删除服务器配置
  Future<void> deleteById(int id) async {
    final db = await _dbHelper.database;
    await db.delete(
      'servers',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// 批量删除服务器配置
  Future<void> deleteBatch(List<Server> servers) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final server in servers) {
      batch.delete(
        'servers',
        where: 'id = ?',
        whereArgs: [server.id],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除默认服务器配置（ID < 0 的）
  Future<void> deleteDefault() async {
    final db = await _dbHelper.database;
    await db.delete(
      'servers',
      where: 'id < 0',
    );
  }
}
