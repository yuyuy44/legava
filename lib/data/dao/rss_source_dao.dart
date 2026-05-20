/// RssSourceDao - 使用 Drift ORM 实现
///
/// 对应原项目的 RssSourceDao.kt
library;

import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/rss_source.dart' as rs;
import '../../constants/app_pattern.dart'; // AppPattern

part 'rss_source_dao.g.dart';

/// RssSourceDao 使用 Drift 实现
@DriftAccessor(tables: [RssSources])
class RssSourceDao extends DatabaseAccessor<AppDatabase>
    with _$RssSourceDaoMixin {
  RssSourceDao(super.db);

  // ==================== 核心查询方法 ====================

  /// 根据 URL 获取 RSS 源（对应原项目 getByKey）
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

  /// 根据多个 URL 获取 RSS 源列表（对应原项目 getRssSources）
  Future<List<rs.RssSource>> getRssSources(List<String> sourceUrls) async {
    // 对应原项目 RssSourceDao.kt Line 24-25
    // select * from rssSources where sourceUrl in (:sourceUrls)
    final rows = await (select(
      rssSources,
    )..where((t) => t.sourceUrl.isIn(sourceUrls))).get();
    return rows.map((row) => _mapToRssSource(row)).toList();
  }

  /// 获取所有 RSS 源（对应原项目 all）
  Future<List<rs.RssSource>> getAll() async {
    // 对应原项目 RssSourceDao.kt Line 27-28
    // SELECT * FROM rssSources order by customOrder
    final rows = await (select(
      rssSources,
    )..orderBy([(t) => OrderingTerm.asc(t.customOrder)])).get();
    return rows.map((row) => _mapToRssSource(row)).toList();
  }

  /// 获取 RSS 源数量（对应原项目 size）
  Future<int> getSize() async {
    // 对应原项目 RssSourceDao.kt Line 30-31
    // select count(sourceUrl) from rssSources
    final result = await (selectOnly(
      rssSources,
    )..addColumns([rssSources.sourceUrl.count()])).getSingleOrNull();
    return result?.read(rssSources.sourceUrl.count()) ?? 0;
  }

  /// 检查 RSS 源是否存在（对应原项目 has）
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

  /// 搜索 RSS 源（普通查询版本，用于兼容）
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

  /// 根据分组获取 RSS 源（对应原项目 getByGroup）
  Future<List<rs.RssSource>> getByGroup(String group) async {
    // 对应原项目 RssSourceDao.kt Line 122-123
    // select * from rssSources where sourceGroup like '%' || :group || '%'
    final rows = await (select(
      rssSources,
    )..where((t) => t.sourceGroup.like('%$group%'))).get();
    return rows.map((row) => _mapToRssSource(row)).toList();
  }

  /// 获取未分组的 RSS 源（对应原项目 noGroup）
  Future<List<rs.RssSource>> getNoGroup() async {
    // 对应原项目 RssSourceDao.kt Line 119-120
    // select * from rssSources where sourceGroup is null or sourceGroup = ''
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

  /// 删除默认 RSS 源（对应原项目 deleteDefault）
  Future<void> deleteDefault() async {
    // 对应原项目 RssSourceDao.kt Line 116-117
    // delete from rssSources where sourceGroup like 'legado'
    await (delete(
      rssSources,
    )..where((tbl) => tbl.sourceGroup.like('legado'))).go();
  }

  /// 插入 RSS 源（统一接口，支持单个或批量）
  ///
  /// 对应原项目 RssSourceDao.kt Line 104-105
  /// @Insert(onConflict = OnConflictStrategy.REPLACE)
  Future<void> insertRssSource({
    rs.RssSource? rssSource,
    List<rs.RssSource>? rssSourcesList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Transaction）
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
        for (final rs in rssSourcesList) {
          await into(
            rssSources,
          ).insert(_rssSourceToCompanion(rs), mode: InsertMode.insertOrReplace);
        }
      }
    });
  }

  /// 删除 RSS 源（统一接口，支持按实体、URL 或批量删除）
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
        for (final rs in rssSourcesList) {
          await (delete(
            rssSources,
          )..where((tbl) => tbl.sourceUrl.equals(rs.sourceUrl))).go();
        }
      }
    });
  }

  /// 更新 RSS 源（统一接口，支持单个或批量）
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
        for (final rs in rssSourcesList) {
          await (update(rssSources)
                ..where((tbl) => tbl.sourceUrl.equals(rs.sourceUrl)))
              .write(_rssSourceToCompanion(rs));
        }
      }
    });
  }

  /// 启用/禁用 RSS 源（统一接口，支持单个或批量）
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
        for (final rs in rssSourcesList) {
          await (update(rssSources)
                ..where((tbl) => tbl.sourceUrl.equals(rs.sourceUrl)))
              .write(RssSourcesCompanion(enabled: Value(enable ? 1 : 0)));
        }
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
        for (final rs in rssSourcesList) {
          await (update(rssSources)
                ..where((tbl) => tbl.sourceUrl.equals(rs.sourceUrl)))
              .write(RssSourcesCompanion(customOrder: Value(rs.customOrder)));
        }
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
        for (final rs in rssSourcesList) {
          await (update(rssSources)
                ..where((tbl) => tbl.sourceUrl.equals(rs.sourceUrl)))
              .write(RssSourcesCompanion(sourceGroup: Value(rs.sourceGroup)));
        }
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

  /// 获取所有 RSS 源（对应原项目 all）
  ///
  /// 对应原项目 RssSourceDao.kt Line 28:
  /// @get:Query("select * from rssSources order by customOrder asc")
  /// val all: List< RssSource >
  Future<List<rs.RssSource>> get all async {
    final query = select(rssSources)
      ..orderBy([
        (t) => OrderingTerm(expression: t.customOrder, mode: OrderingMode.asc),
      ]);
    final rows = await query.get();
    return rows.map(_mapToRssSource).toList();
  }

  /// 获取所有未处理的分组列表（对应原项目 allGroupsUnProcessed）
  Future<List<String>> getAllGroupsUnProcessed() async {
    // 对应原项目 RssSourceDao.kt Line 95-96
    // select distinct sourceGroup from rssSources where trim(sourceGroup) <> ''
    final query = customSelect(
      'SELECT DISTINCT sourceGroup FROM rssSources WHERE trim(sourceGroup) <> \'\'',
      readsFrom: {rssSources},
    );

    final rows = await query.get();
    return rows
        .map((row) => row.read<String>('sourceGroup'))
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
      'SELECT DISTINCT sourceGroup FROM rssSources WHERE trim(sourceGroup) <> \'\'',
      readsFrom: {rssSources},
    );

    final rows = await query.get();
    return rows
        .map((row) => row.read<String>('sourceGroup'))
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

    // 按中文排序（使用 Dart 默认排序，对于中文也能正确排序）
    return groups.toList()..sort();
  }

  // ==================== 流式查询方法（使用 Drift watch()）====================

  /// 流式获取所有 RSS 源（对应原项目 flowAll）
  Stream<List<rs.RssSource>> flowAll() {
    // 对应原项目 RssSourceDao.kt Line 33-34
    // SELECT * FROM rssSources order by customOrder
    return (select(rssSources)
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式搜索 RSS 源（对应原项目 flowSearch）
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

  /// 流式获取启用的 RSS 源（对应原项目 flowEnabled）
  Stream<List<rs.RssSource>> flowEnabled() {
    // 对应原项目 RssSourceDao.kt Line 56-57
    // SELECT * FROM rssSources where enabled = 1 order by customOrder
    return (select(rssSources)
          ..where((t) => t.enabled.equals(1))
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式获取禁用的 RSS 源（对应原项目 flowDisabled）
  Stream<List<rs.RssSource>> flowDisabled() {
    // 对应原项目 RssSourceDao.kt Line 59-60
    // SELECT * FROM rssSources where enabled = 0 order by customOrder
    return (select(rssSources)
          ..where((t) => t.enabled.equals(0))
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式获取需要登录的 RSS 源（对应原项目 flowLogin）
  Stream<List<rs.RssSource>> flowLogin() {
    // 对应原项目 RssSourceDao.kt Line 62-63
    // select * from rssSources where loginUrl is not null and loginUrl != ''
    return (select(rssSources)
          ..where((t) => t.loginUrl.isNotNull() & t.loginUrl.isNotValue('')))
        .watch()
        .map((rows) => rows.map((row) => _mapToRssSource(row)).toList());
  }

  /// 流式获取未分组的 RSS 源（对应原项目 flowNoGroup）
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

  /// 流式搜索启用的 RSS 源（对应原项目 flowEnabled(searchKey)）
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

  /// 流式获取指定分组的启用 RSS 源（对应原项目 flowEnabledByGroup）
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
      'SELECT DISTINCT sourceGroup FROM rssSources WHERE sourceGroup IS NOT NULL AND TRIM(sourceGroup) <> \'\'',
      readsFrom: {rssSources},
    );

    return query.watch().map((rows) {
      final groups = <String>{};
      for (final row in rows) {
        final groupStr = row.read<String?>('sourceGroup');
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
      return groups.toList()..sort();
    });
  }

  /// 流式获取启用 RSS 源的分组列表（对应原项目 flowEnabledGroupsUnProcessed）
  Stream<List<String>> flowEnabledGroupsUnProcessed() {
    // 对应原项目 RssSourceDao.kt Line 92-93
    // select distinct sourceGroup from rssSources where trim(sourceGroup) <> '' and enabled = 1
    final query = customSelect(
      'SELECT DISTINCT sourceGroup FROM rssSources WHERE enabled = 1 AND sourceGroup IS NOT NULL AND TRIM(sourceGroup) <> \'\'',
      readsFrom: {rssSources},
    );

    return query.watch().map((rows) {
      final groups = <String>{};
      for (final row in rows) {
        final groupStr = row.read<String?>('sourceGroup');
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
      return groups.toList()..sort();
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
      style: row.style as String?,
      header: row.header as String?,
      singleUrl: (row.singleUrl as int) == 1, // int -> bool
      loginUrl: row.loginUrl as String?,
      loginUi: row.loginUi as String?,
      enabled: (row.enabled as int) == 1, // int -> bool
      variableComment: row.variableComment as String?,
      customOrder: row.customOrder as int,
      concurrentRate: row.concurrentRate as String?,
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
      style: Value(rssSource.style),
      header: Value(rssSource.header),
      singleUrl: Value(rssSource.singleUrl ? 1 : 0), // bool -> int
      loginUrl: Value(rssSource.loginUrl),
      loginUi: Value(rssSource.loginUi),
      enabled: Value(rssSource.enabled ? 1 : 0), // bool -> int
      variableComment: Value(rssSource.variableComment),
      customOrder: Value(rssSource.customOrder),
      concurrentRate: Value(rssSource.concurrentRate),
    );
  }
}
