import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/bookmark.dart';

/// 书签数据访问对象 - 对应原 Android 项目的 BookmarkDao.kt
class BookmarkDao {
  static final BookmarkDao instance = BookmarkDao._();
  BookmarkDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 获取所有书签
  Future<List<Bookmark>> getAll() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'bookmarks',
      orderBy: 'bookName COLLATE LOCALIZED, bookAuthor COLLATE LOCALIZED, chapterIndex, chapterPos',
    );
    return List.generate(maps.length, (i) => Bookmark.fromJson(maps[i]));
  }

  /// 根据书籍获取书签
  Future<List<Bookmark>> getByBook(String bookName, String bookAuthor) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'bookmarks',
      where: 'bookName = ? AND bookAuthor = ?',
      whereArgs: [bookName, bookAuthor],
      orderBy: 'chapterIndex',
    );
    return List.generate(maps.length, (i) => Bookmark.fromJson(maps[i]));
  }

  /// 搜索书签
  Future<List<Bookmark>> search(String bookName, String bookAuthor, String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'bookmarks',
      where: 'bookName = ? AND bookAuthor = ? AND (chapterName LIKE ? OR content LIKE ?)',
      whereArgs: [bookName, bookAuthor, '%$key%', '%$key%'],
      orderBy: 'chapterIndex',
    );
    return List.generate(maps.length, (i) => Bookmark.fromJson(maps[i]));
  }

  /// 插入书签
  Future<void> insert(Bookmark bookmark) async {
    final db = await _dbHelper.database;
    await db.insert(
      'bookmarks',
      bookmark.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入书签
  Future<void> insertAll(List<Bookmark> bookmarks) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final bookmark in bookmarks) {
      batch.insert(
        'bookmarks',
        bookmark.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新书签
  Future<void> update(Bookmark bookmark) async {
    final db = await _dbHelper.database;
    await db.update(
      'bookmarks',
      bookmark.toJson(),
      where: 'time = ?',
      whereArgs: [bookmark.time],
    );
  }

  /// 删除书签
  Future<void> delete(Bookmark bookmark) async {
    final db = await _dbHelper.database;
    await db.delete(
      'bookmarks',
      where: 'time = ?',
      whereArgs: [bookmark.time],
    );
  }

  /// 批量删除书签
  Future<void> deleteAll(List<Bookmark> bookmarks) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final bookmark in bookmarks) {
      batch.delete(
        'bookmarks',
        where: 'time = ?',
        whereArgs: [bookmark.time],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 流式获取所有书签（对应原项目 flowAll）
  /// 注意：sqflite 不支持原生流，这里使用轮询方式模拟
  Stream<List<Bookmark>> watchAll() async* {
    while (true) {
      try {
        final bookmarks = await getAll();
        yield bookmarks;
      } catch (e) {
        // 忽略错误，继续下一次轮询
      }
      // 每秒轮询一次
      await Future.delayed(const Duration(seconds: 1));
    }
  }

  /// 流式获取指定书籍的书签（对应原项目 flowByBook）
  Stream<List<Bookmark>> flowByBook(String bookName, String bookAuthor) async* {
    while (true) {
      try {
        final bookmarks = await getByBook(bookName, bookAuthor);
        yield bookmarks;
      } catch (e) {
        // 忽略错误，继续下一次轮询
      }
      // 每秒轮询一次
      await Future.delayed(const Duration(seconds: 1));
    }
  }
}
