/// 书源校验状态仓储
///
/// 统一状态、详情、时间、内容指纹与完整日志的缓存键和解析规则。
/// `CheckSourceService` 保留原有公开方法作为兼容门面；新代码应直接使用本仓储。
library;

import 'package:drift/drift.dart';

import '../app_database.dart' show appDb, driftDb;
import '../app_database_schema.dart' show AppDatabase, CachesCompanion;
import '../dao/cache_dao.dart' show CacheDao;

/// 单个书源的持久化校验快照。
class CheckStatusSnapshot {
  const CheckStatusSnapshot({
    this.status,
    this.detail,
    this.checkedAt,
    this.revision,
    this.log,
  });

  /// 归一化后的大写状态；无记录时为 null。
  final String? status;

  /// 已清理旧异常前缀的详情。
  final String? detail;

  final int? checkedAt;

  /// 本端把规则内容指纹同时作为 revision/sourceRevision 使用。
  final String? revision;

  final String? log;

  bool get hasStatus => status != null && status!.isNotEmpty;
}

/// 校验状态缓存读写边界。
class CheckStatusRepository {
  CheckStatusRepository._();

  static const String statusPrefix = 'sourceCheckStatus_';
  static const String statusAtPrefix = 'sourceCheckStatusAt_';
  static const String revisionPrefix = 'sourceCheckRev_';
  static const String logPrefix = 'sourceCheckLog_';

  /// 每源读取 4 个 key，给 SQLite 的 IN 变量留出余量。
  static const int urlsPerQuery = 225;

  static String statusKey(String url) => '$statusPrefix$url';

  static String statusAtKey(String url) => '$statusAtPrefix$url';

  static String revisionKey(String url) => '$revisionPrefix$url';

  static String logKey(String url) => '$logPrefix$url';

  static List<String> keysFor(String url) => [
    statusKey(url),
    statusAtKey(url),
    revisionKey(url),
    logKey(url),
  ];

  static List<List<String>> chunkUrls(List<String> urls) {
    final chunks = <List<String>>[];
    for (var i = 0; i < urls.length; i += urlsPerQuery) {
      chunks.add(urls.sublist(i, (i + urlsPerQuery).clamp(0, urls.length)));
    }
    return chunks;
  }

  /// 从一批 cache 值中解析单源快照。
  static CheckStatusSnapshot parse(String url, Map<String, String> values) {
    final raw = values[statusKey(url)];
    if (raw == null || raw.isEmpty) return const CheckStatusSnapshot();

    final separator = raw.indexOf('|');
    final status = raw
        .substring(0, separator < 0 ? raw.length : separator)
        .trim()
        .toUpperCase();
    final detail = separator < 0 || separator == raw.length - 1
        ? null
        : _cleanDetail(raw.substring(separator + 1));
    final checkedAt = int.tryParse(values[statusAtKey(url)] ?? '');
    final revision = values[revisionKey(url)];
    final log = values[logKey(url)];
    return CheckStatusSnapshot(
      status: status.isEmpty ? null : status,
      detail: detail,
      checkedAt: checkedAt,
      revision: revision == null || revision.isEmpty ? null : revision,
      log: log == null || log.isEmpty ? null : log,
    );
  }

  static String? _cleanDetail(String raw) {
    var detail = raw.trim();
    detail = detail.replaceAllMapped(
      RegExp(r'(^|\|\s*)(Exception|Bad state|FormatException|StateError):\s*'),
      (match) => match.group(1) ?? '',
    );
    return detail.isEmpty ? null : detail;
  }

  static Future<CheckStatusSnapshot> read(String url) async {
    try {
      final values = await appDb.cacheDao.getValues(keysFor(url));
      return parse(url, values);
    } catch (_) {
      // 读失败按无状态处理，避免影响列表首屏；后续批量读有同类兜底。
      return const CheckStatusSnapshot();
    }
  }

  static Future<Map<String, CheckStatusSnapshot>> readAll(
    List<String> urls,
  ) async {
    final result = <String, CheckStatusSnapshot>{};
    if (urls.isEmpty) return result;
    try {
      for (final chunk in chunkUrls(urls)) {
        final values = await appDb.cacheDao.getValues([
          for (final url in chunk) ...keysFor(url),
        ]);
        for (final url in chunk) {
          result[url] = parse(url, values);
        }
      }
    } catch (_) {
      // 读失败按无状态处理，避免影响书源列表首屏。
    }
    return result;
  }

  /// 批量删除已缓存的校验状态（与状态表在同一事务内）。
  ///
  /// [database] 必须显式传入：DAO 删除书源时用的是自己的内存库实例，
  /// 不能依赖全局 [driftDb]。
  static Future<void> deleteAll(
    List<String> urls, {
    AppDatabase? database,
  }) async {
    if (urls.isEmpty) return;
    final db = database ?? driftDb;
    final cacheDao = CacheDao(database ?? driftDb);
    const chunkSize = 900;
    await db.transaction(() async {
      for (final url in urls) {
        for (final key in keysFor(url)) {
          await cacheDao.deleteByKey(key);
        }
      }
      for (var i = 0; i < urls.length; i += chunkSize) {
        final chunk = urls.sublist(i, (i + chunkSize).clamp(0, urls.length));
        await (db.delete(
          db.bookSourceCheckStates,
        )..where((table) => table.bookSourceUrl.isIn(chunk))).go();
      }
    });
  }

  /// 构造状态、时间、指纹、日志的 cache 写入行。
  static List<CachesCompanion> buildCaches({
    required String url,
    required String status,
    String? detail,
    required int checkedAt,
    String? sourceRevision,
    String? fullLog,
  }) {
    final normalized = status.toUpperCase();
    final rows = <CachesCompanion>[
      CachesCompanion.insert(
        key: statusKey(url),
        value: Value(
          detail == null || detail.isEmpty ? normalized : '$normalized|$detail',
        ),
        deadline: 0,
      ),
      CachesCompanion.insert(
        key: statusAtKey(url),
        value: Value('$checkedAt'),
        deadline: 0,
      ),
    ];
    if (sourceRevision != null && sourceRevision.isNotEmpty) {
      rows.add(
        CachesCompanion.insert(
          key: revisionKey(url),
          value: Value(sourceRevision),
          deadline: 0,
        ),
      );
    }
    if (fullLog != null && fullLog.isNotEmpty) {
      rows.add(
        CachesCompanion.insert(
          key: logKey(url),
          value: Value(fullLog),
          deadline: 0,
        ),
      );
    }
    return rows;
  }
}
