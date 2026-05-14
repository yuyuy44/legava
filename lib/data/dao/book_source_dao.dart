import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/book_source.dart';
import '../entities/book_source_part.dart';
import 'package:legado_flutter/constants/constants.dart';

/// 书源数据访问对象 - 对应原 Android 项目的 BookSourceDao.kt
class BookSourceDao {
  static final BookSourceDao instance = BookSourceDao._();
  BookSourceDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 获取所有书源（完整信息，按自定义排序）
  /// 对应原项目 Line 198: val all: List< BookSource >
  Future<List<BookSource>> getAll() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      orderBy: 'customOrder ASC',
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取所有书源（部分信息，按自定义排序）
  /// 对应原项目 Line 201: val allPart: List< BookSourcePart >
  Future<List<BookSourcePart>> getAllPart() async {
    return flowAll();
  }

  /// 获取所有已启用的书源（完整信息）
  /// 对应原项目 Line 204: val allEnabled: List< BookSource >
  Future<List<BookSource>> getAllEnabled() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      where: 'enabled = ?',
      whereArgs: [1],
      orderBy: 'customOrder ASC',
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  // ==================== Flow 查询（返回 Future<List>）====================

  /// 获取所有书源（部分信息，按自定义排序）
  Future<List<BookSourcePart>> flowAll() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      columns: [
        'bookSourceUrl',
        'bookSourceName',
        'bookSourceGroup',
        'customOrder',
        'enabled',
        'enabledExplore',
        'lastUpdateTime',
        'respondTime',
        'weight',
      ],
      orderBy: 'customOrder ASC',
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 搜索书源（部分信息）
  Future<List<BookSourcePart>> flowSearch(String searchKey) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE bookSourceName LIKE ? 
         OR bookSourceGroup LIKE ? 
         OR bookSourceUrl LIKE ? 
         OR bookSourceComment LIKE ?
      ORDER BY customOrder ASC
    ''',
      ['%$searchKey%', '%$searchKey%', '%$searchKey%', '%$searchKey%'],
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 搜索书源（完整信息）
  Future<List<BookSource>> search(String searchKey) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM book_sources
      WHERE bookSourceName LIKE ? 
         OR bookSourceGroup LIKE ? 
         OR bookSourceUrl LIKE ? 
         OR bookSourceComment LIKE ?
      ORDER BY customOrder ASC
    ''',
      ['%$searchKey%', '%$searchKey%', '%$searchKey%', '%$searchKey%'],
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 搜索已启用的书源（部分信息）
  Future<List<BookSourcePart>> flowSearchEnabled(String searchKey) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE enabled = 1
        AND (bookSourceName LIKE ? 
          OR bookSourceGroup LIKE ? 
          OR bookSourceUrl LIKE ?  
          OR bookSourceComment LIKE ?)
      ORDER BY customOrder ASC
    ''',
      ['%$searchKey%', '%$searchKey%', '%$searchKey%', '%$searchKey%'],
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 按分组搜索书源（部分信息）
  Future<List<BookSourcePart>> flowGroupSearch(String searchKey) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE bookSourceGroup = ?
         OR bookSourceGroup LIKE ?
         OR bookSourceGroup LIKE ?
         OR bookSourceGroup LIKE ?
      ORDER BY customOrder ASC
    ''',
      [searchKey, '$searchKey,%', '%,$searchKey', '%,$searchKey,%'],
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 按分组搜索书源（完整信息）
  Future<List<BookSource>> groupSearch(String searchKey) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM book_sources
      WHERE bookSourceGroup = ?
         OR bookSourceGroup LIKE ?
         OR bookSourceGroup LIKE ?
         OR bookSourceGroup LIKE ?
      ORDER BY customOrder ASC
    ''',
      [searchKey, '$searchKey,%', '%,$searchKey', '%,$searchKey,%'],
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取已启用的书源（部分信息）
  Future<List<BookSourcePart>> flowEnabled() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      columns: [
        'bookSourceUrl',
        'bookSourceName',
        'bookSourceGroup',
        'customOrder',
        'enabled',
        'enabledExplore',
        'lastUpdateTime',
        'respondTime',
        'weight',
      ],
      where: 'enabled = 1',
      orderBy: 'customOrder ASC',
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 获取已禁用的书源（部分信息）
  Future<List<BookSourcePart>> flowDisabled() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      columns: [
        'bookSourceUrl',
        'bookSourceName',
        'bookSourceGroup',
        'customOrder',
        'enabled',
        'enabledExplore',
        'lastUpdateTime',
        'respondTime',
        'weight',
      ],
      where: 'enabled = 0',
      orderBy: 'customOrder ASC',
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 获取有发现功能的书源（部分信息）
  Future<List<BookSourcePart>> flowExplore() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE enabledExplore = 1 
        AND exploreUrl IS NOT NULL 
        AND trim(exploreUrl) <> ''
      ORDER BY customOrder ASC
    ''');
    return _mapsToBookSourceParts(maps);
  }

  /// 获取有登录功能的书源（部分信息）
  Future<List<BookSourcePart>> flowLogin() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE loginUrl IS NOT NULL 
        AND trim(loginUrl) <> ''
      ORDER BY customOrder ASC
    ''');
    return _mapsToBookSourceParts(maps);
  }

  /// 获取未分组的书源（部分信息）
  Future<List<BookSourcePart>> flowNoGroup() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE bookSourceGroup IS NULL 
         OR bookSourceGroup = '' 
         OR bookSourceGroup LIKE '%未分组%'
      ORDER BY customOrder ASC
    ''');
    return _mapsToBookSourceParts(maps);
  }

  /// 根据 baseUrl 获取已启用的书源（完整信息）
  /// 对应原项目 Line 181-182: @Query("select * from book_sources where enabled = 1 and bookSourceUrl = :baseUrl")
  Future<BookSource?> getBookSourceAddBook(String baseUrl) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      where: 'enabled = ? AND bookSourceUrl = ?',
      whereArgs: [1, baseUrl],
    );
    if (maps.isEmpty) return null;
    return BookSource.fromJson(maps.first);
  }

  /// 获取有 bookUrlPattern 的书源（部分信息）
  /// 对应原项目 Line 184-192: val hasBookUrlPattern: List<BookSourcePart>
  Future<List<BookSourcePart>> flowEnabledExplore() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      columns: [
        'bookSourceUrl',
        'bookSourceName',
        'bookSourceGroup',
        'customOrder',
        'enabled',
        'enabledExplore',
        'lastUpdateTime',
        'respondTime',
        'weight',
      ],
      where: 'enabledExplore = 1',
      orderBy: 'customOrder ASC',
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 获取已禁用发现的书源（部分信息）
  Future<List<BookSourcePart>> flowDisabledExplore() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      columns: [
        'bookSourceUrl',
        'bookSourceName',
        'bookSourceGroup',
        'customOrder',
        'enabled',
        'enabledExplore',
        'lastUpdateTime',
        'respondTime',
        'weight',
      ],
      where: 'enabledExplore = 0',
      orderBy: 'customOrder ASC',
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 搜索有发现功能的书源（部分信息）
  Future<List<BookSourcePart>> flowExploreByKey(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE enabledExplore = 1 
        AND exploreUrl IS NOT NULL 
        AND trim(exploreUrl) <> ''
        AND (bookSourceGroup LIKE ? OR bookSourceName LIKE ?)
      ORDER BY customOrder ASC
    ''',
      ['%$key%', '%$key%'],
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 按分组搜索有发现功能的书源（部分信息）
  Future<List<BookSourcePart>> flowGroupExplore(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE enabledExplore = 1 
        AND exploreUrl IS NOT NULL 
        AND trim(exploreUrl) <> ''
        AND (bookSourceGroup = ?
          OR bookSourceGroup LIKE ?
          OR bookSourceGroup LIKE ?
          OR bookSourceGroup LIKE ?)
      ORDER BY customOrder ASC
    ''',
      [key, '$key,%', '%,$key', '%,$key,%'],
    );
    return _mapsToBookSourceParts(maps);
  }

  // ==================== 分组处理 ====================

  /// 获取所有未处理的分组列表
  Future<List<String>> flowGroupsUnProcessed() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT DISTINCT bookSourceGroup FROM book_sources
      WHERE trim(bookSourceGroup) <> ''
    ''');
    return maps
        .map((map) => map['bookSourceGroup'] as String?)
        .where((group) => group != null && group.isNotEmpty)
        .cast<String>()
        .toList();
  }

  /// 获取已启用书源的未处理分组列表
  Future<List<String>> flowEnabledGroupsUnProcessed() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT DISTINCT bookSourceGroup FROM book_sources
      WHERE enabled = 1 AND trim(bookSourceGroup) <> ''
    ''');
    return maps
        .map((map) => map['bookSourceGroup'] as String?)
        .where((group) => group != null && group.isNotEmpty)
        .cast<String>()
        .toList();
  }

  /// 获取发现书源的未处理分组列表
  Future<List<String>> flowExploreGroupsUnProcessed() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT DISTINCT bookSourceGroup FROM book_sources
      WHERE enabledExplore = 1 
        AND trim(exploreUrl) <> '' 
        AND trim(bookSourceGroup) <> ''
      ORDER BY customOrder
    ''');
    return maps
        .map((map) => map['bookSourceGroup'] as String?)
        .where((group) => group != null && group.isNotEmpty)
        .cast<String>()
        .toList();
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
    final unprocessed = await flowGroupsUnProcessed();
    return _dealGroups(unprocessed);
  }

  /// 获取已启用书源的分组（已处理）
  Future<List<String>> allEnabledGroups() async {
    final unprocessed = await flowEnabledGroupsUnProcessed();
    return _dealGroups(unprocessed);
  }

  /// 获取所有分组（Flow版本，已处理）
  Future<List<String>> flowGroups() async {
    final unprocessed = await flowGroupsUnProcessed();
    return _dealGroups(unprocessed);
  }

  /// 获取发现书源的分组（Flow版本，已处理）
  Future<List<String>> flowExploreGroups() async {
    final unprocessed = await flowExploreGroupsUnProcessed();
    return _dealGroups(unprocessed);
  }

  /// 获取已启用书源的分组（Flow版本，已处理）
  Future<List<String>> flowEnabledGroups() async {
    final unprocessed = await flowEnabledGroupsUnProcessed();
    return _dealGroups(unprocessed);
  }

  // ==================== 直接查询 ====================

  /// 根据分组获取书源
  Future<List<BookSource>> getByGroup(String group) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM book_sources
      WHERE bookSourceGroup LIKE ?
      ORDER BY customOrder ASC
    ''',
      ['%$group%'],
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 根据分组获取已启用的书源
  Future<List<BookSource>> getEnabledByGroup(String group) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM book_sources
      WHERE enabled = 1
        AND (bookSourceGroup = ?
          OR bookSourceGroup LIKE ?
          OR bookSourceGroup LIKE ?
          OR bookSourceGroup LIKE ?)
      ORDER BY customOrder ASC
    ''',
      [group, '$group,%', '%,$group', '%,$group,%'],
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 根据分组获取已启用的书源（部分信息）
  Future<List<BookSourcePart>> getEnabledPartByGroup(String group) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE enabled = 1
        AND (bookSourceGroup = ?
          OR bookSourceGroup LIKE ?
          OR bookSourceGroup LIKE ?
          OR bookSourceGroup LIKE ?)
      ORDER BY customOrder ASC
    ''',
      [group, '$group,%', '%,$group', '%,$group,%'],
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 根据类型获取已启用的书源
  Future<List<BookSource>> getEnabledByType(int type) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM book_sources
      WHERE bookUrlPattern != 'NONE' 
        AND bookSourceType = ?
      ORDER BY customOrder ASC
    ''',
      [type],
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取有 bookUrlPattern 的书源（部分信息）
  Future<List<BookSourcePart>> get hasBookUrlPattern async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE enabled = 1
        AND trim(bookUrlPattern) <> ''
        AND trim(bookUrlPattern) <> 'NONE'
      ORDER BY customOrder
    ''');
    return _mapsToBookSourceParts(maps);
  }

  /// 获取未分组的书源
  Future<List<BookSource>> get noGroup async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      where: 'bookSourceGroup IS NULL OR bookSourceGroup = \'\'',
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取所有书源
  Future<List<BookSource>> get all async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      orderBy: 'customOrder ASC',
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取所有书源（部分信息）
  Future<List<BookSourcePart>> get allPart async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      columns: [
        'bookSourceUrl',
        'bookSourceName',
        'bookSourceGroup',
        'customOrder',
        'enabled',
        'enabledExplore',
        'lastUpdateTime',
        'respondTime',
        'weight',
      ],
      orderBy: 'customOrder ASC',
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 获取所有已启用的书源
  Future<List<BookSource>> get allEnabled async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      where: 'enabled = 1',
      orderBy: 'customOrder',
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取所有已启用的书源（部分信息）
  Future<List<BookSourcePart>> get allEnabledPart async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      columns: [
        'bookSourceUrl',
        'bookSourceName',
        'bookSourceGroup',
        'customOrder',
        'enabled',
        'enabledExplore',
        'lastUpdateTime',
        'respondTime',
        'weight',
      ],
      where: 'enabled = 1',
      orderBy: 'customOrder ASC',
    );
    return _mapsToBookSourceParts(maps);
  }

  /// 获取所有已禁用的书源
  Future<List<BookSource>> get allDisabled async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      where: 'enabled = 0',
      orderBy: 'customOrder',
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取所有未分组的书源
  Future<List<BookSource>> get allNoGroup async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT * FROM book_sources
      WHERE bookSourceGroup IS NULL 
         OR bookSourceGroup = '' 
         OR bookSourceGroup LIKE '%未分组%'
    ''');
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取所有已启用发现的书源
  Future<List<BookSource>> get allEnabledExplore async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      where: 'enabledExplore = 1',
      orderBy: 'customOrder',
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取所有已禁用发现的书源
  Future<List<BookSource>> get allDisabledExplore async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      where: 'enabledExplore = 0',
      orderBy: 'customOrder',
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取所有有登录功能的书源
  Future<List<BookSource>> get allLogin async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      where: 'loginUrl IS NOT NULL AND loginUrl != \'\'',
    );
    return maps.map((map) => BookSource.fromJson(map)).toList();
  }

  /// 获取所有文本类型的已启用书源（部分信息）
  Future<List<BookSourcePart>> get allTextEnabledPart async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT bookSourceUrl, bookSourceName, bookSourceGroup, customOrder, 
             enabled, enabledExplore, lastUpdateTime, respondTime, weight
      FROM book_sources
      WHERE enabled = 1 AND bookSourceType = ${SourceType.book}
      ORDER BY customOrder
    ''');
    return _mapsToBookSourceParts(maps);
  }

  /// 获取所有未处理的分组列表
  Future<List<String>> get allGroupsUnProcessed async {
    return flowGroupsUnProcessed();
  }

  /// 获取已启用书源的未处理分组列表
  Future<List<String>> get allEnabledGroupsUnProcessed async {
    return flowEnabledGroupsUnProcessed();
  }

  // ==================== 单个查询 ====================

  /// 根据 key 获取书源
  Future<BookSource?> getBookSource(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      where: 'bookSourceUrl = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return BookSource.fromJson(maps.first);
  }

  /// 根据 key 获取书源（部分信息）
  Future<BookSourcePart?> getBookSourcePart(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'book_sources',
      columns: [
        'bookSourceUrl',
        'bookSourceName',
        'bookSourceGroup',
        'customOrder',
        'enabled',
        'enabledExplore',
        'lastUpdateTime',
        'respondTime',
        'weight',
      ],
      where: 'bookSourceUrl = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return BookSourcePart.fromJson(maps.first);
  }

  /// 获取书源总数
  Future<int> allCount() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT COUNT(*) FROM book_sources');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 检查书源是否存在
  Future<bool> has(String key) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT EXISTS(SELECT 1 FROM book_sources WHERE bookSourceUrl = ?)',
      [key],
    );
    return Sqflite.firstIntValue(result) == 1;
  }

  // ==================== 插入/更新/删除 ====================

  /// 插入书源（冲突时替换）
  Future<void> insert(BookSource bookSource) async {
    final db = await _dbHelper.database;
    await db.insert(
      'book_sources',
      bookSource.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入书源
  Future<void> insertBatch(List<BookSource> bookSources) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final bookSource in bookSources) {
      batch.insert(
        'book_sources',
        bookSource.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新书源
  Future<void> update(BookSource bookSource) async {
    final db = await _dbHelper.database;
    await db.update(
      'book_sources',
      bookSource.toJson(),
      where: 'bookSourceUrl = ?',
      whereArgs: [bookSource.bookSourceUrl],
    );
  }

  /// 批量更新书源
  Future<void> updateBatch(List<BookSource> bookSources) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final bookSource in bookSources) {
      batch.update(
        'book_sources',
        bookSource.toJson(),
        where: 'bookSourceUrl = ?',
        whereArgs: [bookSource.bookSourceUrl],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除书源
  Future<void> delete(BookSource bookSource) async {
    final db = await _dbHelper.database;
    await db.delete(
      'book_sources',
      where: 'bookSourceUrl = ?',
      whereArgs: [bookSource.bookSourceUrl],
    );
  }

  /// 根据 key 删除书源
  Future<void> deleteByKey(String key) async {
    final db = await _dbHelper.database;
    await db.delete(
      'book_sources',
      where: 'bookSourceUrl = ?',
      whereArgs: [key],
    );
  }

  /// 批量删除书源
  Future<void> deleteBatch(List<BookSourcePart> bookSources) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final bs in bookSources) {
      batch.delete(
        'book_sources',
        where: 'bookSourceUrl = ?',
        whereArgs: [bs.bookSourceUrl],
      );
    }
    await batch.commit(noResult: true);
  }

  // ==================== 排序相关 ====================

  /// 获取最小排序号
  Future<int?> get minOrder async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT MIN(customOrder) FROM book_sources',
    );
    return Sqflite.firstIntValue(result);
  }

  /// 获取最大排序号
  Future<int?> get maxOrder async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT MAX(customOrder) FROM book_sources',
    );
    return Sqflite.firstIntValue(result);
  }

  /// 检查是否有重复的排序号
  Future<bool> get hasDuplicateOrder async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('''
      SELECT EXISTS (
        SELECT 1 FROM book_sources 
        GROUP BY customOrder 
        HAVING COUNT(customOrder) > 1
      )
    ''');
    return Sqflite.firstIntValue(result) == 1;
  }

  // ==================== 批量操作 ====================

  /// 启用/禁用书源
  Future<void> enable(String bookSourceUrl, bool enable) async {
    final db = await _dbHelper.database;
    await db.update(
      'book_sources',
      {'enabled': enable ? 1 : 0},
      where: 'bookSourceUrl = ?',
      whereArgs: [bookSourceUrl],
    );
  }

  /// 批量启用/禁用书源
  Future<void> enableBatch(
    bool enable,
    List<BookSourcePart> bookSources,
  ) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final bs in bookSources) {
      batch.update(
        'book_sources',
        {'enabled': enable ? 1 : 0},
        where: 'bookSourceUrl = ?',
        whereArgs: [bs.bookSourceUrl],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 启用/禁用发现功能
  Future<void> enableExplore(String bookSourceUrl, bool enable) async {
    final db = await _dbHelper.database;
    await db.update(
      'book_sources',
      {'enabledExplore': enable ? 1 : 0},
      where: 'bookSourceUrl = ?',
      whereArgs: [bookSourceUrl],
    );
  }

  /// 批量启用/禁用发现功能
  Future<void> enableExploreBatch(
    bool enable,
    List<BookSourcePart> bookSources,
  ) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final bs in bookSources) {
      batch.update(
        'book_sources',
        {'enabledExplore': enable ? 1 : 0},
        where: 'bookSourceUrl = ?',
        whereArgs: [bs.bookSourceUrl],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新排序号
  Future<void> upOrder(String bookSourceUrl, int customOrder) async {
    final db = await _dbHelper.database;
    await db.update(
      'book_sources',
      {'customOrder': customOrder},
      where: 'bookSourceUrl = ?',
      whereArgs: [bookSourceUrl],
    );
  }

  /// 批量更新排序号
  Future<void> upOrderBatch(List<BookSourcePart> bookSources) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final bs in bookSources) {
      batch.update(
        'book_sources',
        {'customOrder': bs.customOrder},
        where: 'bookSourceUrl = ?',
        whereArgs: [bs.bookSourceUrl],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新单个书源排序号
  Future<void> upOrderSingle(BookSourcePart bookSource) async {
    await upOrder(bookSource.bookSourceUrl, bookSource.customOrder);
  }

  /// 更新分组
  Future<void> upGroup(String bookSourceUrl, String bookSourceGroup) async {
    final db = await _dbHelper.database;
    await db.update(
      'book_sources',
      {'bookSourceGroup': bookSourceGroup},
      where: 'bookSourceUrl = ?',
      whereArgs: [bookSourceUrl],
    );
  }

  /// 批量更新分组
  Future<void> upGroupBatch(List<BookSourcePart> bookSources) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final bs in bookSources) {
      if (bs.bookSourceGroup != null) {
        batch.update(
          'book_sources',
          {'bookSourceGroup': bs.bookSourceGroup},
          where: 'bookSourceUrl = ?',
          whereArgs: [bs.bookSourceUrl],
        );
      }
    }
    await batch.commit(noResult: true);
  }

  // ==================== 辅助方法 ====================

  /// 将 Map 列表转换为 BookSourcePart 列表
  List<BookSourcePart> _mapsToBookSourceParts(List<Map<String, dynamic>> maps) {
    return maps.map((map) {
      // 计算 hasLoginUrl 和 hasExploreUrl
      final loginUrl = map['loginUrl'] as String?;
      final exploreUrl = map['exploreUrl'] as String?;

      return BookSourcePart(
        bookSourceUrl: map['bookSourceUrl'] as String? ?? '',
        bookSourceName: map['bookSourceName'] as String? ?? '',
        bookSourceGroup: map['bookSourceGroup'] as String?,
        customOrder: map['customOrder'] as int? ?? 0,
        enabled: (map['enabled'] as int? ?? 1) == 1,
        enabledExplore: (map['enabledExplore'] as int? ?? 1) == 1,
        hasLoginUrl: loginUrl != null && loginUrl.trim().isNotEmpty,
        lastUpdateTime: map['lastUpdateTime'] as int? ?? 0,
        respondTime: map['respondTime'] as int? ?? 180000,
        weight: map['weight'] as int? ?? 0,
        hasExploreUrl: exploreUrl != null && exploreUrl.trim().isNotEmpty,
      );
    }).toList();
  }
}
