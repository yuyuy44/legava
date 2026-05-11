import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/rss_read_record.dart';

/// RSS阅读记录数据访问对象 - 对应原 Android 项目的 RssReadRecordDao.kt
class RssReadRecordDao {
  static final RssReadRecordDao instance = RssReadRecordDao._();
  RssReadRecordDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  // ==================== 查询方法 ====================

  /// 获取所有阅读记录（按阅读时间降序）
  Future<List<RssReadRecord>> getRecords() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'rssReadRecords',
      orderBy: 'readTime DESC',
    );
    return maps.map((map) => RssReadRecord.fromJson(map)).toList();
  }

  /// 获取阅读记录总数
  Future<int> get countRecords async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT COUNT(1) FROM rssReadRecords');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ==================== 插入方法 ====================

  /// 插入阅读记录（冲突时忽略）
  Future<void> insertRecord(RssReadRecord record) async {
    final db = await _dbHelper.database;
    await db.insert(
      'rssReadRecords',
      record.toJson(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// 批量插入阅读记录（冲突时忽略）
  Future<void> insertRecordBatch(List<RssReadRecord> records) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final record in records) {
      batch.insert(
        'rssReadRecords',
        record.toJson(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  // ==================== 删除方法 ====================

  /// 删除所有阅读记录
  Future<void> deleteAllRecord() async {
    final db = await _dbHelper.database;
    await db.delete('rssReadRecords');
  }

  /// 删除单个阅读记录
  Future<void> deleteRecord(String record) async {
    final db = await _dbHelper.database;
    await db.delete(
      'rssReadRecords',
      where: 'record = ?',
      whereArgs: [record],
    );
  }
}
