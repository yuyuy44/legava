import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/replace_rule.dart';

/// 替换规则数据访问对象 - 对应原 Android 项目的 ReplaceRuleDao.kt
class ReplaceRuleDao {
  static final ReplaceRuleDao instance = ReplaceRuleDao._();
  ReplaceRuleDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 获取所有替换规则（按排序）
  Future<List<ReplaceRule>> getAll() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'replaceRules',
      orderBy: 'sortOrder ASC',
    );
    return List.generate(maps.length, (i) => ReplaceRule.fromJson(maps[i]));
  }

  /// 获取最大排序号（对应原项目 Line 41: val maxOrder: Int）
  Future<int> getMaxOrder() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT MAX(sortOrder) FROM replaceRules');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 获取最小排序号（对应原项目 Line 38: val minOrder: Int）
  Future<int> getMinOrder() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT MIN(sortOrder) FROM replaceRules');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 搜索替换规则
  Future<List<ReplaceRule>> search(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'replaceRules',
      where: '`group` LIKE ? OR name LIKE ?',
      whereArgs: ['%$key%', '%$key%'],
      orderBy: 'sortOrder ASC',
    );
    return List.generate(maps.length, (i) => ReplaceRule.fromJson(maps[i]));
  }

  /// 根据分组搜索
  Future<List<ReplaceRule>> searchByGroup(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'replaceRules',
      where: '`group` LIKE ?',
      whereArgs: ['%$key%'],
      orderBy: 'sortOrder ASC',
    );
    return List.generate(maps.length, (i) => ReplaceRule.fromJson(maps[i]));
  }

  /// 获取所有分组
  Future<List<String>> getAllGroups() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'replaceRules',
      columns: ['`group`'],
      where: '`group` IS NOT NULL AND `group` <> \'\'',
    );
    final groups = <String>{};
    for (final map in maps) {
      final group = map['group'] as String?;
      if (group != null && group.isNotEmpty) {
        groups.add(group);
      }
    }
    return groups.toList()..sort();
  }

  /// 获取未分组的规则
  Future<List<ReplaceRule>> getNoGroup() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'replaceRules',
      where: '`group` IS NULL OR `group` = \'\'',
    );
    return List.generate(maps.length, (i) => ReplaceRule.fromJson(maps[i]));
  }

  /// 获取所有启用的规则
  Future<List<ReplaceRule>> getAllEnabled() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'replaceRules',
      where: 'isEnabled = 1',
      orderBy: 'sortOrder ASC',
    );
    return List.generate(maps.length, (i) => ReplaceRule.fromJson(maps[i]));
  }

  /// 根据ID查找
  Future<ReplaceRule?> findById(int id) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'replaceRules',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return ReplaceRule.fromJson(maps.first);
  }

  /// 根据多个ID查找
  Future<List<ReplaceRule>> findByIds(List<int> ids) async {
    if (ids.isEmpty) return [];
    final db = await _dbHelper.database;
    final placeholders = List.filled(ids.length, '?').join(',');
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT * FROM replaceRules WHERE id IN ($placeholders)',
      ids.cast<Object>().toList(),
    );
    return List.generate(maps.length, (i) => ReplaceRule.fromJson(maps[i]));
  }

  /// 根据内容作用域查找启用的规则
  Future<List<ReplaceRule>> findEnabledByContentScope(
    String name,
    String origin,
  ) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM replaceRules 
      WHERE isEnabled = 1 AND scopeContent = 1
      AND (scope LIKE ? OR scope LIKE ? OR scope IS NULL OR scope = '')
      AND (excludeScope IS NULL OR (excludeScope NOT LIKE ? AND excludeScope NOT LIKE ?))
      ORDER BY sortOrder
      ''',
      ['%$name%', '%$origin%', '%$name%', '%$origin%'],
    );
    return List.generate(maps.length, (i) => ReplaceRule.fromJson(maps[i]));
  }

  /// 根据标题作用域查找启用的规则
  Future<List<ReplaceRule>> findEnabledByTitleScope(
    String name,
    String origin,
  ) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM replaceRules 
      WHERE isEnabled = 1 AND scopeTitle = 1
      AND (scope LIKE ? OR scope LIKE ? OR scope IS NULL OR scope = '')
      AND (excludeScope IS NULL OR (excludeScope NOT LIKE ? AND excludeScope NOT LIKE ?))
      ORDER BY sortOrder
      ''',
      ['%$name%', '%$origin%', '%$name%', '%$origin%'],
    );
    return List.generate(maps.length, (i) => ReplaceRule.fromJson(maps[i]));
  }

  /// 根据分组获取规则
  Future<List<ReplaceRule>> getByGroup(String group) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'replaceRules',
      where: '`group` LIKE ?',
      whereArgs: ['%$group%'],
    );
    return List.generate(maps.length, (i) => ReplaceRule.fromJson(maps[i]));
  }

  /// 获取统计信息（总数 - 启用数 = 禁用数）
  Future<int> getSummary() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) - SUM(isEnabled) as summary FROM replaceRules',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 启用/禁用所有规则
  Future<void> enableAll(bool enable) async {
    final db = await _dbHelper.database;
    await db.update('replaceRules', {'isEnabled': enable ? 1 : 0});
  }

  /// 插入替换规则
  Future<void> insert(ReplaceRule rule) async {
    final db = await _dbHelper.database;
    await db.insert(
      'replaceRules',
      rule.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入替换规则
  Future<List<int>> insertAll(List<ReplaceRule> rules) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final rule in rules) {
      batch.insert(
        'replaceRules',
        rule.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    final results = await batch.commit();
    return results.whereType<int>().toList();
  }

  /// 更新替换规则
  Future<void> update(ReplaceRule rule) async {
    final db = await _dbHelper.database;
    await db.update(
      'replaceRules',
      rule.toJson(),
      where: 'id = ?',
      whereArgs: [rule.id],
    );
  }

  /// 批量更新替换规则
  Future<void> updateAll(List<ReplaceRule> rules) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final rule in rules) {
      batch.update(
        'replaceRules',
        rule.toJson(),
        where: 'id = ?',
        whereArgs: [rule.id],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除替换规则
  Future<void> delete(ReplaceRule rule) async {
    final db = await _dbHelper.database;
    await db.delete('replaceRules', where: 'id = ?', whereArgs: [rule.id]);
  }

  /// 批量删除替换规则
  Future<void> deleteAll(List<ReplaceRule> rules) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final rule in rules) {
      batch.delete('replaceRules', where: 'id = ?', whereArgs: [rule.id]);
    }
    await batch.commit(noResult: true);
  }
}
