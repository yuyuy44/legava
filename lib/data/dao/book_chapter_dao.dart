import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/book_chapter.dart';

/// 章节数据访问对象 - 对应原 Android 项目的 BookChapterDao.kt
class BookChapterDao {
  static final BookChapterDao instance = BookChapterDao._();
  BookChapterDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 搜索章节（支持关键词）
  Future<List<BookChapter>> search(String bookUrl, String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'chapters',
      where: 'bookUrl = ? AND title LIKE ?',
      whereArgs: [bookUrl, '%$key%'],
      orderBy: '`index`',
    );
    return List.generate(maps.length, (i) => BookChapter.fromJson(maps[i]));
  }

  /// 搜索章节（指定范围）
  Future<List<BookChapter>> searchWithRange(
    String bookUrl,
    String key,
    int start,
    int end,
  ) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'chapters',
      where: 'bookUrl = ? AND `index` >= ? AND `index` <= ? AND title LIKE ?',
      whereArgs: [bookUrl, start, end, '%$key%'],
      orderBy: '`index`',
    );
    return List.generate(maps.length, (i) => BookChapter.fromJson(maps[i]));
  }

  /// 获取所有章节
  Future<List<BookChapter>> getChapterList(String bookUrl) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'chapters',
      where: 'bookUrl = ?',
      whereArgs: [bookUrl],
      orderBy: '`index`',
    );
    return List.generate(maps.length, (i) => BookChapter.fromJson(maps[i]));
  }

  /// 获取指定范围的章节
  Future<List<BookChapter>> getChapterListWithRange(
    String bookUrl,
    int start,
    int end,
  ) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'chapters',
      where: 'bookUrl = ? AND `index` >= ? AND `index` <= ?',
      whereArgs: [bookUrl, start, end],
      orderBy: '`index`',
    );
    return List.generate(maps.length, (i) => BookChapter.fromJson(maps[i]));
  }

  /// 根据索引获取章节
  Future<BookChapter?> getChapterByIndex(String bookUrl, int index) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'chapters',
      where: 'bookUrl = ? AND `index` = ?',
      whereArgs: [bookUrl, index],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return BookChapter.fromJson(maps.first);
  }

  /// 根据标题获取章节
  Future<BookChapter?> getChapterByTitle(String bookUrl, String title) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'chapters',
      where: 'bookUrl = ? AND title = ?',
      whereArgs: [bookUrl, title],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return BookChapter.fromJson(maps.first);
  }

  /// 获取章节数量
  Future<int> getChapterCount(String bookUrl) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT COUNT(url) as count FROM chapters WHERE bookUrl = ?',
      [bookUrl],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 插入章节
  Future<void> insert(BookChapter chapter) async {
    final db = await _dbHelper.database;
    await db.insert(
      'chapters',
      chapter.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入章节
  Future<void> insertAll(List<BookChapter> chapters) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final chapter in chapters) {
      batch.insert(
        'chapters',
        chapter.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新章节
  Future<void> update(BookChapter chapter) async {
    final db = await _dbHelper.database;
    await db.update(
      'chapters',
      chapter.toJson(),
      where: 'url = ?',
      whereArgs: [chapter.url],
    );
  }

  /// 删除书籍的所有章节
  Future<void> deleteByBook(String bookUrl) async {
    final db = await _dbHelper.database;
    await db.delete(
      'chapters',
      where: 'bookUrl = ?',
      whereArgs: [bookUrl],
    );
  }

  /// 更新章节字数
  Future<void> updateWordCount(String bookUrl, String url, String wordCount) async {
    final db = await _dbHelper.database;
    await db.update(
      'chapters',
      {'wordCount': wordCount},
      where: 'bookUrl = ? AND url = ?',
      whereArgs: [bookUrl, url],
    );
  }
}
