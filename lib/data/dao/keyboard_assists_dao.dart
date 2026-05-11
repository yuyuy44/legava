import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/keyboard_assist.dart';

/// 键盘辅助数据访问对象 - 对应原 Android 项目的 KeyboardAssistsDao.kt
class KeyboardAssistsDao {
  static final KeyboardAssistsDao instance = KeyboardAssistsDao._();
  KeyboardAssistsDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  // ==================== 查询方法 ====================

  /// 获取所有键盘辅助（按序号排序）
  Future<List<KeyboardAssist>> get all async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'keyboardAssists',
      orderBy: 'serialNo',
    );
    return maps.map((map) => KeyboardAssist.fromJson(map)).toList();
  }

  /// 获取所有键盘辅助（Flow版本）
  Future<List<KeyboardAssist>> get flowAll async {
    return all;
  }

  /// 根据类型获取键盘辅助
  Future<List<KeyboardAssist>> getByType(int type) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'keyboardAssists',
      where: 'type = ?',
      whereArgs: [type],
      orderBy: 'serialNo',
    );
    return maps.map((map) => KeyboardAssist.fromJson(map)).toList();
  }

  /// 根据类型获取键盘辅助（Flow版本）
  Future<List<KeyboardAssist>> flowByType(int type) async {
    return getByType(type);
  }

  /// 获取最大序号
  Future<int?> get maxSerialNo async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT MAX(serialNo) FROM keyboardAssists');
    return Sqflite.firstIntValue(result);
  }

  // ==================== CRUD 操作 ====================

  /// 插入键盘辅助（冲突时替换）
  Future<void> insert(KeyboardAssist assist) async {
    final db = await _dbHelper.database;
    await db.insert(
      'keyboardAssists',
      assist.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入键盘辅助
  Future<void> insertBatch(List<KeyboardAssist> assists) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final assist in assists) {
      batch.insert(
        'keyboardAssists',
        assist.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新键盘辅助
  Future<void> update(KeyboardAssist assist) async {
    final db = await _dbHelper.database;
    await db.update(
      'keyboardAssists',
      assist.toJson(),
      where: 'type = ? AND `key` = ?',
      whereArgs: [assist.type, assist.key],
    );
  }

  /// 批量更新键盘辅助
  Future<void> updateBatch(List<KeyboardAssist> assists) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final assist in assists) {
      batch.update(
        'keyboardAssists',
        assist.toJson(),
        where: 'type = ? AND `key` = ?',
        whereArgs: [assist.type, assist.key],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除键盘辅助
  Future<void> delete(KeyboardAssist assist) async {
    final db = await _dbHelper.database;
    await db.delete(
      'keyboardAssists',
      where: 'type = ? AND `key` = ?',
      whereArgs: [assist.type, assist.key],
    );
  }

  /// 批量删除键盘辅助
  Future<void> deleteBatch(List<KeyboardAssist> assists) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final assist in assists) {
      batch.delete(
        'keyboardAssists',
        where: 'type = ? AND `key` = ?',
        whereArgs: [assist.type, assist.key],
      );
    }
    await batch.commit(noResult: true);
  }
}
