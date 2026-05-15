import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import 'package:legado_flutter/constants/constants.dart';
import '../entities/book.dart';

/// 书籍数据访问对象 - 对应原 Android 项目的 BookDao.kt
class BookDao {
  static final BookDao instance = BookDao._();
  BookDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 获取所有书籍（按阅读时间倒序）
  Future<List<Book>> getAll() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'books',
      orderBy: 'durChapterTime DESC',
    );
    return List.generate(maps.length, (i) => Book.fromJson(maps[i]));
  }

  /// 根据 URL 获取书籍
  Future<Book?> getByUrl(String bookUrl) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'books',
      where: 'bookUrl = ?',
      whereArgs: [bookUrl],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Book.fromJson(maps.first);
  }

  /// 根据书名和作者获取书籍
  Future<Book?> getByNameAuthor(String name, String author) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'books',
      where: 'name = ? AND author = ?',
      whereArgs: [name, author],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Book.fromJson(maps.first);
  }

  /// 根据文件名获取书籍
  Future<Book?> getByFileName(String fileName) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'books',
      where: 'originName = ?',
      whereArgs: [fileName],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Book.fromJson(maps.first);
  }

  /// 根据书名和来源获取书籍（对应原项目 getBookByOrigin）
  Future<Book?> getBookByOrigin(String name, String origin) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'books',
      where: 'name = ? AND origin = ?',
      whereArgs: [name, origin],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Book.fromJson(maps.first);
  }

  /// 根据书名列表查找
  Future<List<Book>> findByName(List<String> names) async {
    if (names.isEmpty) return [];
    final db = await _dbHelper.database;
    final placeholders = List.filled(names.length, '?').join(',');
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT * FROM books WHERE name IN ($placeholders)',
      names.cast<Object>().toList(),
    );
    return List.generate(maps.length, (i) => Book.fromJson(maps[i]));
  }

  /// 根据分组获取书籍
  Future<List<Book>> getByGroup(int group) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT * FROM books WHERE (`group` & ?) > 0',
      [group],
    );
    return List.generate(maps.length, (i) => Book.fromJson(maps[i]));
  }

  /// 获取网络书籍（非本地）
  Future<List<Book>> getWebBooks() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT * FROM books WHERE type & ${BookType.local} = 0',
    );
    return List.generate(maps.length, (i) => Book.fromJson(maps[i]));
  }

  /// 获取有声书籍
  Future<List<Book>> getAudioBooks() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT * FROM books WHERE type & ${BookType.audio} > 0',
    );
    return List.generate(maps.length, (i) => Book.fromJson(maps[i]));
  }

  /// 获取本地书籍
  Future<List<Book>> getLocalBooks() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT * FROM books WHERE type & ${BookType.local} > 0',
    );
    return List.generate(maps.length, (i) => Book.fromJson(maps[i]));
  }

  /// 获取需要更新的书籍（非本地且可以更新）
  ///
  /// 对应原项目: BookDao.kt Line 109-110 (hasUpdateBooks)
  Future<List<Book>> getHasUpdateBooks() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT * FROM books WHERE type & ${BookType.local} = 0 AND canUpdate = 1',
    );
    return List.generate(maps.length, (i) => Book.fromJson(maps[i]));
  }

  /// 获取最后阅读的书籍
  Future<Book?> getLastReadBook() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT * FROM books WHERE type & ${BookType.text} > 0 ORDER BY durChapterTime DESC LIMIT 1',
    );
    if (maps.isEmpty) return null;
    return Book.fromJson(maps.first);
  }

  /// 获取所有书籍URL
  Future<List<String>> getAllBookUrls() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'books',
      columns: ['bookUrl'],
    );
    return maps.map((m) => m['bookUrl'] as String).toList();
  }

  /// 获取书籍总数
  Future<int> getAllBookCount() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM books');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 获取最小排序值
  Future<int> getMinOrder() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT MIN(`order`) as minOrder FROM books',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 检查书籍是否存在（对应原项目 Line 137: fun has(name: String, author: String): Boolean）
  Future<bool> has(String name, String author) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM books WHERE name = ? AND author = ?',
      [name, author],
    );
    final count = Sqflite.firstIntValue(result) ?? 0;
    return count > 0;
  }

  /// 获取最大排序值
  Future<int> getMaxOrder() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT MAX(`order`) as maxOrder FROM books',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 搜索书籍
  Future<List<Book>> search(String key) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'books',
      where: 'name LIKE ? OR author LIKE ?',
      whereArgs: ['%$key%', '%$key%'],
    );
    return List.generate(maps.length, (i) => Book.fromJson(maps[i]));
  }

  /// 检查书籍是否存在（通过URL）
  Future<bool> hasByUrl(String bookUrl) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT EXISTS(SELECT 1 FROM books WHERE bookUrl = ?) as exists',
      [bookUrl],
    );
    final value = result.first['exists'];
    return value == 1 || value == true;
  }

  /// 检查书籍是否存在（通过书名和作者）
  Future<bool> hasByNameAuthor(String name, String author) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT EXISTS(SELECT 1 FROM books WHERE name = ? AND author = ?) as exists',
      [name, author],
    );
    final value = result.first['exists'];
    return value == 1 || value == true;
  }

  /// 检查文件是否存在
  Future<bool> hasFile(String fileName) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      '''
      SELECT EXISTS(SELECT 1 FROM books 
        WHERE type & 2 > 0 
        AND (originName = ? OR (origin != 'local:' AND origin LIKE ?))) as exists
      ''',
      [fileName, '%$fileName%'],
    );
    final value = result.first['exists'];
    return value == 1 || value == true;
  }

  /// 获取最小 order 值（对应原项目 Line 127-128: val minOrder: Int）
  Future<int> get minOrder async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT MIN(`order`) as minOrder FROM books',
    );
    final value = result.first['minOrder'];
    return value as int? ?? 0;
  }

  /// 获取最大 order 值（对应原项目 Line 130-131: val maxOrder: Int）
  Future<int> get maxOrder async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT MAX(`order`) as maxOrder FROM books',
    );
    final value = result.first['maxOrder'];
    return value as int? ?? 0;
  }

  /// 插入书籍
  Future<void> insert(Book book) async {
    final db = await _dbHelper.database;
    await db.insert(
      'books',
      book.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入书籍
  Future<void> insertAll(List<Book> books) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final book in books) {
      batch.insert(
        'books',
        book.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新书籍
  Future<void> update(Book book) async {
    final db = await _dbHelper.database;
    await db.update(
      'books',
      book.toJson(),
      where: 'bookUrl = ?',
      whereArgs: [book.bookUrl],
    );
  }

  /// 批量更新书籍
  Future<void> updateAll(List<Book> books) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final book in books) {
      batch.update(
        'books',
        book.toJson(),
        where: 'bookUrl = ?',
        whereArgs: [book.bookUrl],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除书籍
  Future<void> delete(Book book) async {
    final db = await _dbHelper.database;
    await db.delete('books', where: 'bookUrl = ?', whereArgs: [book.bookUrl]);
  }

  /// 批量删除书籍
  Future<void> deleteAll(List<Book> books) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final book in books) {
      batch.delete('books', where: 'bookUrl = ?', whereArgs: [book.bookUrl]);
    }
    await batch.commit(noResult: true);
  }

  /// 替换书籍（删除旧书，插入新书）
  Future<void> replace(Book oldBook, Book newBook) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    batch.delete('books', where: 'bookUrl = ?', whereArgs: [oldBook.bookUrl]);
    batch.insert(
      'books',
      newBook.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await batch.commit(noResult: true);
  }

  /// 更新阅读进度
  Future<void> updateProgress(String bookUrl, int pos) async {
    final db = await _dbHelper.database;
    await db.update(
      'books',
      {'durChapterPos': pos},
      where: 'bookUrl = ?',
      whereArgs: [bookUrl],
    );
  }

  /// 更新分组
  Future<void> updateGroup(int oldGroupId, int newGroupId) async {
    final db = await _dbHelper.database;
    await db.rawUpdate('UPDATE books SET `group` = ? WHERE `group` = ?', [
      newGroupId,
      oldGroupId,
    ]);
  }

  /// 移除分组
  Future<void> removeGroup(int group) async {
    final db = await _dbHelper.database;
    await db.rawUpdate(
      'UPDATE books SET `group` = `group` - ? WHERE `group` & ? > 0',
      [group, group],
    );
  }

  /// 删除不在书架的书籍
  Future<void> deleteNotShelfBook() async {
    final db = await _dbHelper.database;
    await db.rawDelete(
      'DELETE FROM books WHERE type & ${BookType.notShelf} > 0',
    );
  }
}
