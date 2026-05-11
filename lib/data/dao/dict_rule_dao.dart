import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/dict_rule.dart';

/// 字典规则数据访问对象 - 对应原 Android 项目的 DictRuleDao.kt
class DictRuleDao {
  static final DictRuleDao instance = DictRuleDao._();
  DictRuleDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 获取所有字典规则（按排序号）
  Future<List<DictRule>> getAll() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'dictRules',
      orderBy: 'sort_number',
    );
    return List.generate(maps.length, (i) => DictRule.fromJson(maps[i]));
  }

  /// 获取已启用的字典规则（按排序号）
  Future<List<DictRule>> getEnabled() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'dictRules',
      where: 'enabled = ?',
      whereArgs: [1],
      orderBy: 'sort_number',
    );
    return List.generate(maps.length, (i) => DictRule.fromJson(maps[i]));
  }

  /// 根据名称获取字典规则
  Future<DictRule?> getByName(String name) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'dictRules',
      where: 'name = ?',
      whereArgs: [name],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return DictRule.fromJson(maps.first);
  }

  /// 插入字典规则
  Future<void> insert(DictRule rule) async {
    final db = await _dbHelper.database;
    await db.insert(
      'dictRules',
      rule.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入字典规则
  Future<void> insertAll(List<DictRule> rules) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final rule in rules) {
      batch.insert(
        'dictRules',
        rule.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新字典规则
  Future<void> update(DictRule rule) async {
    final db = await _dbHelper.database;
    await db.update(
      'dictRules',
      rule.toJson(),
      where: 'name = ?',
      whereArgs: [rule.name],
    );
  }

  /// 删除字典规则
  Future<void> delete(String name) async {
    final db = await _dbHelper.database;
    await db.delete('dictRules', where: 'name = ?', whereArgs: [name]);
  }
}
