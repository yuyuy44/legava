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
          b.insertAllOnConflictUpdate(
            caches,
            cachesList,
          );
        });
      }
    });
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
