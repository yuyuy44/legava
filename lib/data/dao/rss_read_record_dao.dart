/// RssReadRecordDao - 使用 Drift ORM 实现
///
/// 对应原项目的 RssReadRecordDao.kt
library;

import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/rss_read_record.dart' as rrr;

part 'rss_read_record_dao.g.dart';

/// RssReadRecordDao 使用 Drift 实现
@DriftAccessor(tables: [RssReadRecords])
class RssReadRecordDao extends DatabaseAccessor<AppDatabase>
    with _$RssReadRecordDaoMixin {
  RssReadRecordDao(super.db);

  // ==================== 查询方法 ====================

  /// 获取所有 RSS 阅读记录（按 readTime 降序）（对应原项目 getRecords）
  Future<List<rrr.RssReadRecord>> getRecords() async {
    // 对应原项目 RssReadRecordDao.kt Line 12-13
    // select * from rssReadRecords order by readTime desc
    final rows = await (select(
      rssReadRecords,
    )..orderBy([(t) => OrderingTerm.desc(t.readTime)])).get();
    return rows.map((row) => _mapToRssReadRecord(row)).toList();
  }

  /// 获取指定来源的阅读记录（对应原项目 getRecordsByOrigin）
  Future<List<rrr.RssReadRecord>> getRecordsByOrigin(String origin) async {
    final rows = await (select(rssReadRecords)
          ..where((t) => t.origin.equals(origin))
          ..orderBy([(t) => OrderingTerm.desc(t.readTime)]))
        .get();
    return rows.map((row) => _mapToRssReadRecord(row)).toList();
  }

  /// 获取单条记录（对应原项目 getRecord(record, origin)）
  Future<rrr.RssReadRecord?> getRecord(String record, String origin) async {
    final row = await (select(rssReadRecords)
          ..where((t) => t.record.equals(record) & t.origin.equals(origin)))
        .getSingleOrNull();
    return row == null ? null : _mapToRssReadRecord(row);
  }

  /// 获取 RSS 阅读记录数量
  ///对应原项目 RssReadRecordDao.kt - val countRecords:Int
  Future<int> get countRecords async {
    final result = await customSelect(
      'SELECT COUNT(1) as count FROM rssReadRecords',
      readsFrom: {rssReadRecords},
    ).getSingle();

    return result.data['count'] as int? ?? 0;
  }

  /// 指定来源的记录数（对应原项目 countRecordsByOrigin）
  Future<int> countRecordsByOrigin(String origin) async {
    final result = await customSelect(
      'SELECT COUNT(1) as count FROM rssReadRecords WHERE origin = ?',
      variables: [Variable<String>(origin)],
      readsFrom: {rssReadRecords},
    ).getSingle();
    return result.data['count'] as int? ?? 0;
  }

  // ==================== 插入/删除方法 ====================

  /// 插入 RSS 阅读记录（对应原项目 insertRecord）
  ///
  /// 支持单个插入和批量插入，冲突时忽略：
  /// - 单个插入：insertRecord(record: record1)
  /// - 批量插入：insertRecord(recordList: [record1, record2])
  /// - 同时传入：insertRecord(record: r1, recordList: [r2, r3]) - 都执行
  Future<void> insertRecord({
    rrr.RssReadRecord? record,
    List<rrr.RssReadRecord>? recordList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg + IGNORE）
    await transaction(() async {
      if (record != null) {
        await into(rssReadRecords).insert(
          _rssReadRecordToCompanion(record),
          mode: InsertMode.insertOrIgnore,
        );
      }

      if (recordList != null && recordList.isNotEmpty) {
        await batch((b) {
          b.insertAll(
            rssReadRecords,
            recordList.map((item) => _rssReadRecordToCompanion(item)).toList(),
            mode: InsertMode.insertOrIgnore,
          );
        });
      }
    });
  }

  /// 更新 RSS 阅读/播放进度（对应上游 RssReadRecordDao.updateDurPos）
  ///
  /// insertRecord 是 insertOrIgnore，重复插入不会更新 durPos，
  /// 视频播放必须走这个显式更新。
  Future<void> updateRecordDurPos({
    required String record,
    required String origin,
    required int durPos,
  }) async {
    await (update(rssReadRecords)
          ..where(
            (t) => t.record.equals(record) & t.origin.equals(origin),
          ))
        .write(RssReadRecordsCompanion(durPos: Value(durPos)));
  }

  /// 删除所有 RSS 阅读记录（对应原项目 deleteAllRecord）
  Future<void> deleteAllRecord() async {
    // 对应原项目 RssReadRecordDao.kt Line 18-19
    // delete from rssReadRecords
    await delete(rssReadRecords).go();
  }

  /// 删除指定来源的记录（对应原项目 deleteRecordsByOrigin）
  Future<void> deleteRecordsByOrigin(String origin) async {
    await (delete(rssReadRecords)..where((t) => t.origin.equals(origin))).go();
  }

  // ==================== 辅助方法 ====================

  /// 将 Drift 行数据映射到 RssReadRecord 实体
  rrr.RssReadRecord _mapToRssReadRecord(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final record = row.record;
    final title = row.title;
    final readTime = row.readTime;
    final read = row.read;

    return rrr.RssReadRecord(
      record: record is String ? record : '',
      title: title is String ? title : null,
      readTime: readTime is int ? readTime : null,
      read: read is! int || read == 1,
      origin: row.origin is String ? row.origin : '',
      sort: row.sort is String ? row.sort : '',
      image: row.image is String ? row.image : null,
      type: row.type is int ? row.type : 0,
      durPos: row.durPos is int ? row.durPos : 0,
      pubDate: row.pubDate is String ? row.pubDate : null,
    );
  }

  /// 将 RssReadRecord 实体转换为 Drift Companion
  RssReadRecordsCompanion _rssReadRecordToCompanion(rrr.RssReadRecord record) {
    return RssReadRecordsCompanion(
      record: Value(record.record),
      title: Value(record.title),
      readTime: Value(record.readTime),
      read: Value(record.read ? 1 : 0),
      origin: Value(record.origin),
      sort: Value(record.sort),
      image: Value(record.image),
      type: Value(record.type),
      durPos: Value(record.durPos),
      pubDate: Value(record.pubDate),
    );
  }
}
