/// ReadRecordDao - 使用 Drift ORM 实现
///
/// 对应原项目的 ReadRecordDao.kt
library;

import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/read_record.dart' as rr;
import '../entities/read_record_show.dart' as rrs;

part 'read_record_dao.g.dart';

/// ReadRecordDao 使用 Drift 实现
@DriftAccessor(tables: [ReadRecords])
class ReadRecordDao extends DatabaseAccessor<AppDatabase>
    with _$ReadRecordDaoMixin {
  ReadRecordDao(super.db);

  // ==================== 查询方法 ====================

  /// 获取所有阅读记录（对应原项目 val all）
  ///
  /// 对应原项目 ReadRecordDao.kt Line 11:
  /// @get:Query("select * from readRecord")
  /// val all: List< ReadRecord >
  Future<List<rr.ReadRecord>> get all async {
    // 对应原项目 ReadRecordDao.kt Line 10-11
    // select * from readRecord
    final rows = await select(readRecords).get();
    return rows.map((row) => _mapToReadRecord(row)).toList();
  }

  /// 获取所有阅读记录展示数据
  ///对应原项目 ReadRecordDao.kt - val allShow:List< ReadRecordShow >
  Future<List<rrs.ReadRecordShow>> get allShow async {
    final result = await customSelect(
      '''
      SELECT book_name, SUM(read_time) as read_time, MAX(last_read) as last_read
      FROM read_records
      GROUP BY book_name
      ORDER BY book_name COLLATE NOCASE
      ''',
      readsFrom: {readRecords},
    ).get();

    return result.map((row) {
      return rrs.ReadRecordShow(
        bookName: row.data['book_name'] as String,
        readTime: row.data['read_time'] as int? ?? 0,
        lastRead: row.data['last_read'] as int? ?? 0,
      );
    }).toList();
  }

  /// 获取总阅读时间
  ///对应原项目 ReadRecordDao.kt - val allTime:Long
  Future<int> get allTime async {
    final result = await customSelect(
      'SELECT COALESCE(SUM(read_time), 0) as totalTime FROM read_records',
      readsFrom: {readRecords},
    ).getSingle();

    return result.data['totalTime'] as int? ?? 0;
  }

  /// 搜索阅读记录（对应原项目 search）
  Future<List<rrs.ReadRecordShow>> search(String searchKey) async {
    // 对应原项目 ReadRecordDao.kt Line 25-33
    // select bookName, sum(readTime) as readTime, max(lastRead) as lastRead
    // from readRecord
    // where bookName like '%' || :searchKey || '%'
    // group by bookName
    // order by bookName collate localized
    final result = await customSelect(
      '''
      SELECT book_name, SUM(read_time) as read_time, MAX(last_read) as last_read
      FROM read_records
      WHERE book_name LIKE ?
      GROUP BY book_name
      ORDER BY book_name COLLATE NOCASE
      ''',
      variables: [Variable.withString('%$searchKey%')],
      readsFrom: {readRecords},
    ).get();

    return result.map((row) {
      return rrs.ReadRecordShow(
        bookName: row.data['book_name'] as String,
        readTime: row.data['read_time'] as int? ?? 0,
        lastRead: row.data['last_read'] as int? ?? 0,
      );
    }).toList();
  }

  /// 获取阅读时间（对应原项目 getReadTime）
  ///
  /// 支持两种调用方式：
  /// - 单参数：getReadTime(bookName: '书名') → 获取总阅读时间（SUM）
  /// - 双参数：getReadTime(deviceId: '设备ID', bookName: '书名') → 获取单条记录阅读时间
  Future<int?> getReadTime({required String bookName, String? deviceId}) async {
    if (deviceId != null) {
      // 双参数模式：获取单条记录的阅读时间
      // 对应原项目 ReadRecordDao.kt Line 38-39
      // select readTime from readRecord where deviceId = :androidId and bookName = :bookName
      final row =
          await (select(readRecords)..where(
                (t) =>
                    t.deviceId.equals(deviceId) & t.bookName.equals(bookName),
              ))
              .getSingleOrNull();
      return row?.readTime;
    } else {
      // 单参数模式：获取总阅读时间
      // 对应原项目 ReadRecordDao.kt Line 35-36
      // select sum(readTime) from readRecord where bookName = :bookName
      final result = await customSelect(
        'SELECT SUM(read_time) as totalTime FROM read_records WHERE book_name = ?',
        variables: [Variable.withString(bookName)],
        readsFrom: {readRecords},
      ).getSingleOrNull();

      if (result == null) {
        return null;
      }

      final totalTime = result.data['totalTime'];
      if (totalTime is int) {
        return totalTime;
      }
      return null;
    }
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入阅读记录（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertReadRecord(record: record1)
  /// - 批量插入：insertReadRecord(recordList: [record1, record2])
  /// - 同时传入：insertReadRecord(record: r1, recordList: [r2, r3]) - 都执行
  Future<void> insertReadRecord({
    rr.ReadRecord? record,
    List<rr.ReadRecord>? recordList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg）
    await transaction(() async {
      if (record != null) {
        await into(readRecords).insert(
          _readRecordToCompanion(record),
          mode: InsertMode.insertOrReplace,
        );
      }

      if (recordList != null && recordList.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            readRecords,
            recordList.map((item) => _readRecordToCompanion(item)).toList(),
          );
        });
      }
    });
  }

  /// 更新阅读记录（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateReadRecord(record: record1)
  /// - 批量更新：updateReadRecord(recordList: [record1, record2])
  /// - 同时传入：updateReadRecord(record: r1, recordList: [r2, r3]) - 都执行
  Future<void> updateReadRecord({
    rr.ReadRecord? record,
    List<rr.ReadRecord>? recordList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (record != null) {
        await (update(readRecords)
              ..where((t) =>
                  t.deviceId.equals(record.deviceId) &
                  t.bookName.equals(record.bookName)))
            .write(ReadRecordsCompanion(
          readTime: Value(record.readTime),
          lastRead: Value(record.lastRead),
        ));
      }

      if (recordList != null && recordList.isNotEmpty) {
        await batch((b) {
          for (final item in recordList) {
            b.update(
              readRecords,
              ReadRecordsCompanion(
                readTime: Value(item.readTime),
                lastRead: Value(item.lastRead),
              ),
              where: (tbl) => tbl.deviceId.equals(item.deviceId) & tbl.bookName.equals(item.bookName),
            );
          }
        });
      }
    });
  }

  /// 删除阅读记录（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteReadRecord(record: record1)
  /// - 批量删除：deleteReadRecord(recordList: [record1, record2])
  /// - 同时传入：deleteReadRecord(record: r1, recordList: [r2, r3]) - 都执行
  Future<void> deleteReadRecord({
    rr.ReadRecord? record,
    List<rr.ReadRecord>? recordList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (record != null) {
        await delete(readRecords).delete(_readRecordToCompanion(record));
      }

      if (recordList != null && recordList.isNotEmpty) {
        await batch((b) {
          for (final item in recordList) {
            b.delete(readRecords, _readRecordToCompanion(item));
          }
        });
      }
    });
  }

  /// 清空所有阅读记录（对应原项目 clear）
  Future<void> clear() async {
    // 对应原项目 ReadRecordDao.kt Line 50-51
    // delete from readRecord
    await delete(readRecords).go();
  }

  /// 根据书名删除阅读记录（对应原项目 deleteByName）
  Future<void> deleteByName(String bookName) async {
    // 对应原项目 ReadRecordDao.kt Line 53-54
    // delete from readRecord where bookName = :bookName
    await (delete(readRecords)..where((t) => t.bookName.equals(bookName))).go();
  }

  // ==================== 辅助方法 ====================

  /// 将 Drift 行数据映射到 ReadRecord 实体
  rr.ReadRecord _mapToReadRecord(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final deviceId = row.deviceId;
    final bookName = row.bookName;
    final readTime = row.readTime;
    final lastRead = row.lastRead;

    return rr.ReadRecord(
      deviceId: deviceId is String ? deviceId : '',
      bookName: bookName is String ? bookName : '',
      readTime: readTime is int ? readTime : 0,
      lastRead: lastRead is int ? lastRead : 0,
    );
  }

  /// 将 ReadRecord 实体转换为 Drift Companion
  ReadRecordsCompanion _readRecordToCompanion(rr.ReadRecord record) {
    return ReadRecordsCompanion(
      deviceId: Value(record.deviceId),
      bookName: Value(record.bookName),
      readTime: Value(record.readTime),
      lastRead: Value(record.lastRead),
    );
  }
}
