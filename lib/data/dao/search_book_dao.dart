import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/search_book.dart';

/// 搜索书籍数据访问对象 - 对应原 Android 项目的 SearchBookDao.kt
class SearchBookDao {
  static final SearchBookDao instance = SearchBookDao._();
  SearchBookDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 根据URL获取搜索结果
  Future<SearchBook?> getSearchBook(String bookUrl) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'searchBooks',
      where: 'bookUrl = ?',
      whereArgs: [bookUrl],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return SearchBook.fromJson(maps.first);
  }

  /// 根据书名和作者获取第一个结果
  Future<SearchBook?> getFirstByNameAuthor(String name, String author) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM searchBooks 
      WHERE name = ? AND author LIKE ? 
      AND origin IN (SELECT bookSourceUrl FROM bookSources) 
      ORDER BY originOrder 
      LIMIT 1
      ''',
      [name, '%$author%'],
    );
    if (maps.isEmpty) return null;
    return SearchBook.fromJson(maps.first);
  }

  /// 根据分组换源
  Future<List<SearchBook>> changeSourceByGroup(
    String name,
    String author,
    String sourceGroup,
  ) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT t1.name, t1.author, t1.origin, t1.originName, t1.coverUrl, t1.bookUrl, 
        t1.type, t1.time, t1.intro, t1.kind, t1.latestChapterTitle, t1.tocUrl, t1.variable, 
        t1.wordCount, t2.customOrder as originOrder, t1.chapterWordCountText, t1.respondTime, t1.chapterWordCount
      FROM searchBooks as t1 
      INNER JOIN bookSources as t2 ON t1.origin = t2.bookSourceUrl 
      WHERE t1.name = ? AND t1.author LIKE ? 
        AND t2.enabled = 1 AND t2.bookSourceGroup LIKE ?
      ORDER BY t2.customOrder
      ''',
      [name, '%$author%', '%$sourceGroup%'],
    );
    return List.generate(maps.length, (i) => SearchBook.fromJson(maps[i]));
  }

  /// 搜索换源
  Future<List<SearchBook>> changeSourceSearch(
    String name,
    String author,
    String key,
    String sourceGroup,
  ) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT t1.name, t1.author, t1.origin, t1.originName, t1.coverUrl, t1.bookUrl, 
        t1.type, t1.time, t1.intro, t1.kind, t1.latestChapterTitle, t1.tocUrl, t1.variable, 
        t1.wordCount, t2.customOrder as originOrder, t1.chapterWordCountText, t1.respondTime, t1.chapterWordCount
      FROM searchBooks as t1 
      INNER JOIN bookSources as t2 ON t1.origin = t2.bookSourceUrl 
      WHERE t1.name = ? AND t1.author LIKE ?
        AND t2.bookSourceGroup LIKE ?
        AND (originName LIKE ? OR t1.latestChapterTitle LIKE ?)
        AND t2.enabled = 1 
      ORDER BY t2.customOrder
      ''',
      [name, '%$author%', '%$sourceGroup%', '%$key%', '%$key%'],
    );
    return List.generate(maps.length, (i) => SearchBook.fromJson(maps[i]));
  }

  /// 获取启用且有封面的搜索结果
  Future<List<SearchBook>> getEnableHasCover(String name, String author) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT t1.name, t1.author, t1.origin, t1.originName, t1.coverUrl, t1.bookUrl, 
        t1.type, t1.time, t1.intro, t1.kind, t1.latestChapterTitle, t1.tocUrl, t1.variable, 
        t1.wordCount, t2.customOrder as originOrder, t1.chapterWordCountText, t1.respondTime, t1.chapterWordCount
      FROM searchBooks as t1 
      INNER JOIN bookSources as t2 ON t1.origin = t2.bookSourceUrl 
      WHERE t1.name = ? AND t1.author = ? 
        AND t1.coverUrl IS NOT NULL AND t1.coverUrl <> '' 
        AND t2.enabled = 1
      ORDER BY t2.customOrder
      ''',
      [name, author],
    );
    return List.generate(maps.length, (i) => SearchBook.fromJson(maps[i]));
  }

  /// 插入搜索结果
  Future<void> insert(SearchBook searchBook) async {
    final db = await _dbHelper.database;
    await db.insert(
      'searchBooks',
      searchBook.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入搜索结果
  Future<List<int>> insertAll(List<SearchBook> searchBooks) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final book in searchBooks) {
      batch.insert(
        'searchBooks',
        book.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    final results = await batch.commit();
    return results.whereType<int>().toList();
  }

  /// 清除指定书籍的搜索结果
  Future<void> clear(String name, String author) async {
    final db = await _dbHelper.database;
    await db.delete(
      'searchBooks',
      where: 'name = ? AND author = ?',
      whereArgs: [name, author],
    );
  }

  /// 清除过期的搜索结果
  Future<void> clearExpired(int time) async {
    final db = await _dbHelper.database;
    await db.delete('searchBooks', where: 'time < ?', whereArgs: [time]);
  }

  /// 更新搜索结果
  Future<void> update(SearchBook searchBook) async {
    final db = await _dbHelper.database;
    await db.update(
      'searchBooks',
      searchBook.toJson(),
      where: 'bookUrl = ?',
      whereArgs: [searchBook.bookUrl],
    );
  }

  /// 删除搜索结果
  Future<void> delete(SearchBook searchBook) async {
    final db = await _dbHelper.database;
    await db.delete(
      'searchBooks',
      where: 'bookUrl = ?',
      whereArgs: [searchBook.bookUrl],
    );
  }

  /// 根据书籍 URL 删除所有搜索结果（对应原项目 deleteByBook）
  Future<void> deleteByBook(String bookUrl) async {
    final db = await _dbHelper.database;
    await db.delete('searchBooks', where: 'bookUrl = ?', whereArgs: [bookUrl]);
  }
}
