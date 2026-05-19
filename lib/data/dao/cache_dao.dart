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

  /// 根据 key 获取缓存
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

  /// 根据 key 和当前时间获取缓存值（未过期）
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

  /// 获取未过期的缓存值（简化版本，自动使用当前时间）
  ///
  /// 对应原项目的缓存读取逻辑：检查 deadline == 0 或 deadline > now
  Future<String?> getUnexpired(String key) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    return await getWithDeadline(key, now);
  }

  /// 插入或更新缓存
  Future<void> insert(CachesCompanion cache) async {
    await into(caches).insertOnConflictUpdate(cache);
  }

  /// 批量插入缓存（对应原项目 @Transaction）
  Future<void> insertBatch(List<CachesCompanion> cachesList) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
    await transaction(() async {
      for (final cache in cachesList) {
        await into(caches).insertOnConflictUpdate(cache);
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
