import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/read_record.dart';
import '../entities/read_record_show.dart';

/// 阅读记录数据访问对象 - 对应原 Android 项目的 ReadRecordDao.kt
class ReadRecordDao {
  static final ReadRecordDao instance = ReadRecordDao._();
  ReadRecordDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 获取所有阅读记录
  Future<List<ReadRecord>> getAll() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query('readRecord');
    return List.generate(maps.length, (i) => ReadRecord.fromJson(maps[i]));
  }

  /// 获取所有阅读记录展示（按书名分组统计）
  Future<List<ReadRecordShow>> getAllShow() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT bookName, SUM(readTime) as readTime, MAX(lastRead) as lastRead 
      FROM readRecord 
      GROUP BY bookName 
      ORDER BY bookName COLLATE LOCALIZED
      ''',
    );
    return List.generate(maps.length, (i) => ReadRecordShow.fromJson(maps[i]));
  }

  /// 获取总阅读时间
  Future<int> getAllTime() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT SUM(readTime) as totalTime FROM readRecord');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 搜索阅读记录
  Future<List<ReadRecordShow>> search(String searchKey) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT bookName, SUM(readTime) as readTime, MAX(lastRead) as lastRead 
      FROM readRecord 
      WHERE bookName LIKE ?
      GROUP BY bookName 
      ORDER BY bookName COLLATE LOCALIZED
      ''',
      ['%$searchKey%'],
    );
    return List.generate(maps.length, (i) => ReadRecordShow.fromJson(maps[i]));
  }

  /// 获取某本书的阅读时间
  Future<int?> getReadTime(String bookName) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT SUM(readTime) as totalTime FROM readRecord WHERE bookName = ?',
      [bookName],
    );
    return Sqflite.firstIntValue(result);
  }

  /// 获取指定设备的阅读时间
  Future<int?> getReadTimeByDevice(String deviceId, String bookName) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      'SELECT readTime FROM readRecord WHERE deviceId = ? AND bookName = ?',
      [deviceId, bookName],
    );
    if (result.isEmpty) return null;
    return result.first['readTime'] as int?;
  }

  /// 插入阅读记录
  Future<void> insert(ReadRecord record) async {
    final db = await _dbHelper.database;
    await db.insert(
      'readRecord',
      record.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入阅读记录
  Future<void> insertAll(List<ReadRecord> records) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final record in records) {
      batch.insert(
        'readRecord',
        record.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新阅读记录
  Future<void> update(ReadRecord record) async {
    final db = await _dbHelper.database;
    await db.update(
      'readRecord',
      record.toJson(),
      where: 'deviceId = ? AND bookName = ?',
      whereArgs: [record.deviceId, record.bookName],
    );
  }

  /// 删除阅读记录
  Future<void> delete(ReadRecord record) async {
    final db = await _dbHelper.database;
    await db.delete(
      'readRecord',
      where: 'deviceId = ? AND bookName = ?',
      whereArgs: [record.deviceId, record.bookName],
    );
  }

  /// 清空所有阅读记录
  Future<void> clear() async {
    final db = await _dbHelper.database;
    await db.delete('readRecord');
  }

  /// 根据书名删除阅读记录
  Future<void> deleteByName(String bookName) async {
    final db = await _dbHelper.database;
    await db.delete(
      'readRecord',
      where: 'bookName = ?',
      whereArgs: [bookName],
    );
  }
}
