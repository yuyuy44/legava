/// ReadRecordDao - 使用 Drift ORM 实现
///
/// 对应原项目：ReadRecordDao.kt
///
/// D1 阅读记录增强：
/// - 主键加入 author，同名不同作者分别累计
/// - 展示查询带上章节/封面快照字段，书架删书后记录依然可用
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

  // ==================== 查询相关 ====================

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

  /// 获取所有阅读记录展示对象
  ///对应原项目 ReadRecordDao.kt - val allShow:List< ReadRecordShow >
  Future<List<rrs.ReadRecordShow>> get allShow async => _queryShow(null);

  /// 获取今日阅读时间（对应原项目 ReadRecordDao.todayTime）
  Future<int> get todayTime async {
    final start = _startOfToday();
    final result = await customSelect(
      'SELECT COALESCE(SUM(read_time), 0) AS totalTime '
      'FROM read_records WHERE last_read >= ?',
      variables: [Variable.withInt(start)],
      readsFrom: {readRecords},
    ).getSingle();
    return result.data['totalTime'] as int? ?? 0;
  }

  /// 获取有阅读记录的自然日天数（用于「已坚持 N 天」统计）
  Future<int> get activeDays async {
    final result = await customSelect(
      'SELECT COUNT(DISTINCT date(last_read / 1000, \'unixepoch\', \'localtime\')) AS days '
      'FROM read_records',
      readsFrom: {readRecords},
    ).getSingle();
    return result.data['days'] as int? ?? 0;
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
  Future<List<rrs.ReadRecordShow>> search(String searchKey) async =>
      _queryShow(searchKey);

  /// 统一处理 allShow / search 的聚合查询
  ///
  /// 按 (书名, 有效作者) 分组：有效作者 = `author` 非空取 `author`，
  /// 为空取 `resolved_author`（对应上游 case when author = '' then
  /// coalesce(resolvedAuthor, '') else author end）——旧版空作者行据此
  /// 归并到首次真实阅读的作者分组，不会拆成两行。
  /// 快照字段取组内 `last_read` 最大那一行（对应上游 join rowid 子查询），
  /// 不能用 MAX()——字典序/数值最大与「最近阅读」无关。
  Future<List<rrs.ReadRecordShow>> _queryShow(String? searchKey) async {
    // 有效作者表达式（对应上游 allShow/search 的分组键）
    // history 行与候选行（别名 r）各一份，避免 JOIN 后列名歧义
    const historyAuthorExpr =
        "case when history.author = '' then coalesce(history.resolved_author, '') else history.author end";
    const rowAuthorExpr =
        "case when r.author = '' then coalesce(r.resolved_author, '') else r.author end";
    final where = searchKey == null
        ? ''
        : 'WHERE history.book_name LIKE ? OR ($historyAuthorExpr) LIKE ?';
    final variables = searchKey == null
        ? <Variable<Object>>[]
        : <Variable<Object>>[
            Variable.withString('%$searchKey%'),
            Variable.withString('%$searchKey%'),
          ];
    final result = await customSelect(
      '''
      SELECT history.book_name AS book_name,
             ($historyAuthorExpr) AS author,
             SUM(history.read_time) AS read_time,
             MAX(history.last_read) AS last_read,
             snapshot.last_chapter_title AS last_chapter_title,
             snapshot.last_chapter_index AS last_chapter_index,
             snapshot.last_chapter_pos AS last_chapter_pos,
             snapshot.cover_url AS cover_url,
             MAX(history.display_book_name) AS display_book_name,
             MAX(history.display_author) AS display_author
      FROM read_records history
      JOIN read_records snapshot ON snapshot.rowid = (
        SELECT r.rowid FROM read_records r
        WHERE r.book_name = history.book_name
          AND ($rowAuthorExpr) = ($historyAuthorExpr)
        ORDER BY r.last_read DESC, r.device_id, r.author LIMIT 1
      )
      $where
      GROUP BY history.book_name, ($historyAuthorExpr)
      ORDER BY last_read DESC
      ''',
      variables: variables,
      readsFrom: {readRecords},
    ).get();

    return result
        .map(
          (row) => rrs.ReadRecordShow(
            bookName: row.read<String>('book_name'),
            author: row.read<String?>('author') ?? '',
            readTime: row.read<int?>('read_time') ?? 0,
            lastRead: row.read<int?>('last_read') ?? 0,
            lastChapterTitle: row.read<String?>('last_chapter_title'),
            lastChapterIndex: row.read<int?>('last_chapter_index') ?? -1,
            lastChapterPos: row.read<int?>('last_chapter_pos') ?? 0,
            coverUrl: row.read<String?>('cover_url'),
            displayBookName: row.read<String?>('display_book_name') ?? '',
            displayAuthor: row.read<String?>('display_author') ?? '',
          ),
        )
        .toList();
  }

  /// 增量保存阅读记录（对应上游 ReadRecord.saveWithCover 的 delta 语义）
  ///
  /// 阅读时长以「库中当前值 + 本次间隔」落库，而不是用内存总值覆盖——
  /// 否则每次会话都会把累计时长清掉。快照取较新的一侧
  /// （库里 lastRead 更大时保留库里快照，对应上游 snapshot 选取）。
  Future<void> saveReadRecordDelta(rr.ReadRecord record, int elapsedMs) async {
    final delta = elapsedMs < 0 ? 0 : elapsedMs;
    await transaction(() async {
      final current = await getRecord(
        deviceId: record.deviceId,
        bookName: record.bookName,
        author: record.author,
      );
      // 快照取较新者（对应上游 current.takeIf { it.lastRead > lastRead } ?: this）
      final base = (current != null && current.lastRead > record.lastRead)
          ? current
          : record;
      final readTime = (current?.readTime ?? 0) + delta;
      await insertReadRecord(
        // 展示字段跟随较新的一侧：用户手动改过书名/作者时不会被阅读写回冲掉
        record: base.copyWith(readTime: readTime).withDisplayMetadata(current),
      );
    });
  }

  /// 更新展示元数据（只改展示列，不动身份键）
  ///
  /// [bookName] / [author] 是身份键：合并、累计时长、恢复匹配都靠它们，
  /// 一旦被改名就会把同一条记录拆成两条。所以编辑只写展示列，
  /// 并记录 [metadataEditedAt] 供恢复时判断哪一侧更新。
  ///
  /// 按「书名 + 有效作者」更新整组：同一个人在不同设备上的行会一起改，
  /// 否则聚合列表里展示名会不一致。
  Future<void> updateDisplayMetadata({
    required String bookName,
    required String author,
    required String displayBookName,
    required String displayAuthor,
  }) async {
    final editedAt = DateTime.now().millisecondsSinceEpoch;
    await customStatement(
      'UPDATE read_records SET display_book_name = ?, display_author = ?, '
      'metadata_edited_at = ? '
      "WHERE book_name = ? AND "
      "(CASE WHEN author = '' THEN COALESCE(resolved_author, '') ELSE author END) = ?",
      [displayBookName, displayAuthor, editedAt, bookName, author],
    );
  }

  /// 同步阅读记录的书名与作者（对应上游 ReadRecordDao.renameBook）
  ///
  /// 与上游一致：新书名不能为空；名称没变就什么都不做。
  /// 具体落库走 [updateDisplayMetadata]——阅读记录的身份键不能动，
  /// 只改展示列（否则会把手上的时长拆成两条记录）。
  Future<void> renameBook(
    String oldName,
    String oldAuthor,
    String newName,
    String newAuthor,
  ) async {
    if (newName.trim().isEmpty) return;
    if (oldName == newName && oldAuthor == newAuthor) return;
    await updateDisplayMetadata(
      bookName: oldName,
      author: oldAuthor,
      displayBookName: newName,
      displayAuthor: newAuthor,
    );
  }

  /// 回填空作者行的有效作者（对应上游 ReadRecordDao.resolveUnknownAuthor）
  ///
  /// 首次以真实作者阅读时调用：把该书旧的空作者行标记为该作者，
  /// 聚合查询随即将两条记录归并到同一组。
  Future<void> resolveUnknownAuthor(String bookName, String author) async {
    if (author.trim().isEmpty) return;
    await customStatement(
      'UPDATE read_records SET resolved_author = ? '
      "WHERE book_name = ? AND author = '' AND resolved_author IS NULL",
      [author, bookName],
    );
  }

  /// 获取阅读时间（对应原项目 getReadTime）
  ///
  /// 支持两种查询模式：
  /// - 单书模式：getReadTime(bookName: '书名') → SUM累加
  /// - 双键模式：getReadTime(deviceId: '设备ID', bookName: '书名') → 精确匹配
  Future<int?> getReadTime({
    required String bookName,
    String? deviceId,
    String? author,
  }) async {
    if (deviceId != null) {
      // 双键模式：获取精确匹配的阅读时间
      // 对应原项目 ReadRecordDao.kt Line 38-39
      // select readTime from readRecord where deviceId = :androidId and bookName = :bookName
      var query = select(readRecords)
        ..where(
          (t) =>
              t.deviceId.equals(deviceId) &
              t.bookName.equals(bookName) &
              t.author.equals(author ?? ''),
        );
      final row = await query.getSingleOrNull();
      return row?.readTime;
    } else {
      // 单书模式：获取累计阅读时间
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

  /// 读取单条记录（对应原项目 ReadRecordDao.getRecord）
  Future<rr.ReadRecord?> getRecord({
    required String deviceId,
    required String bookName,
    String author = '',
  }) async {
    final row =
        await (select(readRecords)..where(
              (t) =>
                  t.deviceId.equals(deviceId) &
                  t.bookName.equals(bookName) &
                  t.author.equals(author),
            ))
            .getSingleOrNull();
    return row == null ? null : _mapToReadRecord(row);
  }

  // ==================== 插入/更新/删除操作 ====================

  /// 插入阅读记录（对应原项目 insert）
  ///
  /// 支持值类型三种重载：
  /// - 单条记录：insertReadRecord(record: record1)
  /// - 列表记录：insertReadRecord(recordList: [record1, record2])
  /// - 同时插入：insertReadRecord(record: r1, recordList: [r2, r3]) - 串行执行
  Future<void> insertReadRecord({
    rr.ReadRecord? record,
    List<rr.ReadRecord>? recordList,
  }) async {
    // 使用 transaction 确保原子性，对应原项目 @Insert + vararg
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

  /// 仅当封面仍是 [expected] 时才替换为本地快照路径
  ///
  /// 对应上游 `ReadRecordDao.updateCoverIfUnchanged`：下载期间用户可能
  /// 改了封面或删了记录，条件更新避免把过期快照写回去。
  Future<int> updateCoverIfUnchanged({
    required String deviceId,
    required String bookName,
    required String author,
    required String expected,
    required String coverUrl,
  }) async {
    final result = await (update(readRecords)..where(
          (t) =>
              t.deviceId.equals(deviceId) &
              t.bookName.equals(bookName) &
              t.author.equals(author) &
              t.coverUrl.equals(expected),
        ))
        .write(ReadRecordsCompanion(coverUrl: Value(coverUrl)));
    return result;
  }

  /// 更新阅读记录（对应原项目 update）
  ///
  /// 支持值类型三种重载：
  /// - 单条记录：updateReadRecord(record: record1)
  /// - 列表记录：updateReadRecord(recordList: [record1, record2])
  /// - 同时更新：updateReadRecord(record: r1, recordList: [r2, r3]) - 串行执行
  Future<void> updateReadRecord({
    rr.ReadRecord? record,
    List<rr.ReadRecord>? recordList,
  }) async {
    // 使用 transaction 确保原子性，对应原项目 @Update + vararg
    await transaction(() async {
      if (record != null) {
        await (update(readRecords)..where(
              (t) =>
                  t.deviceId.equals(record.deviceId) &
                  t.bookName.equals(record.bookName) &
                  t.author.equals(record.author),
            ))
            .write(
              ReadRecordsCompanion(
                readTime: Value(record.readTime),
                lastRead: Value(record.lastRead),
                lastChapterTitle: Value(record.lastChapterTitle),
                lastChapterIndex: Value(record.lastChapterIndex),
                lastChapterPos: Value(record.lastChapterPos),
                coverUrl: Value(record.coverUrl),
              ),
            );
      }

      if (recordList != null && recordList.isNotEmpty) {
        await batch((b) {
          for (final item in recordList) {
            b.update(
              readRecords,
              ReadRecordsCompanion(
                readTime: Value(item.readTime),
                lastRead: Value(item.lastRead),
                lastChapterTitle: Value(item.lastChapterTitle),
                lastChapterIndex: Value(item.lastChapterIndex),
                lastChapterPos: Value(item.lastChapterPos),
                coverUrl: Value(item.coverUrl),
              ),
              where: (tbl) =>
                  tbl.deviceId.equals(item.deviceId) &
                  tbl.bookName.equals(item.bookName) &
                  tbl.author.equals(item.author),
            );
          }
        });
      }
    });
  }

  /// 删除阅读记录（对应原项目 delete）
  ///
  /// 支持值类型三种重载：
  /// - 单条删除：deleteReadRecord(record: record1)
  /// - 批量删除：deleteReadRecord(recordList: [record1, record2])
  /// - 同时删除：deleteReadRecord(record: r1, recordList: [r2, r3]) - 串行执行
  Future<void> deleteReadRecord({
    rr.ReadRecord? record,
    List<rr.ReadRecord>? recordList,
  }) async {
    // 使用 transaction 确保原子性，对应原项目 @Delete + vararg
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

  /// 根据书名批量删除阅读记录（对应原项目 deleteByName）
  Future<void> deleteByName(String bookName) async {
    // 对应原项目 ReadRecordDao.kt Line 53-54
    // delete from readRecord where bookName = :bookName
    await (delete(readRecords)..where((t) => t.bookName.equals(bookName))).go();
  }

  /// 按 (书名, 作者) 精确删除（D1：同名不同作者的记录需分别管理）
  Future<void> deleteByKey({
    required String bookName,
    required String author,
  }) async {
    await (delete(readRecords)
          ..where((t) => t.bookName.equals(bookName) & t.author.equals(author)))
        .go();
  }

  // ==================== 辅助函数 ====================

  /// 今天零点的毫秒时间戳
  static int _startOfToday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
  }

  /// 将 Drift 数据类映射到 ReadRecord 实体
  rr.ReadRecord _mapToReadRecord(dynamic row) {
    // 安全获取字段值而不是使用 as 强制转换
    //
    // 展示字段传 null 时由构造函数按身份键推导（书名取 bookName、
    // 作者取 author 或 resolvedAuthor），避免空串把列表显示成空书名。
    final displayBookName = row.displayBookName;
    final displayAuthor = row.displayAuthor;
    final metadataEditedAt = row.metadataEditedAt;
    return rr.ReadRecord(
      deviceId: row.deviceId is String ? row.deviceId : '',
      bookName: row.bookName is String ? row.bookName : '',
      author: row.author is String ? row.author : '',
      readTime: row.readTime is int ? row.readTime : 0,
      lastRead: row.lastRead is int ? row.lastRead : 0,
      lastChapterTitle: row.lastChapterTitle as String?,
      lastChapterIndex: row.lastChapterIndex is int ? row.lastChapterIndex : -1,
      lastChapterPos: row.lastChapterPos is int ? row.lastChapterPos : 0,
      coverUrl: row.coverUrl as String?,
      resolvedAuthor: row.resolvedAuthor as String?,
      displayBookName: displayBookName is String && displayBookName.isNotEmpty
          ? displayBookName
          : null,
      displayAuthor: displayAuthor is String && displayAuthor.isNotEmpty
          ? displayAuthor
          : null,
      metadataEditedAt: metadataEditedAt is int ? metadataEditedAt : 0,
    );
  }

  /// 将 ReadRecord 实体转换为 Drift Companion
  ReadRecordsCompanion _readRecordToCompanion(rr.ReadRecord record) {
    return ReadRecordsCompanion(
      deviceId: Value(record.deviceId),
      bookName: Value(record.bookName),
      author: Value(record.author),
      readTime: Value(record.readTime),
      lastRead: Value(record.lastRead),
      lastChapterTitle: Value(record.lastChapterTitle),
      lastChapterIndex: Value(record.lastChapterIndex),
      lastChapterPos: Value(record.lastChapterPos),
      coverUrl: Value(record.coverUrl),
      resolvedAuthor: Value(record.resolvedAuthor),
      displayBookName: Value(record.displayBookName),
      displayAuthor: Value(record.displayAuthor),
      metadataEditedAt: Value(record.metadataEditedAt),
    );
  }
}
