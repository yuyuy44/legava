/// RssSourceDao - 使用 Drift ORM 实现
///
/// 对应原项目的 RssSourceDao.kt
library;

import 'package:drift/drift.dart';

import '../app_database_schema.dart';
import '../entities/rss_source.dart' as rs;
import '../../constants/app_pattern.dart'; // AppPattern
import '../../utils/string_extensions.dart'; // cnCompare（中文拼音排序）

part 'rss_source_dao.g.dart';

/// RssSourceDao 使用 Drift 实现
@DriftAccessor(tables: [RssSources])
class RssSourceDao extends DatabaseAccessor<AppDatabase>
    with _$RssSourceDaoMixin {
  RssSourceDao(super.db);

  // ==================== 核心查询方法 ====================

  /// 根据 URL 获取 订阅源（对应原项目 getByKey）
  Future<rs.RssSource?> getByKey(String key) async {
    // 对应原项目 RssSourceDao.kt Line 21-22
    // select * from rssSources where sourceUrl = :key
    final row =
        await (select(rssSources)
              ..where((t) => t.sourceUrl.equals(key))
              ..limit(1))
            .getSingleOrNull();
    return row != null ? _mapToRssSource(row) : null;
  }

  /// 根据多个 URL 获取 订阅源列表（对应原项目 getRssSources）
  ///
  /// 上游按 RSS_SOURCE_QUERY_CHUNK_SIZE=900 分块，避开 SQLite 变量上限
  /// （大批量导入一次性 isIn 全量会触发 "too many SQL variables"）。
  static const int _queryChunkSize = 900;

  Future<List<rs.RssSource>> getRssSources(List<String> sourceUrls) async {
    if (sourceUrls.isEmpty) return <rs.RssSource>[];
    final result = <rs.RssSource>[];
    for (var start = 0; start < sourceUrls.length; start += _queryChunkSize) {
      final end = (start + _queryChunkSize).clamp(0, sourceUrls.length);
      final chunk = sourceUrls.sublist(start, end);
      final rows = await (select(
        rssSources,
      )..where((t) => t.sourceUrl.isIn(chunk))).get();
      result.addAll(rows.map((row) => _mapToRssSource(row)));
    }
    return result;
  }

  /// 获取 订阅源数量
  ///对应原项目 RssSourceDao.kt - val size:Int
  Future<int> get size async {
    final result = await (selectOnly(
      rssSources,
    )..addColumns([rssSources.sourceUrl.count()])).getSingleOrNull();
    return result?.read(rssSources.sourceUrl.count()) ?? 0;
  }

  /// 检查 订阅源是否存在（对应原项目 has）
  Future<bool> has(String key) async {
    // 对应原项目 RssSourceDao.kt Line 125-126
    // select exists(select 1 from rssSources where sourceUrl = :key)
    final result =
        await (selectOnly(rssSources)
              ..addColumns([const Constant(1)])
              ..where(rssSources.sourceUrl.equals(key)))
            .getSingleOrNull();
    return result != null;
  }

  /// 搜索 订阅源（普通查询版本，用于兼容）
  Future<List<rs.RssSource>> search(String key) async {
    // 对应原项目 RssSourceDao.kt Line 36-44（流式版本的同步版本）
    final rows =
        await (select(rssSources)
              ..where(
                (t) =>
                    t.sourceName.like('%$key%') |
                    t.sourceUrl.like('%$key%') |
                    t.sourceGroup.like('%$key%') |
                    t.sourceComment.like('%$key%'),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map((row) => _mapToRssSource(row)).toList();
  }

  /// 根据分组获取 订阅源（对应原项目 getByGroup）
  Future<List<rs.RssSource>> getByGroup(String group) async {
    // 对应原项目 RssSourceDao.kt Line 122-123
    // select * from rssSources where sourceGroup like '%' || :group || '%'
    final rows = await (select(
      rssSources,
    )..where((t) => t.sourceGroup.like('%$group%'))).get();
    return rows.map((row) => _mapToRssSource(row)).toList();
  }

  /// 获取未分组的 订阅源
  ///对应原项目 RssSourceDao.kt - val noGroup:List< RssSource >
  Future<List<rs.RssSource>> get noGroup async {
    final rows = await (select(
      rssSources,
    )..where((t) => t.sourceGroup.isNull() | t.sourceGroup.equals(''))).get();
    return rows.map((row) => _mapToRssSource(row)).toList();
  }

  // ==================== 插入/更新/删除方法 ====================

  // ==================== 插入/更新/删除方法（已合并为统一接口）====================
  // 以下方法已合并到统一接口中：
  // - insertRssSource({rssSource?, rssSourcesList?})
  // - deleteRssSource({rssSource?, url?, rssSourcesList?})
  // - updateRssSource({rssSource?, rssSourcesList?})
  // - enableRssSource({sourceUrl?, enable?, rssSourcesList?})
  // - upOrderRssSource({sourceUrl?, customOrder?, rssSource?, rssSourcesList?})
  // - upGroupRssSource({sourceUrl?, sourceGroup?, rssSourcesList?})

  /// 删除默认 订阅源（对应原项目 deleteDefault）
  Future<void> deleteDefault() async {
    // 对应原项目 RssSourceDao.kt Line 116-117
    // delete from rssSources where sourceGroup like 'legado'
    await (delete(
      rssSources,
    )..where((tbl) => tbl.sourceGroup.like('legado'))).go();
  }

  /// 插入 订阅源（统一接口，支持单个或批量）
  ///
  /// 对应原项目 RssSourceDao.kt Line 104-105
  /// @Insert(onConflict = OnConflictStrategy.REPLACE)
  Future<void> insertRssSource({
    rs.RssSource? rssSource,
    List<rs.RssSource>? rssSourcesList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
    // 冲突策略对齐原项目 @Insert(onConflict = OnConflictStrategy.REPLACE)（L104-105）:
    // 单条和批量均使用 insertOrReplace，确保行为一致。
    await transaction(() async {
      if (rssSource != null) {
        // 单个插入
        await into(rssSources).insert(
          _rssSourceToCompanion(rssSource),
          mode: InsertMode.insertOrReplace,
        );
      }

      if (rssSourcesList != null && rssSourcesList.isNotEmpty) {
        // 批量插入
        await batch((b) {
          b.insertAll(
            rssSources,
            rssSourcesList.map(_rssSourceToCompanion).toList(),
            mode: InsertMode.insertOrReplace,
          );
        });
      }
    });
  }

  /// 删除 订阅源（统一接口，支持按实体、URL 或批量删除）
  ///
  /// 对应原项目 RssSourceDao.kt Line 110-114
  Future<void> deleteRssSource({
    rs.RssSource? rssSource,
    String? url,
    List<rs.RssSource>? rssSourcesList,
  }) async {
    await transaction(() async {
      if (rssSource != null) {
        // 按实体删除
        await (delete(
          rssSources,
        )..where((tbl) => tbl.sourceUrl.equals(rssSource.sourceUrl))).go();
      }

      if (url != null && url.isNotEmpty) {
        // 按 URL 删除
        await (delete(
          rssSources,
        )..where((tbl) => tbl.sourceUrl.equals(url))).go();
      }

      if (rssSourcesList != null && rssSourcesList.isNotEmpty) {
        // 批量删除
        await batch((b) {
          for (final rs in rssSourcesList) {
            b.delete(
              rssSources,
              RssSourcesCompanion(sourceUrl: Value(rs.sourceUrl)),
            );
          }
        });
      }
    });
  }

  /// 更新 订阅源（统一接口，支持单个或批量）
  ///
  /// 对应原项目 RssSourceDao.kt Line 107-108
  Future<void> updateRssSource({
    rs.RssSource? rssSource,
    List<rs.RssSource>? rssSourcesList,
  }) async {
    await transaction(() async {
      if (rssSource != null) {
        // 单个更新
        await (update(rssSources)
              ..where((tbl) => tbl.sourceUrl.equals(rssSource.sourceUrl)))
            .write(_rssSourceToCompanion(rssSource));
      }

      if (rssSourcesList != null && rssSourcesList.isNotEmpty) {
        // 批量更新
        await batch((b) {
          for (final rs in rssSourcesList) {
            b.update(
              rssSources,
              _rssSourceToCompanion(rs),
              where: (tbl) => tbl.sourceUrl.equals(rs.sourceUrl),
            );
          }
        });
      }
    });
  }

  /// 启用/禁用 订阅源（统一接口，支持单个或批量）
  ///
  /// 对应原项目 RssSourceDao.kt Line 128-129
  Future<void> enableRssSource({
    String? sourceUrl,
    bool? enable,
    List<rs.RssSource>? rssSourcesList,
  }) async {
    if (enable == null) {
      throw ArgumentError('enable 参数不能为空');
    }

    await transaction(() async {
      if (sourceUrl != null && sourceUrl.isNotEmpty) {
        // 单个启用/禁用
        await (update(rssSources)
              ..where((tbl) => tbl.sourceUrl.equals(sourceUrl)))
            .write(RssSourcesCompanion(enabled: Value(enable ? 1 : 0)));
      }

      if (rssSourcesList != null && rssSourcesList.isNotEmpty) {
        // 批量启用/禁用
        await batch((b) {
          for (final rs in rssSourcesList) {
            b.update(
              rssSources,
              RssSourcesCompanion(enabled: Value(enable ? 1 : 0)),
              where: (tbl) => tbl.sourceUrl.equals(rs.sourceUrl),
            );
          }
        });
      }
    });
  }

  /// 更新排序（统一接口，支持单个或批量）
  ///
  /// 对应原项目类似 BookSourceDao 的 upOrder 方法
  Future<void> upOrderRssSource({
    String? sourceUrl,
    int? customOrder,
    rs.RssSource? rssSource,
    List<rs.RssSource>? rssSourcesList,
  }) async {
    await transaction(() async {
      if (sourceUrl != null && sourceUrl.isNotEmpty && customOrder != null) {
        // 单个更新排序
        await (update(rssSources)
              ..where((tbl) => tbl.sourceUrl.equals(sourceUrl)))
            .write(RssSourcesCompanion(customOrder: Value(customOrder)));
      }

      if (rssSource != null) {
        // 按实体更新排序
        await (update(
          rssSources,
        )..where((tbl) => tbl.sourceUrl.equals(rssSource.sourceUrl))).write(
          RssSourcesCompanion(customOrder: Value(rssSource.customOrder)),
        );
      }

      if (rssSourcesList != null && rssSourcesList.isNotEmpty) {
        // 批量更新排序
        await batch((b) {
          for (final rs in rssSourcesList) {
            b.update(
              rssSources,
              RssSourcesCompanion(customOrder: Value(rs.customOrder)),
              where: (tbl) => tbl.sourceUrl.equals(rs.sourceUrl),
            );
          }
        });
      }
    });
  }

  /// 更新分组（统一接口，支持单个或批量）
  ///
  /// 对应原项目类似 BookSourceDao 的 upGroup 方法
  Future<void> upGroupRssSource({
    String? sourceUrl,
    String? sourceGroup,
    List<rs.RssSource>? rssSourcesList,
  }) async {
    await transaction(() async {
      if (sourceUrl != null && sourceUrl.isNotEmpty) {
        // 单个更新分组
        await (update(rssSources)
              ..where((tbl) => tbl.sourceUrl.equals(sourceUrl)))
            .write(RssSourcesCompanion(sourceGroup: Value(sourceGroup)));
      }

      if (rssSourcesList != null && rssSourcesList.isNotEmpty) {
        // 批量更新分组
        await batch((b) {
          for (final rs in rssSourcesList) {
            b.update(
              rssSources,
              RssSourcesCompanion(sourceGroup: Value(rs.sourceGroup)),
              where: (tbl) => tbl.sourceUrl.equals(rs.sourceUrl),
            );
          }
        });
      }
    });
  }

  // ==================== 属性方法 ====================

  /// 获取最小排序值（对应原项目 minOrder）
  ///
  /// 对应原项目 RssSourceDao.kt Line 98-99:
  /// @get:Query("select min(customOrder) from rssSources")
  /// val minOrder: Int
  Future<int> get minOrder async {
    final result = await (selectOnly(
      rssSources,
    )..addColumns([rssSources.customOrder.min()])).getSingleOrNull();
    return result?.read(rssSources.customOrder.min()) ?? 0;
  }

  /// 获取最大排序值（对应原项目 maxOrder）
  ///
  /// 对应原项目 RssSourceDao.kt Line 101-102:
  /// @get:Query("select max(customOrder) from rssSources")
  /// val maxOrder: Int
  Future<int> get maxOrder async {
    final result = await (selectOnly(
      rssSources,
    )..addColumns([rssSources.customOrder.max()])).getSingleOrNull();
    return result?.read(rssSources.customOrder.max()) ?? 0;
  }

  /// 获取所有 订阅源（对应原项目 all）
  ///
  /// 对应原项目 RssSourceDao.kt Line 28:
  /// @get:Query("select * from rssSources order by customOrder asc")
  /// val all: List< RssSource >
  Future<List<rs.RssSource>> get all async {
    final query = select(rssSources)
      ..orderBy([(t) => OrderingTerm(expression: t.customOrder)]);
    final rows = await query.get();
    return rows.map(_mapToRssSource).toList();
  }

  /// 获取所有未处理的分组列表
  ///对应原项目 RssSourceDao.kt - val allGroupsUnProcessed:List< String >
  Future<List<String>> get allGroupsUnProcessed async {
    final query = customSelect(
      'SELECT DISTINCT source_group FROM rssSources WHERE trim(source_group) <> \'\'',
      readsFrom: {rssSources},
    );

    final rows = await query.get();
    return rows
        .map((row) => row.read<String>('source_group'))
        .where((s) => s.isNotEmpty)
        .toList();
  }

  // ==================== 分组处理方法 ====================

  /// 获取所有分组（对应原项目 allGroups）
  Future<List<String>> allGroups() async {
    // 对应原项目 RssSourceDao.kt Line 143
    // fun allGroups(): List<String> = dealGroups(allGroupsUnProcessed)
    final rawGroups = await _getAllGroupsUnProcessed();
    return _dealGroups(rawGroups);
  }

  /// 获取所有未处理的分组列表（内部方法）
  Future<List<String>> _getAllGroupsUnProcessed() async {
    // 对应原项目 RssSourceDao.kt Line 95-96
    // select distinct sourceGroup from rssSources where trim(sourceGroup) <> ''
    // 使用 customSelect 因为需要 trim() 函数
    final query = customSelect(
      'SELECT DISTINCT source_group FROM rssSources WHERE trim(source_group) <> \'\'',
      readsFrom: {rssSources},
    );

    final rows = await query.get();
    return rows
        .map((row) => row.read<String>('source_group'))
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// 处理分组列表（分割、去重、排序）（对应原项目 dealGroups）
  List<String> _dealGroups(List<String> list) {
    // 对应原项目 RssSourceDao.kt Line 131-141
    // private fun dealGroups(list: List<String>): List<String>
    final groups = <String>{};

    for (final item in list) {
      // 使用 AppPattern.splitGroupRegex 分割分组字符串
      final splitGroups = item.split(AppPattern.splitGroupRegex);
      for (final group in splitGroups) {
        final trimmed = group.trim();
        if (trimmed.isNotEmpty) {
          groups.add(trimmed);
        }
      }
    }

    // 按中文排序（对应原项目 RssSourceDao.kt Line 139: o1.cnCompare(o2)）
    return groups.toList()..sort((a, b) => a.cnCompare(b));
  }

  // ==================== 流式查询方法（使用 Drift watch()）====================

  /// 流式获取所有 订阅源（对应原项目 flowAll）
  Stream<List<rs.RssSource>> flowAll() {
    // 对应原项目 RssSourceDao.kt Line 33-34
    // SELECT * FROM rssSources order by customOrder
    return (select(rssSources)
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式搜索 订阅源（对应原项目 flowSearch）
  Stream<List<rs.RssSource>> flowSearch(String key) {
    // 对应原项目 RssSourceDao.kt Line 36-44
    return (select(rssSources)
          ..where(
            (t) =>
                t.sourceName.like('%$key%') |
                t.sourceUrl.like('%$key%') |
                t.sourceGroup.like('%$key%') |
                t.sourceComment.like('%$key%'),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式分组搜索（对应原项目 flowGroupSearch）
  Stream<List<rs.RssSource>> flowGroupSearch(String key) {
    // 对应原项目 RssSourceDao.kt Line 46-54
    return (select(rssSources)
          ..where(
            (t) =>
                t.sourceGroup.equals(key) |
                t.sourceGroup.like('$key,%') |
                t.sourceGroup.like(',$key') |
                t.sourceGroup.like(',$key,%'),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式获取启用的 订阅源（对应原项目 flowEnabled）
  Stream<List<rs.RssSource>> flowEnabled() {
    // 对应原项目 RssSourceDao.kt Line 56-57
    // SELECT * FROM rssSources where enabled = 1 order by customOrder
    return (select(rssSources)
          ..where((t) => t.enabled.equals(1))
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式获取禁用的 订阅源（对应原项目 flowDisabled）
  Stream<List<rs.RssSource>> flowDisabled() {
    // 对应原项目 RssSourceDao.kt Line 59-60
    // SELECT * FROM rssSources where enabled = 0 order by customOrder
    return (select(rssSources)
          ..where((t) => t.enabled.equals(0))
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式获取需要登录的 订阅源（对应原项目 flowLogin）
  Stream<List<rs.RssSource>> flowLogin() {
    // 对应原项目 RssSourceDao.kt Line 62-63
    // select * from rssSources where loginUrl is not null and loginUrl != ''
    return (select(rssSources)
          ..where((t) => t.loginUrl.isNotNull() & t.loginUrl.isNotValue('')))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式获取未分组的 订阅源（对应原项目 flowNoGroup）
  Stream<List<rs.RssSource>> flowNoGroup() {
    // 对应原项目 RssSourceDao.kt Line 65-66
    // select * from rssSources where sourceGroup is null or sourceGroup = '' or sourceGroup like '%未分组%'
    return (select(rssSources)..where(
          (t) =>
              t.sourceGroup.isNull() |
              t.sourceGroup.equals('') |
              t.sourceGroup.like('%未分组%'),
        ))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式搜索启用的 订阅源（对应原项目 flowEnabled(searchKey)）
  Stream<List<rs.RssSource>> flowEnabledSearch(String searchKey) {
    // 对应原项目 RssSourceDao.kt Line 69-77
    return (select(rssSources)
          ..where(
            (t) =>
                t.enabled.equals(1) &
                (t.sourceName.like('%$searchKey%') |
                    t.sourceGroup.like('%$searchKey%') |
                    t.sourceUrl.like('%$searchKey%') |
                    t.sourceComment.like('%$searchKey%')),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式获取指定分组的启用 订阅源（对应原项目 flowEnabledByGroup）
  Stream<List<rs.RssSource>> flowEnabledByGroup(String searchKey) {
    // 对应原项目 RssSourceDao.kt Line 79-87
    return (select(rssSources)
          ..where(
            (t) =>
                t.enabled.equals(1) &
                (t.sourceGroup.equals(searchKey) |
                    t.sourceGroup.like('$searchKey,%') |
                    t.sourceGroup.like(',$searchKey') |
                    t.sourceGroup.like(',$searchKey,%')),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式获取所有分组列表（对应原项目 flowGroupsUnProcessed）
  Stream<List<String>> flowGroupsUnProcessed() {
    // 对应原项目 RssSourceDao.kt Line 89-90
    // select distinct sourceGroup from rssSources where trim(sourceGroup) <> ''
    final query = customSelect(
      'SELECT DISTINCT source_group FROM rssSources WHERE source_group IS NOT NULL AND TRIM(source_group) <> \'\'',
      readsFrom: {rssSources},
    );

    return query.watch().map((rows) {
      final groups = <String>{};
      for (final row in rows) {
        final groupStr = row.read<String?>('source_group');
        if (groupStr != null && groupStr.isNotEmpty) {
          final splitGroups = groupStr.split(AppPattern.splitGroupRegex);
          for (final group in splitGroups) {
            final trimmed = group.trim();
            if (trimmed.isNotEmpty) {
              groups.add(trimmed);
            }
          }
        }
      }
      return groups.toList()..sort((a, b) => a.cnCompare(b));
    });
  }

  /// 流式获取启用 订阅源的分组列表（对应原项目 flowEnabledGroupsUnProcessed）
  Stream<List<String>> flowEnabledGroupsUnProcessed() {
    // 对应原项目 RssSourceDao.kt Line 92-93
    // select distinct sourceGroup from rssSources where trim(sourceGroup) <> '' and enabled = 1
    final query = customSelect(
      'SELECT DISTINCT source_group FROM rssSources WHERE enabled = 1 AND source_group IS NOT NULL AND TRIM(source_group) <> \'\'',
      readsFrom: {rssSources},
    );

    return query.watch().map((rows) {
      final groups = <String>{};
      for (final row in rows) {
        final groupStr = row.read<String?>('source_group');
        if (groupStr != null && groupStr.isNotEmpty) {
          final splitGroups = groupStr.split(AppPattern.splitGroupRegex);
          for (final group in splitGroups) {
            final trimmed = group.trim();
            if (trimmed.isNotEmpty) {
              groups.add(trimmed);
            }
          }
        }
      }
      return groups.toList()..sort((a, b) => a.cnCompare(b));
    });
  }

  /// 流式获取所有分组（处理后）（对应原项目 flowGroups）
  Stream<List<String>> flowGroups() {
    // 对应原项目 RssSourceDao.kt Line 145-149
    return flowGroupsUnProcessed().map((list) => _dealGroups(list));
  }

  /// 流式获取启用分组（处理后）（对应原项目 flowEnabledGroups）
  Stream<List<String>> flowEnabledGroups() {
    // 对应原项目 RssSourceDao.kt Line 151-155
    return flowEnabledGroupsUnProcessed().map((list) => _dealGroups(list));
  }

  // ==================== 私有方法 ====================

  /// 将 Drift 行数据映射到 RssSource 实体
  rs.RssSource _mapToRssSource(dynamic row) {
    return rs.RssSource(
      sourceUrl: row.sourceUrl as String,
      sourceName: row.sourceName as String,
      sourceIcon: row.sourceIcon as String? ?? '',
      sourceGroup: row.sourceGroup as String?,
      sourceComment: row.sourceComment as String?,
      jsLib: row.jsLib as String?,
      enabledCookieJar: (row.enabledCookieJar as int?) == 1,
      loginCheckJs: row.loginCheckJs as String?,
      coverDecodeJs: row.coverDecodeJs as String?,
      sortUrl: row.sortUrl as String?,
      articleStyle: row.articleStyle as int,
      ruleArticles: row.ruleArticles as String?,
      ruleNextPage: row.ruleNextPage as String?,
      ruleTitle: row.ruleTitle as String?,
      rulePubDate: row.rulePubDate as String?,
      ruleDescription: row.ruleDescription as String?,
      ruleImage: row.ruleImage as String?,
      ruleLink: row.ruleLink as String?,
      ruleContent: row.ruleContent as String?,
      contentWhitelist: row.contentWhitelist as String?,
      contentBlacklist: row.contentBlacklist as String?,
      shouldOverrideUrlLoading: row.shouldOverrideUrlLoading as String?,
      style: row.style as String?,
      header: row.header as String?,
      singleUrl: (row.singleUrl as int) == 1, // int -> bool
      loginUrl: row.loginUrl as String?,
      loginUi: row.loginUi as String?,
      enabled: (row.enabled as int) == 1, // int -> bool
      variableComment: row.variableComment as String?,
      customOrder: row.customOrder as int,
      concurrentRate: row.concurrentRate as String?,
      // v83 → v84 新增字段（对应上游 RssSource）
      startStyle: row.startStyle as String?,
      startHtml: row.startHtml as String?,
      startJs: row.startJs as String?,
      preloadJs: row.preloadJs as String?,
      searchUrl: row.searchUrl as String?,
      nextContentUrl: row.nextContentUrl as String?,
      type: (row.type as int?) ?? 0,
      cacheFirst: ((row.cacheFirst as int?) ?? 0) == 1, // int -> bool
      enableJs: ((row.enableJs as int?) ?? 1) == 1,
      loadWithBaseUrl: ((row.loadWithBaseUrl as int?) ?? 1) == 1,
      injectJs: row.injectJs as String?,
      lastUpdateTime: (row.lastUpdateTime as int?) ?? 0,
      // D-P1-1 新增字段（表已加列，此前读取映射也漏了）
      preload: ((row.preload as int?) ?? 0) == 1,
      enableReadRecord: ((row.enableReadRecord as int?) ?? 1) == 1,
      showWebLog: ((row.showWebLog as int?) ?? 0) == 1,
    );
  }

  /// 将 RssSource 实体转换为 Drift Companion
  RssSourcesCompanion _rssSourceToCompanion(rs.RssSource rssSource) {
    return RssSourcesCompanion(
      sourceUrl: Value(rssSource.sourceUrl),
      sourceName: Value(rssSource.sourceName),
      sourceIcon: Value(rssSource.sourceIcon),
      sourceGroup: Value(rssSource.sourceGroup),
      sourceComment: Value(rssSource.sourceComment),
      jsLib: Value(rssSource.jsLib),
      enabledCookieJar: Value(rssSource.enabledCookieJar ? 1 : 0),
      loginCheckJs: Value(rssSource.loginCheckJs),
      coverDecodeJs: Value(rssSource.coverDecodeJs),
      sortUrl: Value(rssSource.sortUrl),
      articleStyle: Value(rssSource.articleStyle),
      ruleArticles: Value(rssSource.ruleArticles),
      ruleNextPage: Value(rssSource.ruleNextPage),
      ruleTitle: Value(rssSource.ruleTitle),
      rulePubDate: Value(rssSource.rulePubDate),
      ruleDescription: Value(rssSource.ruleDescription),
      ruleImage: Value(rssSource.ruleImage),
      ruleLink: Value(rssSource.ruleLink),
      ruleContent: Value(rssSource.ruleContent),
      contentWhitelist: Value(rssSource.contentWhitelist),
      contentBlacklist: Value(rssSource.contentBlacklist),
      shouldOverrideUrlLoading: Value(rssSource.shouldOverrideUrlLoading),
      style: Value(rssSource.style),
      header: Value(rssSource.header),
      singleUrl: Value(rssSource.singleUrl ? 1 : 0), // bool -> int
      loginUrl: Value(rssSource.loginUrl),
      loginUi: Value(rssSource.loginUi),
      enabled: Value(rssSource.enabled ? 1 : 0), // bool -> int
      variableComment: Value(rssSource.variableComment),
      customOrder: Value(rssSource.customOrder),
      concurrentRate: Value(rssSource.concurrentRate),
      // v83 → v84 新增字段（对应上游 RssSource）
      startStyle: Value(rssSource.startStyle),
      startHtml: Value(rssSource.startHtml),
      startJs: Value(rssSource.startJs),
      preloadJs: Value(rssSource.preloadJs),
      searchUrl: Value(rssSource.searchUrl),
      nextContentUrl: Value(rssSource.nextContentUrl),
      type: Value(rssSource.type),
      cacheFirst: Value(rssSource.cacheFirst ? 1 : 0), // bool -> int
      enableJs: Value(rssSource.enableJs ? 1 : 0),
      loadWithBaseUrl: Value(rssSource.loadWithBaseUrl ? 1 : 0),
      injectJs: Value(rssSource.injectJs),
      lastUpdateTime: Value(rssSource.lastUpdateTime),
      // D-P1-1 新增字段：表已加列，但此前这三处映射都漏了
      preload: Value(rssSource.preload ? 1 : 0),
      enableReadRecord: Value(rssSource.enableReadRecord ? 1 : 0),
      showWebLog: Value(rssSource.showWebLog ? 1 : 0),
    );
  }
}
