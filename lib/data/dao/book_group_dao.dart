import 'dart:async';
import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/book_group.dart';

/// 书籍分组数据访问对象 - 对应原 Android 项目的 BookGroupDao.kt
class BookGroupDao {
  static final BookGroupDao instance = BookGroupDao._();
  BookGroupDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 根据ID获取分组
  Future<BookGroup?> getById(int id) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'bookGroups',
      where: 'groupId = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return BookGroup.fromJson(maps.first);
  }

  /// 根据名称获取分组
  Future<BookGroup?> getByName(String groupName) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'bookGroups',
      where: 'groupName = ?',
      whereArgs: [groupName],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return BookGroup.fromJson(maps.first);
  }

  /// 获取所有分组（按顺序）
  Future<List<BookGroup>> getAll() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'bookGroups',
      orderBy: '`order`',
    );
    return List.generate(maps.length, (i) => BookGroup.fromJson(maps[i]));
  }

  /// 流式获取所有分组（对应原项目 flowAll）
  /// 注意：sqflite 不支持原生流，这里使用轮询方式模拟
  Stream<List<BookGroup>> flowAll() async* {
    while (true) {
      try {
        final groups = await getAll();
        yield groups;
      } catch (e) {
        // 忽略错误，继续下一次轮询
      }
      // 每秒轮询一次
      await Future.delayed(const Duration(seconds: 1));
    }
  }

  /// 流式获取显示的分组（对应原项目 Line 56: val show: LiveData< List< BookGroup > >）
  ///
  /// SQL 查询逻辑（对齐原项目 Line 29-54）：
  /// - show > 0（只显示启用的分组）
  /// - groupId >= 0 且有书籍关联
  /// - groupId = -1（全部）
  /// - groupId = -2（本地书籍）
  /// - groupId = -3（音频书籍）
  /// - groupId = -11（更新错误）
  /// - groupId = -4（未分组在线书籍）
  /// - groupId = -5（未分组本地书籍）
  Stream<List<BookGroup>> flowShow() async* {
    while (true) {
      try {
        final db = await _dbHelper.database;

        // 获取 sumGroupId（对应原项目 const.sumGroupId）
        final sumResult = await db.rawQuery(
          'SELECT SUM(groupId) as sum FROM bookGroups WHERE groupId >= 0',
        );
        final sumGroupId = Sqflite.firstIntValue(sumResult) ?? 0;

        // 执行复杂的查询（对齐原项目 SQL）
        final List<Map<String, dynamic>> maps = await db.rawQuery(
          '''
          SELECT * FROM bookGroups
          WHERE show > 0
          AND (
            (groupId >= 0 AND EXISTS (
              SELECT 1 FROM books WHERE books.`group` & bookGroups.groupId > 0
            ))
            OR groupId = -1
            OR (groupId = -2 AND EXISTS (
              SELECT 1 FROM books WHERE books.type & ? > 0
            ))
            OR (groupId = -3 AND EXISTS (
              SELECT 1 FROM books WHERE books.type & ? > 0
            ))
            OR (groupId = -11 AND EXISTS (
              SELECT 1 FROM books WHERE books.type & ? > 0
            ))
            OR (groupId = -4 AND EXISTS (
              SELECT 1 FROM books
              WHERE books.type & ? = 0
              AND books.type & ? = 0
              AND ? & books.`group` = 0
            ))
            OR (groupId = -5 AND EXISTS (
              SELECT 1 FROM books
              WHERE books.type & ? = 0
              AND books.type & ? > 0
              AND ? & books.`group` = 0
            ))
          )
          ORDER BY `order`
        ''',
          [
            0x08, // BookType.local
            0x10, // BookType.audio
            0x20, // BookType.updateError
            0x10, // BookType.audio
            0x08, // BookType.local
            sumGroupId,
            0x10, // BookType.audio
            0x08, // BookType.local
            sumGroupId,
          ],
        );

        final groups = List.generate(
          maps.length,
          (i) => BookGroup.fromJson(maps[i]),
        );
        yield groups;
      } catch (e) {
        // 忽略错误，继续下一次轮询
      }
      // 每秒轮询一次
      await Future.delayed(const Duration(seconds: 1));
    }
  }

  /// 获取可选的分组（groupId >= 0）
  Future<List<BookGroup>> getSelectable() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'bookGroups',
      where: 'groupId >= 0',
      orderBy: '`order`',
    );
    return List.generate(maps.length, (i) => BookGroup.fromJson(maps[i]));
  }

  /// 获取ID总和
  Future<int> getIdsSum() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT SUM(groupId) as sum FROM bookGroups WHERE groupId >= 0',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 获取最大排序值
  Future<int> getMaxOrder() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT MAX(`order`) as maxOrder FROM bookGroups WHERE groupId >= 0',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 检查是否可以添加分组（少于64个）
  Future<bool> canAddGroup() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) < 64 as canAdd FROM bookGroups WHERE groupId >= 0 OR groupId = ?',
      [-9223372036854775808], // Long.MIN_VALUE
    );
    final value = result.first['canAdd'];
    return value == 1 || value == true;
  }

  /// 启用分组
  Future<void> enableGroup(int groupId) async {
    final db = await _dbHelper.database;
    await db.update(
      'bookGroups',
      {'show': 1},
      where: 'groupId = ?',
      whereArgs: [groupId],
    );
  }

  /// 获取分组名称列表
  Future<List<String>> getGroupNames(int id) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT groupName FROM bookGroups WHERE groupId > 0 AND (groupId & ?) > 0',
      [id],
    );
    return maps.map((m) => m['groupName'] as String).toList();
  }

  /// 插入分组
  Future<void> insert(BookGroup group) async {
    final db = await _dbHelper.database;
    await db.insert(
      'bookGroups',
      group.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入分组
  Future<void> insertAll(List<BookGroup> groups) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final group in groups) {
      batch.insert(
        'bookGroups',
        group.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新分组
  Future<void> update(BookGroup group) async {
    final db = await _dbHelper.database;
    await db.update(
      'bookGroups',
      group.toJson(),
      where: 'groupId = ?',
      whereArgs: [group.groupId],
    );
  }

  /// 批量更新分组
  Future<void> updateAll(List<BookGroup> groups) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final group in groups) {
      batch.update(
        'bookGroups',
        group.toJson(),
        where: 'groupId = ?',
        whereArgs: [group.groupId],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除分组
  Future<void> delete(BookGroup group) async {
    final db = await _dbHelper.database;
    await db.delete(
      'bookGroups',
      where: 'groupId = ?',
      whereArgs: [group.groupId],
    );
  }

  /// 批量删除分组
  Future<void> deleteAll(List<BookGroup> groups) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final group in groups) {
      batch.delete(
        'bookGroups',
        where: 'groupId = ?',
        whereArgs: [group.groupId],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 检查ID是否在规则中（是否为2的幂）
  bool isInRules(int id) {
    if (id < 0) return true;
    return id & (id - 1) == 0;
  }

  /// 获取未使用的ID
  Future<int> getUnusedId() async {
    int id = 1;
    final idsSum = await getIdsSum();
    while (id & idsSum != 0) {
      id = id << 1;
    }
    return id;
  }

  /// watchShow 别名（对应原项目 watchShow）
  Stream<List<BookGroup>> watchShow() => flowShow();
}
