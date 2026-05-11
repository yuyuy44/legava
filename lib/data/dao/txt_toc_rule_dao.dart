import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/txt_toc_rule.dart';

/// TXT目录规则数据访问对象 - 对应原 Android 项目的 TxtTocRuleDao.kt
class TxtTocRuleDao {
  static final TxtTocRuleDao instance = TxtTocRuleDao._();
  TxtTocRuleDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  // ==================== 查询方法 ====================

  /// 获取所有规则（按序号排序）
  Future<List<TxtTocRule>> get all async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'txtTocRules',
      orderBy: 'serialNumber',
    );
    return maps.map((map) => TxtTocRule.fromJson(map)).toList();
  }

  /// 获取所有规则（Flow版本）
  Future<List<TxtTocRule>> observeAll() async {
    return all;
  }

  /// 获取已启用的规则
  Future<List<TxtTocRule>> get enabled async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'txtTocRules',
      where: 'enable = 1',
      orderBy: 'serialNumber',
    );
    return maps.map((map) => TxtTocRule.fromJson(map)).toList();
  }

  /// 获取已禁用的规则
  Future<List<TxtTocRule>> get disabled async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'txtTocRules',
      where: 'enable != 1',
      orderBy: 'serialNumber',
    );
    return maps.map((map) => TxtTocRule.fromJson(map)).toList();
  }

  /// 获取规则总数
  Future<int> get count async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT COUNT(*) FROM txtTocRules');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 根据 ID 获取规则
  Future<TxtTocRule?> get(int id) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'txtTocRules',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return TxtTocRule.fromJson(maps.first);
  }

  /// 获取最小序号
  Future<int> get minOrder async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT IFNULL(MIN(serialNumber), 0) FROM txtTocRules');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 获取最大序号
  Future<int> get maxOrder async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT IFNULL(MAX(serialNumber), 0) FROM txtTocRules');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ==================== CRUD 操作 ====================

  /// 插入规则（冲突时替换）
  Future<void> insert(TxtTocRule rule) async {
    final db = await _dbHelper.database;
    await db.insert(
      'txtTocRules',
      rule.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入规则
  Future<void> insertBatch(List<TxtTocRule> rules) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final rule in rules) {
      batch.insert(
        'txtTocRules',
        rule.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新规则（冲突时替换）
  Future<void> update(TxtTocRule rule) async {
    final db = await _dbHelper.database;
    await db.update(
      'txtTocRules',
      rule.toJson(),
      where: 'id = ?',
      whereArgs: [rule.id],
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量更新规则
  Future<void> updateBatch(List<TxtTocRule> rules) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final rule in rules) {
      batch.update(
        'txtTocRules',
        rule.toJson(),
        where: 'id = ?',
        whereArgs: [rule.id],
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除规则
  Future<void> delete(TxtTocRule rule) async {
    final db = await _dbHelper.database;
    await db.delete(
      'txtTocRules',
      where: 'id = ?',
      whereArgs: [rule.id],
    );
  }

  /// 批量删除规则
  Future<void> deleteBatch(List<TxtTocRule> rules) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final rule in rules) {
      batch.delete(
        'txtTocRules',
        where: 'id = ?',
        whereArgs: [rule.id],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除默认规则（ID < 0 的）
  Future<void> deleteDefault() async {
    final db = await _dbHelper.database;
    await db.delete(
      'txtTocRules',
      where: 'id < 0',
    );
  }
}
