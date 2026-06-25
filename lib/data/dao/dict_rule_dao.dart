/// DictRuleDao - 使用 Drift ORM 实现
///
/// 对应原项目的 DictRuleDao.kt
library;

import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/dict_rule.dart' as dr;

part 'dict_rule_dao.g.dart';

/// DictRuleDao 使用 Drift 实现
@DriftAccessor(tables: [DictRules])
class DictRuleDao extends DatabaseAccessor<AppDatabase>
    with _$DictRuleDaoMixin {
  DictRuleDao(super.db);

  // ==================== 查询方法 ====================

  /// 获取所有字典规则（对应原项目 val all）
  ///
  /// 对应原项目 DictRuleDao.kt Line 12:
  /// @get:Query("select * from dictRules order by sortNumber")
  /// val all: List< DictRule >
  Future<List<dr.DictRule>> get all async {
    // 对应原项目 DictRuleDao.kt Line 11-12
    // select * from dictRules order by sortNumber
    final rows = await (select(
      dictRules,
    )..orderBy([(t) => OrderingTerm.asc(t.sortNumber)])).get();
    return rows.map((row) => _mapToDictRule(row)).toList();
  }

  /// 获取启用的字典规则
  ///对应原项目 DictRuleDao.kt - val enabled:List< DictRule >
  Future<List<dr.DictRule>> get enabled async {
    final rows =
        await (select(dictRules)
              ..where((t) => t.enabled.equals(1))
              ..orderBy([(t) => OrderingTerm.asc(t.sortNumber)]))
            .get();
    return rows.map((row) => _mapToDictRule(row)).toList();
  }

  /// 流式获取所有字典规则（对应原项目 flowAll）
  Stream<List<dr.DictRule>> flowAll() {
    // 对应原项目 DictRuleDao.kt Line 17-18
    // select * from dictRules order by sortNumber
    return (select(dictRules)..orderBy([(t) => OrderingTerm.asc(t.sortNumber)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToDictRule(row)).toList());
  }

  /// 根据名称获取字典规则（对应原项目 getByName）
  Future<dr.DictRule?> getByName(String name) async {
    // 对应原项目 DictRuleDao.kt Line 20-21
    // select * from dictRules where name = :name
    final row = await (select(
      dictRules,
    )..where((t) => t.name.equals(name))).getSingleOrNull();
    return row != null ? _mapToDictRule(row) : null;
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入字典规则（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入：
  /// - 单个插入：insertDictRule(dictRule: rule1)
  /// - 批量插入：insertDictRule(dictRuleList: [rule1, rule2])
  /// - 同时传入：insertDictRule(dictRule: r1, dictRuleList: [r2, r3]) - 都执行
  Future<void> insertDictRule({
    dr.DictRule? dictRule,
    List<dr.DictRule>? dictRuleList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg）
    // 冲突策略对齐原项目 @Insert(onConflict = OnConflictStrategy.REPLACE)（L23-24）:
    // 单条和批量均使用 insertOrReplace，确保行为一致。
    await transaction(() async {
      if (dictRule != null) {
        await into(dictRules).insert(
          _dictRuleToCompanion(dictRule),
          mode: InsertMode.insertOrReplace,
        );
      }

      if (dictRuleList != null && dictRuleList.isNotEmpty) {
        await batch((b) {
          b.insertAll(
            dictRules,
            dictRuleList.map((rule) => _dictRuleToCompanion(rule)).toList(),
            mode: InsertMode.insertOrReplace,
          );
        });
      }
    });
  }

  /// 更新字典规则（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateDictRule(dictRule: rule1)
  /// - 批量更新：updateDictRule(dictRuleList: [rule1, rule2])
  /// - 同时传入：updateDictRule(dictRule: r1, dictRuleList: [r2, r3]) - 都执行
  Future<void> updateDictRule({
    dr.DictRule? dictRule,
    List<dr.DictRule>? dictRuleList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (dictRule != null) {
        await (update(dictRules)
              ..where((tbl) => tbl.name.equals(dictRule.name)))
            .write(_dictRuleToCompanion(dictRule));
      }

      if (dictRuleList != null && dictRuleList.isNotEmpty) {
        await batch((b) {
          for (final rule in dictRuleList) {
            b.update(
              dictRules,
              _dictRuleToCompanion(rule),
              where: (tbl) => tbl.name.equals(rule.name),
            );
          }
        });
      }
    });
  }

  /// 删除字典规则（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteDictRule(dictRule: rule1)
  /// - 批量删除：deleteDictRule(dictRuleList: [rule1, rule2])
  /// - 同时传入：deleteDictRule(dictRule: r1, dictRuleList: [r2, r3]) - 都执行
  Future<void> deleteDictRule({
    dr.DictRule? dictRule,
    List<dr.DictRule>? dictRuleList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (dictRule != null) {
        await (delete(
          dictRules,
        )..where((tbl) => tbl.name.equals(dictRule.name))).go();
      }

      if (dictRuleList != null && dictRuleList.isNotEmpty) {
        await batch((b) {
          for (final rule in dictRuleList) {
            b.delete(dictRules, _dictRuleToCompanion(rule));
          }
        });
      }
    });
  }

  // ==================== 数据映射方法 ====================

  /// 将 Drift 行数据映射到 DictRule 实体
  dr.DictRule _mapToDictRule(dynamic row) {
    return dr.DictRule(
      name: row.name as String,
      urlRule: row.urlRule as String,
      showRule: row.showRule as String,
      enabled: (row.enabled as int) == 1,
      sortNumber: row.sortNumber as int,
    );
  }

  /// 将 DictRule 实体转换为 Drift Companion
  DictRulesCompanion _dictRuleToCompanion(dr.DictRule dictRule) {
    return DictRulesCompanion(
      name: Value(dictRule.name),
      urlRule: Value(dictRule.urlRule),
      showRule: Value(dictRule.showRule),
      enabled: Value(dictRule.enabled ? 1 : 0),
      sortNumber: Value(dictRule.sortNumber),
    );
  }
}
