import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/search_keyword.dart';

/// 搜索关键词数据访问对象 - 对应原 Android 项目的 SearchKeywordDao.kt
class SearchKeywordDao {
  static final SearchKeywordDao instance = SearchKeywordDao._();
  SearchKeywordDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 获取所有搜索关键词
  Future<List<SearchKeyword>> get all async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query('searchKeywords');
    return List.generate(maps.length, (i) => SearchKeyword.fromJson(maps[i]));
  }

  /// 按使用次数排序（Flow版本）
  Future<List<SearchKeyword>> flowByUsage() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'searchKeywords',
      orderBy: 'usage DESC',
    );
    return List.generate(maps.length, (i) => SearchKeyword.fromJson(maps[i]));
  }

  /// 按使用时间排序（Flow版本）
  Future<List<SearchKeyword>> flowByTime() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'searchKeywords',
      orderBy: 'lastUseTime DESC',
    );
    return List.generate(maps.length, (i) => SearchKeyword.fromJson(maps[i]));
  }

  /// 搜索关键词（Flow版本）
  Future<List<SearchKeyword>> flowSearch(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'searchKeywords',
      where: 'word LIKE ?',
      whereArgs: ['%$key%'],
      orderBy: 'usage DESC',
    );
    return List.generate(maps.length, (i) => SearchKeyword.fromJson(maps[i]));
  }

  /// 根据关键词获取
  Future<SearchKeyword?> get(String word) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'searchKeywords',
      where: 'word = ?',
      whereArgs: [word],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return SearchKeyword.fromJson(maps.first);
  }

  /// 插入或更新搜索关键词
  Future<void> insert(SearchKeyword keyword) async {
    final db = await _dbHelper.database;
    await db.insert(
      'searchKeywords',
      keyword.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入搜索关键词
  Future<void> insertAll(List<SearchKeyword> keywords) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final keyword in keywords) {
      batch.insert(
        'searchKeywords',
        keyword.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除搜索关键词
  Future<void> delete(SearchKeyword keyword) async {
    final db = await _dbHelper.database;
    await db.delete(
      'searchKeywords',
      where: 'word = ?',
      whereArgs: [keyword.word],
    );
  }

  /// 批量删除搜索关键词
  Future<void> deleteBatch(List<SearchKeyword> keywords) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final keyword in keywords) {
      batch.delete(
        'searchKeywords',
        where: 'word = ?',
        whereArgs: [keyword.word],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 清空所有搜索历史
  Future<void> clearAll() async {
    final db = await _dbHelper.database;
    await db.delete('searchKeywords');
  }
}
