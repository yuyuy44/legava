/// CacheDao - 使用 Drift ORM 实现
///
/// 对应原项目的 CacheDao.kt
library;

import 'package:drift/drift.dart';

import '../app_database_schema.dart';

part 'cache_dao.g.dart';

/// CacheDao 使用 Drift 实现
@DriftAccessor(tables: [Caches])
class CacheDao extends DatabaseAccessor<AppDatabase> with _$CacheDaoMixin {
  CacheDao(super.db);

  /// 根据 key 获取缓存实体（对应原项目 CacheDao.get Line 12-13）
  ///
  /// 返回完整的 Cache 实体，不检查过期
  Future<CachesCompanion?> get(String key) async {
    final result =
        await (select(caches)
              ..where((t) => t.key.equals(key))
              ..limit(1))
            .getSingleOrNull();

    if (result == null) return null;

    return CachesCompanion(
      key: Value(result.key),
      value: Value(result.value),
      deadline: Value(result.deadline),
    );
  }

  /// SQLite `IN` 变量上限的安全余量。
  static const int _queryChunkSize = 900;

  /// 批量按 key 取缓存值（返回 key → value）
  ///
  /// 循环里逐个 [get] 会产生 N 次 SQLite 查询；书源规模上千时
  ///（Web API 一次拉全量校验状态）会明显慢。这里分片查询，避免
  /// 900 个 URL × 每源 2 个 key 超出 SQLite 变量上限。
  Future<Map<String, String>> getValues(List<String> keys) async {
    if (keys.isEmpty) return {};
    final result = <String, String>{};
    for (var i = 0; i < keys.length; i += _queryChunkSize) {
      final chunk = keys.sublist(
        i,
        (i + _queryChunkSize).clamp(0, keys.length),
      );
      final rows = await (select(
        caches,
      )..where((t) => t.key.isIn(chunk))).get();
      for (final row in rows) {
        if (row.value != null) result[row.key] = row.value!;
      }
    }
    return result;
  }

  /// 根据 key 和当前时间获取缓存值（对应原项目 CacheDao.get Line 15-16）
  ///
  /// 如果缓存未过期（deadline == 0 或 deadline > now），返回 value
  /// 否则返回 null
  Future<String?> getWithDeadline(String key, int now) async {
    final result =
        await (select(caches)
              ..where(
                (t) =>
                    t.key.equals(key) &
                    (t.deadline.equals(0) | t.deadline.isBiggerThanValue(now)),
              )
              ..limit(1))
            .getSingleOrNull();

    return result?.value;
  }

  /// 插入或更新缓存（统一接口，支持单个或批量）
  ///
  /// 对应原项目 CacheDao.kt Line 18-19
  /// @Insert(onConflict = OnConflictStrategy.REPLACE)
  Future<void> insert({
    CachesCompanion? cache,
    List<CachesCompanion>? cachesList,
  }) async {
    await transaction(() async {
      if (cache != null) {
        // 单个插入
        await into(caches).insertOnConflictUpdate(cache);
      }

      if (cachesList != null && cachesList.isNotEmpty) {
        // 批量插入
        await batch((b) {
          b.insertAllOnConflictUpdate(caches, cachesList);
        });
      }
    });
  }

  /// 运行时源缓存的 key 前缀（对应原项目 Restore.kt runtimeSourceCachePrefixes）
  ///
  /// 这些前缀存的是书源运行时状态（变量、登录头、用户信息等）。备份需一并
  /// 带走，否则恢复后书源要重新登录、重新计算变量。
  static const runtimeSourceCachePrefixes = <String>[
    'v_',
    'userInfo_',
    'loginHeader_',
    'sourceVariable_',
    'infoMap_',
  ];

  /// key 是否为运行时源缓存（对应原项目 isRuntimeSourceCacheKey）
  ///
  /// 要求长度大于前缀，避免把裸前缀本身当成有效 key。
  static bool isRuntimeSourceCacheKey(String key) {
    return runtimeSourceCachePrefixes.any(
      (p) => key.startsWith(p) && key.length > p.length,
    );
  }

  /// 获取全部运行时源缓存（备份用）
  ///
  /// 只取上述前缀的条目，普通缓存不备份。
  Future<List<Cache>> allRuntimeSourceCaches() async {
    // GLOB 中 `_` 是普通字符，避免 LIKE 把 `_` 当通配符误匹配。
    final conditions = runtimeSourceCachePrefixes
        .map((prefix) => "key GLOB '$prefix*'")
        .join(' OR ');
    final rows = await customSelect(
      'SELECT key, value, deadline FROM caches WHERE $conditions',
      readsFrom: {caches},
    ).get();
    return rows
        .map(
          (row) => Cache(
            key: row.read<String>('key'),
            value: row.read<String?>('value'),
            deadline: row.read<int>('deadline'),
          ),
        )
        .toList();
  }

  /// 删除缓存
  Future<void> deleteByKey(String key) async {
    await (delete(caches)..where((t) => t.key.equals(key))).go();
  }

  /// 删除书源相关变量缓存
  Future<void> deleteSourceVariables(String key) async {
    // 删除匹配以下模式的缓存：
    // - v_{key}_*
    // - userInfo_{key}
    // - loginHeader_{key}
    // - sourceVariable_{key}
    await (delete(caches)..where(
          (t) =>
              t.key.like('v_${key}_%') |
              t.key.equals('userInfo_$key') |
              t.key.equals('loginHeader_$key') |
              t.key.equals('sourceVariable_$key'),
        ))
        .go();
  }

  /// 清除过期缓存
  Future<void> clearDeadline(int now) async {
    await (delete(caches)..where(
          (t) =>
              t.deadline.isBiggerThanValue(0) &
              t.deadline.isSmallerThanValue(now),
        ))
        .go();
  }
}
