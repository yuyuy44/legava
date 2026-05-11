import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/rule_sub.dart';

/// 规则订阅数据访问对象 - 对应原 Android 项目的 RuleSubDao.kt
class RuleSubDao {
  static final RuleSubDao instance = RuleSubDao._();
  RuleSubDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  // ==================== 查询方法 ====================

  /// 获取所有规则订阅（按自定义排序）
  Future<List<RuleSub>> get all async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'ruleSubs',
      orderBy: 'customOrder',
    );
    return maps.map((map) => RuleSub.fromJson(map)).toList();
  }

  /// 获取所有规则订阅（Flow版本）
  Future<List<RuleSub>> flowAll() async {
    return all;
  }

  /// 获取最大排序号
  Future<int?> get maxOrder async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'ruleSubs',
      columns: ['customOrder'],
      orderBy: 'customOrder',
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return maps.first['customOrder'] as int?;
  }

  /// 根据 URL 查找规则订阅
  Future<RuleSub?> findByUrl(String url) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'ruleSubs',
      where: 'url = ?',
      whereArgs: [url],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return RuleSub.fromJson(maps.first);
  }

  // ==================== CRUD 操作 ====================

  /// 插入规则订阅（冲突时替换）
  Future<void> insert(RuleSub ruleSub) async {
    final db = await _dbHelper.database;
    await db.insert(
      'ruleSubs',
      ruleSub.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入规则订阅
  Future<void> insertBatch(List<RuleSub> ruleSubs) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final ruleSub in ruleSubs) {
      batch.insert(
        'ruleSubs',
        ruleSub.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除规则订阅
  Future<void> delete(RuleSub ruleSub) async {
    final db = await _dbHelper.database;
    await db.delete(
      'ruleSubs',
      where: 'id = ?',
      whereArgs: [ruleSub.id],
    );
  }

  /// 批量删除规则订阅
  Future<void> deleteBatch(List<RuleSub> ruleSubs) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final ruleSub in ruleSubs) {
      batch.delete(
        'ruleSubs',
        where: 'id = ?',
        whereArgs: [ruleSub.id],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新规则订阅
  Future<void> update(RuleSub ruleSub) async {
    final db = await _dbHelper.database;
    await db.update(
      'ruleSubs',
      ruleSub.toJson(),
      where: 'id = ?',
      whereArgs: [ruleSub.id],
    );
  }

  /// 批量更新规则订阅
  Future<void> updateBatch(List<RuleSub> ruleSubs) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final ruleSub in ruleSubs) {
      batch.update(
        'ruleSubs',
        ruleSub.toJson(),
        where: 'id = ?',
        whereArgs: [ruleSub.id],
      );
    }
    await batch.commit(noResult: true);
  }
}
