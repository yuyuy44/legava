/// ReplaceRuleDao - 使用 Drift ORM 实现
///
/// 对应原项目的 ReplaceRuleDao.kt
library;

import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/replace_rule.dart' as rr;
import '../../utils/string_extensions.dart'; // cnCompare 扩展方法
import '../../constants/app_pattern.dart'; // AppPattern

part 'replace_rule_dao.g.dart';

/// ReplaceRuleDao 使用 Drift 实现
@DriftAccessor(tables: [ReplaceRules])
class ReplaceRuleDao extends DatabaseAccessor<AppDatabase>
    with _$ReplaceRuleDaoMixin {
  ReplaceRuleDao(super.db);

  // ==================== 流式查询方法（使用 Drift watch()）====================

  /// 流式获取所有替换规则（对应原项目 flowAll）
  Stream<List<rr.ReplaceRule>> flowAll() {
    // 对应原项目 ReplaceRuleDao.kt Line 22-23
    // SELECT * FROM replace_rules ORDER BY sortOrder ASC
    return (select(replaceRules)
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToReplaceRule(row)).toList());
  }

  /// 流式搜索替换规则（对应原项目 flowSearch）
  Stream<List<rr.ReplaceRule>> flowSearch(String key) {
    // 对应原项目 ReplaceRuleDao.kt Line 25-26
    // SELECT * FROM replace_rules where `group` like :key or name like :key ORDER BY sortOrder ASC
    return (select(replaceRules)
          ..where((t) => t.group.like('%$key%') | t.name.like('%$key%'))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToReplaceRule(row)).toList());
  }

  /// 流式按分组搜索替换规则（对应原项目 flowGroupSearch）
  Stream<List<rr.ReplaceRule>> flowGroupSearch(String key) {
    // 对应原项目 ReplaceRuleDao.kt Line 28-29
    // SELECT * FROM replace_rules where `group` like :key ORDER BY sortOrder ASC
    return (select(replaceRules)
          ..where((t) => t.group.like('%$key%'))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToReplaceRule(row)).toList());
  }

  // ==================== 普通查询方法 ====================

  /// 获取所有替换规则（对应原项目 val all）
  ///
  /// 对应原项目 ReplaceRuleDao.kt Line 44:
  /// @get:Query("SELECT * FROM replace_rules ORDER BY sortOrder ASC")
  /// val all: List< ReplaceRule >
  Future<List<rr.ReplaceRule>> get all async {
    // 对应原项目 ReplaceRuleDao.kt Line 43-44
    // SELECT * FROM replace_rules ORDER BY sortOrder ASC
    final rows = await (select(
      replaceRules,
    )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();
    return rows.map((row) => _mapToReplaceRule(row)).toList();
  }

  /// 获取所有启用的替换规则
  ///对应原项目 ReplaceRuleDao.kt - val allEnabled:List< ReplaceRule >
  Future<List<rr.ReplaceRule>> get allEnabled async {
    final rows =
        await (select(replaceRules)
              ..where((t) => t.isEnabled.equals(1))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();
    return rows.map((row) => _mapToReplaceRule(row)).toList();
  }

  /// 根据 ID 查找替换规则（对应原项目 findById）
  Future<rr.ReplaceRule?> findById(int id) async {
    // 对应原项目 ReplaceRuleDao.kt Line 52-53
    // SELECT * FROM replace_rules WHERE id = :id
    final row = await (select(
      replaceRules,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row != null ? _mapToReplaceRule(row) : null;
  }

  /// 根据 ID 列表查找替换规则（对应原项目 findByIds）
  Future<List<rr.ReplaceRule>> findByIds(List<int> ids) async {
    // 对应原项目 ReplaceRuleDao.kt Line 55-56
    // SELECT * FROM replace_rules WHERE id in (:ids)
    if (ids.isEmpty) return [];

    final rows = await (select(
      replaceRules,
    )..where((t) => t.id.isIn(ids))).get();
    return rows.map((row) => _mapToReplaceRule(row)).toList();
  }

  /// 查找可手动选择的替换规则（对应原项目 findManualCandidates）
  ///
  /// 排除「既不作用标题也不作用正文」的规则——它们对本书排版没有任何影响，
  /// 列出来只会让人误选。上游还有 scopeSource 维度（纯书源替换），
  /// legava 的 replace_rules 表没有该列，用等价条件：
  /// ```sql
  /// SELECT * FROM replace_rules
  /// WHERE scopeTitle = 1 OR scopeContent = 1
  /// ORDER BY sortOrder ASC
  /// ```
  Future<List<rr.ReplaceRule>> findManualCandidates() async {
    final rows =
        await (select(replaceRules)
              ..where(
                (t) => t.scopeTitle.equals(1) | t.scopeContent.equals(1),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();
    return rows.map((row) => _mapToReplaceRule(row)).toList();
  }

  /// 根据内容作用域查找启用的替换规则（对应原项目 findEnabledByContentScope）
  Future<List<rr.ReplaceRule>> findEnabledByContentScope(
    String name,
    String origin,
  ) async {
    // 对应原项目 ReplaceRuleDao.kt Line 58-64
    // SELECT * FROM replace_rules WHERE isEnabled = 1 and scopeContent = 1
    // AND (scope LIKE '%' || :name || '%' or scope LIKE '%' || :origin || '%' or scope is null or scope = '')
    // and (excludeScope is null or (excludeScope not LIKE '%' || :name || '%' and excludeScope not LIKE '%' || :origin || '%'))
    // order by sortOrder
    final rows =
        await (select(replaceRules)
              ..where(
                (t) =>
                    t.isEnabled.equals(1) &
                    t.scopeContent.equals(1) &
                    (t.scope.like('%$name%') |
                        t.scope.like('%$origin%') |
                        t.scope.isNull() |
                        t.scope.equals('')) &
                    (t.excludeScope.isNull() |
                        (t.excludeScope.like('%$name%').not() &
                            t.excludeScope.like('%$origin%').not())),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();
    return rows.map((row) => _mapToReplaceRule(row)).toList();
  }

  /// 根据标题作用域查找启用的替换规则（对应原项目 findEnabledByTitleScope）
  Future<List<rr.ReplaceRule>> findEnabledByTitleScope(
    String name,
    String origin,
  ) async {
    // 对应原项目 ReplaceRuleDao.kt Line 66-72
    // SELECT * FROM replace_rules WHERE isEnabled = 1 and scopeTitle = 1
    // AND (scope LIKE '%' || :name || '%' or scope LIKE '%' || :origin || '%' or scope is null or scope = '')
    // and (excludeScope is null or (excludeScope not LIKE '%' || :name || '%' and excludeScope not LIKE '%' || :origin || '%'))
    // order by sortOrder
    final rows =
        await (select(replaceRules)
              ..where(
                (t) =>
                    t.isEnabled.equals(1) &
                    t.scopeTitle.equals(1) &
                    (t.scope.like('%$name%') |
                        t.scope.like('%$origin%') |
                        t.scope.isNull() |
                        t.scope.equals('')) &
                    (t.excludeScope.isNull() |
                        (t.excludeScope.like('%$name%').not() &
                            t.excludeScope.like('%$origin%').not())),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();
    return rows.map((row) => _mapToReplaceRule(row)).toList();
  }

  /// 根据分组获取替换规则（对应原项目 getByGroup）
  Future<List<rr.ReplaceRule>> getByGroup(String group) async {
    // 对应原项目 ReplaceRuleDao.kt Line 74-75
    // select * from replace_rules where `group` like '%' || :group || '%'
    final rows = await (select(
      replaceRules,
    )..where((t) => t.group.like('%$group%'))).get();
    return rows.map((row) => _mapToReplaceRule(row)).toList();
  }

  /// 获取未分组的替换规则
  ///对应原项目 ReplaceRuleDao.kt - val noGroup:List< ReplaceRule >
  Future<List<rr.ReplaceRule>> get noGroup async {
    final rows = await (select(
      replaceRules,
    )..where((t) => t.group.isNull() | t.group.equals(''))).get();
    return rows.map((row) => _mapToReplaceRule(row)).toList();
  }

  /// 流式获取未分组的替换规则（对应原项目 flowNoGroup）
  Stream<List<rr.ReplaceRule>> flowNoGroup() {
    // 对应原项目 ReplaceRuleDao.kt Line 34-35
    // select * from replace_rules where `group` is null or trim(`group`) = '' or trim(`group`) like '%未分组%'
    return (select(replaceRules)..where(
          (t) => t.group.isNull() | t.group.equals('') | t.group.like('%未分组%'),
        ))
        .watch()
        .map((rows) => rows.map((row) => _mapToReplaceRule(row)).toList());
  }

  /// 流式获取已启用的替换规则（对应原项目 BookSourceDao.flowEnabled 模式）
  Stream<List<rr.ReplaceRule>> flowEnabled() {
    return (select(replaceRules)
          ..where((t) => t.isEnabled.equals(1))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToReplaceRule(row)).toList());
  }

  /// 流式获取已禁用的替换规则（对应原项目 BookSourceDao.flowDisabled 模式）
  Stream<List<rr.ReplaceRule>> flowDisabled() {
    return (select(replaceRules)
          ..where((t) => t.isEnabled.equals(0))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToReplaceRule(row)).toList());
  }

  /// 获取所有未处理的分组列表
  ///对应原项目 ReplaceRuleDao.kt - val allGroupsUnProcessed:List< String >
  Future<List<String>> get allGroupsUnProcessed async {
    final rows =
        await (select(replaceRules)
              ..where((t) => t.group.isNotNull() & t.group.equals('').not()))
            .map((t) => t.group)
            .get();

    // 去重并过滤空字符串
    final groups = rows
        .whereType<String>()
        .where((g) => g.isNotEmpty)
        .toSet()
        .toList();
    return groups;
  }

  /// 流式获取未处理的分组列表（对应原项目 flowGroupsUnProcessed）
  Stream<List<String>> flowGroupsUnProcessed() {
    // 对应原项目 ReplaceRuleDao.kt Line 31-32
    // select `group` from replace_rules where `group` is not null and `group` <> ''
    return (select(replaceRules)
          ..where((t) => t.group.isNotNull() & t.group.equals('').not()))
        .map((t) => t.group)
        .watch()
        .map(
          (groups) =>
              groups.whereType<String>().where((g) => g.isNotEmpty).toList(),
        );
  }

  // ==================== 属性方法 ====================

  /// 获取最小排序序号
  ///对应原项目 ReplaceRuleDao.kt - val minOrder:Int
  Future<int?> get minOrder async {
    final result = await customSelect(
      'SELECT MIN(sort_order) as result FROM replace_rules',
      readsFrom: {replaceRules},
    ).getSingleOrNull();

    return result?.data['result'] as int?;
  }

  /// 获取最大排序序号
  ///对应原项目 ReplaceRuleDao.kt - val maxOrder:Int
  Future<int?> get maxOrder async {
    final result = await customSelect(
      'SELECT MAX(sort_order) as result FROM replace_rules',
      readsFrom: {replaceRules},
    ).getSingleOrNull();

    return result?.data['result'] as int?;
  }

  /// 获取摘要统计
  ///对应原项目 ReplaceRuleDao.kt - val summary:Int
  Future<int> get summary async {
    final result = await customSelect(
      'SELECT COUNT(*) - SUM(is_enabled) as result FROM replace_rules',
      readsFrom: {replaceRules},
    ).getSingleOrNull();

    return result?.data['result'] as int? ?? 0;
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入替换规则（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertReplaceRule(replaceRule: rule1)
  /// - 批量插入：insertReplaceRule(replaceRulesList: [rule1, rule2])
  /// - 同时传入：insertReplaceRule(replaceRule: r1, replaceRulesList: [r2, r3]) - 都执行
  Future<void> insertReplaceRule({
    rr.ReplaceRule? replaceRule,
    List<rr.ReplaceRule>? replaceRulesList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg）
    await transaction(() async {
      if (replaceRule != null) {
        await into(replaceRules).insert(
          _replaceRuleToCompanion(replaceRule),
          mode: InsertMode.insertOrReplace,
        );
      }

      if (replaceRulesList != null && replaceRulesList.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            replaceRules,
            replaceRulesList.map((rule) => _replaceRuleToCompanion(rule)).toList(),
          );
        });
      }
    });
  }

  /// 更新替换规则（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateReplaceRule(replaceRule: rule1)
  /// - 批量更新：updateReplaceRule(replaceRulesList: [rule1, rule2])
  /// - 同时传入：updateReplaceRule(replaceRule: r1, replaceRulesList: [r2, r3]) - 都执行
  Future<void> updateReplaceRule({
    rr.ReplaceRule? replaceRule,
    List<rr.ReplaceRule>? replaceRulesList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (replaceRule != null) {
        await (update(replaceRules)
              ..where((tbl) => tbl.id.equals(replaceRule.id)))
            .write(_replaceRuleToCompanion(replaceRule));
      }

      if (replaceRulesList != null && replaceRulesList.isNotEmpty) {
        await batch((b) {
          for (final rule in replaceRulesList) {
            b.update(
              replaceRules,
              _replaceRuleToCompanion(rule),
              where: (tbl) => tbl.id.equals(rule.id),
            );
          }
        });
      }
    });
  }

  /// 删除替换规则（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteReplaceRule(replaceRule: rule1)
  /// - 批量删除：deleteReplaceRule(replaceRulesList: [rule1, rule2])
  /// - 同时传入：deleteReplaceRule(replaceRule: r1, replaceRulesList: [r2, r3]) - 都执行
  Future<void> deleteReplaceRule({
    rr.ReplaceRule? replaceRule,
    List<rr.ReplaceRule>? replaceRulesList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (replaceRule != null) {
        await (delete(
          replaceRules,
        )..where((tbl) => tbl.id.equals(replaceRule.id))).go();
      }

      if (replaceRulesList != null && replaceRulesList.isNotEmpty) {
        await batch((b) {
          for (final rule in replaceRulesList) {
            b.delete(replaceRules, _replaceRuleToCompanion(rule));
          }
        });
      }
    });
  }

  // ==================== 更新方法 ====================

  /// 启用/禁用所有替换规则（对应原项目 enableAll）
  Future<void> enableAll(bool enable) async {
    // 对应原项目 ReplaceRuleDao.kt Line 83-84
    // UPDATE replace_rules SET isEnabled = :enable
    await (update(
      replaceRules,
    )).write(ReplaceRulesCompanion(isEnabled: Value(enable ? 1 : 0)));
  }

  /// 获取所有分组列表（对应原项目 allGroups）
  Future<List<String>> getAllGroups() async {
    // 对应原项目 ReplaceRuleDao.kt Line 107
    // fun allGroups(): List<String> = dealGroups(allGroupsUnProcessed)
    final rawGroups = await allGroupsUnProcessed;
    return _dealGroups(rawGroups);
  }

  /// 流式获取所有分组列表（对应原项目 flowGroups）
  Stream<List<String>> flowGroups() {
    // 对应原项目 ReplaceRuleDao.kt Line 109-113
    // fun flowGroups(): Flow<List<String>> {
    //     return flowGroupsUnProcessed().map { list ->
    //         dealGroups(list)
    //     }.flowOn(IO)
    // }
    return flowGroupsUnProcessed().map((list) => _dealGroups(list));
  }

  /// 处理分组列表（对应原项目 dealGroups）
  ///
  /// 功能：
  /// 1. 分割分组字符串（支持逗号、分号、中文逗号、中文分号）
  /// 2. 去重并保持插入顺序
  /// 3. 中文排序
  List<String> _dealGroups(List<String> groups) {
    // 对应原项目 ReplaceRuleDao.kt Line 95-105
    final result = <String>{};

    for (final group in groups) {
      // 使用正则 [,;，；] 分割分组字符串
      final parts = group.split(AppPattern.splitGroupRegex);
      for (final part in parts) {
        final trimmed = part.trim();
        if (trimmed.isNotEmpty) {
          result.add(trimmed);
        }
      }
    }

    // 转换为列表并中文排序
    return result.toList()..sort((a, b) => a.cnCompare(b));
  }

  // ==================== 数据映射方法 ====================

  /// 将 Drift 行数据映射到 ReplaceRule 实体
  rr.ReplaceRule _mapToReplaceRule(dynamic row) {
    return rr.ReplaceRule(
      id: row.id as int,
      name: row.name as String,
      group: row.group as String?,
      pattern: row.pattern as String,
      replacement: row.replacement as String,
      scope: row.scope as String?,
      excludeScope: row.excludeScope as String?,
      isEnabled: (row.isEnabled as int) == 1,
      isRegex: (row.isRegex as int) == 1,
      timeoutMillisecond: row.timeoutMillisecond as int? ?? 3000,
      order: row.sortOrder as int,
      scopeTitle: (row.scopeTitle as int?) == 1,
      scopeSource: (row.scopeSource as int?) == 1,
      scopeContent: (row.scopeContent as int?) == 1,
    );
  }

  /// 将 ReplaceRule 实体转换为 Drift Companion
  ReplaceRulesCompanion _replaceRuleToCompanion(rr.ReplaceRule replaceRule) {
    return ReplaceRulesCompanion(
      id: Value(replaceRule.id),
      name: Value(replaceRule.name),
      group: Value(replaceRule.group),
      pattern: Value(replaceRule.pattern),
      replacement: Value(replaceRule.replacement),
      scope: Value(replaceRule.scope),
      excludeScope: Value(replaceRule.excludeScope),
      isEnabled: Value(replaceRule.isEnabled ? 1 : 0),
      isRegex: Value(replaceRule.isRegex ? 1 : 0),
      sortOrder: Value(replaceRule.order),
      scopeTitle: Value(replaceRule.scopeTitle ? 1 : 0),
      scopeSource: Value(replaceRule.scopeSource ? 1 : 0),
      scopeContent: Value(replaceRule.scopeContent ? 1 : 0),
      timeoutMillisecond: Value(replaceRule.timeoutMillisecond),
    );
  }
}
