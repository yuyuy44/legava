import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/rss_source.dart';

/// RSS源数据访问对象 - 对应原 Android 项目的 RssSourceDao.kt
class RssSourceDao {
  static final RssSourceDao instance = RssSourceDao._();
  RssSourceDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  // ==================== 单个查询 ====================

  /// 根据 key 获取 RSS 源
  Future<RssSource?> getByKey(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssSources',
      where: 'sourceUrl = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return RssSource.fromJson(maps.first);
  }

  /// 根据多个 URL 获取 RSS 源
  Future<List<RssSource>> getRssSources(List<String> sourceUrls) async {
    if (sourceUrls.isEmpty) return [];

    final db = await _dbHelper.database;
    final placeholders = List.filled(sourceUrls.length, '?').join(',');
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT * FROM rssSources WHERE sourceUrl IN ($placeholders)',
      sourceUrls,
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  // ==================== 列表查询 ====================

  /// 获取所有 RSS 源（方法版本，对应原项目 val all）
  Future<List<RssSource>> getAll() async {
    return all;
  }

  /// 获取所有 RSS 源
  Future<List<RssSource>> get all async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssSources',
      orderBy: 'customOrder',
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  /// 获取 RSS 源总数
  Future<int> get size async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT COUNT(sourceUrl) FROM rssSources');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 获取所有 RSS 源（Flow版本）
  Future<List<RssSource>> flowAll() async {
    return all;
  }

  /// 搜索 RSS 源
  Future<List<RssSource>> flowSearch(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM rssSources
      WHERE sourceName LIKE ? 
         OR sourceUrl LIKE ? 
         OR sourceGroup LIKE ?
         OR sourceComment LIKE ?
      ORDER BY customOrder
    ''',
      ['%$key%', '%$key%', '%$key%', '%$key%'],
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  /// 按分组搜索 RSS 源
  Future<List<RssSource>> flowGroupSearch(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM rssSources
      WHERE sourceGroup = ?
         OR sourceGroup LIKE ?
         OR sourceGroup LIKE ?
         OR sourceGroup LIKE ?
      ORDER BY customOrder
    ''',
      [key, '$key,%', '%,$key', '%,$key,%'],
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  /// 获取已启用的 RSS 源
  Future<List<RssSource>> flowEnabled() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssSources',
      where: 'enabled = 1',
      orderBy: 'customOrder',
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  /// 获取已禁用的 RSS 源
  Future<List<RssSource>> flowDisabled() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssSources',
      where: 'enabled = 0',
      orderBy: 'customOrder',
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  /// 获取有登录功能的 RSS 源
  Future<List<RssSource>> flowLogin() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssSources',
      where: 'loginUrl IS NOT NULL AND loginUrl != \'\'',
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  /// 获取未分组的 RSS 源
  Future<List<RssSource>> flowNoGroup() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT * FROM rssSources
      WHERE sourceGroup IS NULL 
         OR sourceGroup = '' 
         OR sourceGroup LIKE '%未分组%'
    ''');
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  /// 搜索已启用的 RSS 源
  Future<List<RssSource>> flowEnabledSearch(String searchKey) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM rssSources
      WHERE enabled = 1
        AND (sourceName LIKE ? 
          OR sourceGroup LIKE ? 
          OR sourceUrl LIKE ?
          OR sourceComment LIKE ?)
      ORDER BY customOrder
    ''',
      ['%$searchKey%', '%$searchKey%', '%$searchKey%', '%$searchKey%'],
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  /// 按分组获取已启用的 RSS 源
  Future<List<RssSource>> flowEnabledByGroup(String searchKey) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM rssSources
      WHERE enabled = 1
        AND (sourceGroup = ?
          OR sourceGroup LIKE ?
          OR sourceGroup LIKE ?
          OR sourceGroup LIKE ?)
      ORDER BY customOrder
    ''',
      [searchKey, '$searchKey,%', '%,$searchKey', '%,$searchKey,%'],
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  // ==================== 分组处理 ====================

  /// 获取未处理的分组列表
  Future<List<String>> flowGroupsUnProcessed() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT DISTINCT sourceGroup FROM rssSources
      WHERE trim(sourceGroup) <> ''
    ''');
    return maps
        .map((map) => map['sourceGroup'] as String?)
        .where((group) => group != null && group.isNotEmpty)
        .cast<String>()
        .toList();
  }

  /// 获取已启用 RSS 源的未处理分组列表
  Future<List<String>> flowEnabledGroupsUnProcessed() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT DISTINCT sourceGroup FROM rssSources
      WHERE trim(sourceGroup) <> '' AND enabled = 1
    ''');
    return maps
        .map((map) => map['sourceGroup'] as String?)
        .where((group) => group != null && group.isNotEmpty)
        .cast<String>()
        .toList();
  }

  /// 获取所有未处理的分组列表
  Future<List<String>> get allGroupsUnProcessed async {
    return flowGroupsUnProcessed();
  }

  /// 处理分组列表（拆分、去重、排序）
  List<String> _dealGroups(List<String> list) {
    final groups = <String>{};
    for (final item in list) {
      final splitGroups = item.split(',').where((g) => g.trim().isNotEmpty);
      groups.addAll(splitGroups);
    }
    return groups.toList()..sort();
  }

  /// 获取所有分组（已处理）
  Future<List<String>> allGroups() async {
    final unprocessed = await allGroupsUnProcessed;
    return _dealGroups(unprocessed);
  }

  /// 获取所有分组（Flow版本，已处理）
  Future<List<String>> flowGroups() async {
    final unprocessed = await flowGroupsUnProcessed();
    return _dealGroups(unprocessed);
  }

  /// 获取已启用 RSS 源的分组（Flow版本，已处理）
  Future<List<String>> flowEnabledGroups() async {
    final unprocessed = await flowEnabledGroupsUnProcessed();
    return _dealGroups(unprocessed);
  }

  // ==================== 排序相关 ====================

  /// 获取最小排序号
  Future<int?> get minOrder async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT MIN(customOrder) FROM rssSources');
    return Sqflite.firstIntValue(result);
  }

  /// 获取最大排序号
  Future<int?> get maxOrder async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT MAX(customOrder) FROM rssSources');
    return Sqflite.firstIntValue(result);
  }

  // ==================== CRUD 操作 ====================

  /// 插入 RSS 源（冲突时替换）
  Future<void> insert(RssSource rssSource) async {
    final db = await _dbHelper.database;
    await db.insert(
      'rssSources',
      rssSource.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入 RSS 源
  Future<void> insertBatch(List<RssSource> rssSources) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final rssSource in rssSources) {
      batch.insert(
        'rssSources',
        rssSource.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新 RSS 源
  Future<void> update(RssSource rssSource) async {
    final db = await _dbHelper.database;
    await db.update(
      'rssSources',
      rssSource.toJson(),
      where: 'sourceUrl = ?',
      whereArgs: [rssSource.sourceUrl],
    );
  }

  /// 批量更新 RSS 源
  Future<void> updateBatch(List<RssSource> rssSources) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final rssSource in rssSources) {
      batch.update(
        'rssSources',
        rssSource.toJson(),
        where: 'sourceUrl = ?',
        whereArgs: [rssSource.sourceUrl],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除 RSS 源
  Future<void> delete(RssSource rssSource) async {
    final db = await _dbHelper.database;
    await db.delete(
      'rssSources',
      where: 'sourceUrl = ?',
      whereArgs: [rssSource.sourceUrl],
    );
  }

  /// 根据 URL 删除 RSS 源
  Future<void> deleteByUrl(String sourceUrl) async {
    final db = await _dbHelper.database;
    await db.delete(
      'rssSources',
      where: 'sourceUrl = ?',
      whereArgs: [sourceUrl],
    );
  }

  /// 删除默认 RSS 源（分组为 legado 的）
  Future<void> deleteDefault() async {
    final db = await _dbHelper.database;
    await db.delete(
      'rssSources',
      where: 'sourceGroup LIKE ?',
      whereArgs: ['legado'],
    );
  }

  // ==================== 其他查询 ====================

  /// 获取未分组的 RSS 源
  Future<List<RssSource>> get noGroup async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssSources',
      where: 'sourceGroup IS NULL OR sourceGroup = \'\'',
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  /// 根据分组获取 RSS 源
  Future<List<RssSource>> getByGroup(String group) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM rssSources
      WHERE sourceGroup LIKE ?
    ''',
      ['%$group%'],
    );
    return maps.map((map) => RssSource.fromJson(map)).toList();
  }

  /// 检查 RSS 源是否存在
  Future<bool> has(String key) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT EXISTS(SELECT 1 FROM rssSources WHERE sourceUrl = ?)',
      [key],
    );
    return Sqflite.firstIntValue(result) == 1;
  }

  // ==================== 批量操作 ====================

  /// 启用/禁用 RSS 源
  Future<void> enable(String sourceUrl, bool enable) async {
    final db = await _dbHelper.database;
    await db.update(
      'rssSources',
      {'enabled': enable ? 1 : 0},
      where: 'sourceUrl = ?',
      whereArgs: [sourceUrl],
    );
  }

  /// 批量启用/禁用 RSS 源
  Future<void> enableBatch(bool enable, List<String> sourceUrls) async {
    if (sourceUrls.isEmpty) return;

    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final sourceUrl in sourceUrls) {
      batch.update(
        'rssSources',
        {'enabled': enable ? 1 : 0},
        where: 'sourceUrl = ?',
        whereArgs: [sourceUrl],
      );
    }
    await batch.commit(noResult: true);
  }
}
