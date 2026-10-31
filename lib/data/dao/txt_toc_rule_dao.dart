/// TxtTocRuleDao - 使用 Drift ORM 实现
///
/// 对应原项目的 TxtTocRuleDao.kt
library;

import 'dart:async';
import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/txt_toc_rule.dart' as ttr;

part 'txt_toc_rule_dao.g.dart';

/// TxtTocRuleDao 使用 Drift 实现
@DriftAccessor(tables: [TxtTocRules])
class TxtTocRuleDao extends DatabaseAccessor<AppDatabase>
    with _$TxtTocRuleDaoMixin {
  TxtTocRuleDao(super.db);

  // ==================== 查询方法 ====================

  /// 流式获取所有 TXT 目录规则（按 serialNumber 排序）（对应原项目 observeAll）
  Stream<List<ttr.TxtTocRule>> observeAll() {
    // 对应原项目 TxtTocRuleDao.kt Line 10-11
    // select * from txtTocRules order by serialNumber
    return (select(txtTocRules)
          ..orderBy([(t) => OrderingTerm.asc(t.serialNumber)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToTxtTocRule(row)).toList());
  }

  /// 获取所有 TXT 目录规则（按 serialNumber 排序）（对应原项目 val all）
  ///
  /// 对应原项目 TxtTocRuleDao.kt Line 14:
  /// @get:Query("select * from txtTocRules order by serialNumber")
  /// val all: List< TxtTocRule >
  Future<List<ttr.TxtTocRule>> get all async {
    // 对应原项目 TxtTocRuleDao.kt Line 13-14
    // select * from txtTocRules order by serialNumber
    final rows = await (select(
      txtTocRules,
    )..orderBy([(t) => OrderingTerm.asc(t.serialNumber)])).get();
    return rows.map((row) => _mapToTxtTocRule(row)).toList();
  }

  /// 获取启用的 TXT 目录规则
  ///对应原项目 TxtTocRuleDao.kt - val enabled:List< TxtTocRule >
  Future<List<ttr.TxtTocRule>> get enabled async {
    final rows =
        await (select(txtTocRules)
              ..where((t) => t.enable.equals(1))
              ..orderBy([(t) => OrderingTerm.asc(t.serialNumber)]))
            .get();
    return rows.map((row) => _mapToTxtTocRule(row)).toList();
  }

  /// 获取禁用的 TXT 目录规则
  ///对应原项目 TxtTocRuleDao.kt - val disabled:List< TxtTocRule >
  Future<List<ttr.TxtTocRule>> get disabled async {
    final rows =
        await (select(txtTocRules)
              ..where((t) => t.enable.isNotValue(1))
              ..orderBy([(t) => OrderingTerm.asc(t.serialNumber)]))
            .get();
    return rows.map((row) => _mapToTxtTocRule(row)).toList();
  }

  /// 获取 TXT 目录规则数量
  ///对应原项目 TxtTocRuleDao.kt - val count:Int
  Future<int> get count async {
    final result = await customSelect(
      'SELECT COUNT(*) as count FROM txt_toc_rules',
      readsFrom: {txtTocRules},
    ).getSingle();

    return result.data['count'] as int? ?? 0;
  }

  /// 根据 ID 获取 TXT 目录规则（对应原项目 get）
  Future<ttr.TxtTocRule?> get(int id) async {
    // 对应原项目 TxtTocRuleDao.kt Line 25-26
    // select * from txtTocRules where id = :id
    final row = await (select(
      txtTocRules,
    )..where((t) => t.id.equals(id))).getSingleOrNull();

    if (row == null) {
      return null;
    }

    return _mapToTxtTocRule(row);
  }

  /// 获取最小序号
  ///对应原项目 TxtTocRuleDao.kt - val minOrder:Int
  Future<int> get minOrder async {
    final result = await customSelect(
      'SELECT IFNULL(MIN(serial_number), 0) as minOrder FROM txt_toc_rules',
      readsFrom: {txtTocRules},
    ).getSingle();

    final minOrder = result.data['minOrder'];
    if (minOrder is int) {
      return minOrder;
    }
    return 0;
  }

  /// 获取最大序号
  ///对应原项目 TxtTocRuleDao.kt - val maxOrder:Int
  Future<int> get maxOrder async {
    final result = await customSelect(
      'SELECT IFNULL(MAX(serial_number), 0) as maxOrder FROM txt_toc_rules',
      readsFrom: {txtTocRules},
    ).getSingle();

    final maxOrder = result.data['maxOrder'];
    if (maxOrder is int) {
      return maxOrder;
    }
    return 0;
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入 TXT 目录规则（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入，冲突时替换：
  /// - 单个插入：insertTxtTocRule(rule: rule1)
  /// - 批量插入：insertTxtTocRule(ruleList: [rule1, rule2])
  /// - 同时传入：insertTxtTocRule(rule: r1, ruleList: [r2, r3]) - 都执行
  ///
  /// 冲突策略对齐原项目 @Insert(onConflict = OnConflictStrategy.REPLACE)（L34-35）:
  /// 单条和批量均使用 insertOrReplace，确保行为一致。
  Future<void> insertTxtTocRule({
    ttr.TxtTocRule? rule,
    List<ttr.TxtTocRule>? ruleList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg + REPLACE）
    await transaction(() async {
      if (rule != null) {
        await into(txtTocRules).insert(
          _txtTocRuleToCompanion(rule),
          mode: InsertMode.insertOrReplace,
        );
      }

      if (ruleList != null && ruleList.isNotEmpty) {
        await batch((b) {
          b.insertAll(
            txtTocRules,
            ruleList.map((item) => _txtTocRuleToCompanion(item)).toList(),
            mode: InsertMode.insertOrReplace,
          );
        });
      }
    });
  }

  /// 更新 TXT 目录规则（对应原项目 update）
  ///
  /// 支持单个更新和批量更新，冲突时替换：
  /// - 单个更新：updateTxtTocRule(rule: rule1)
  /// - 批量更新：updateTxtTocRule(ruleList: [rule1, rule2])
  /// - 同时传入：updateTxtTocRule(rule: r1, ruleList: [r2, r3]) - 都执行
  Future<void> updateTxtTocRule({
    ttr.TxtTocRule? rule,
    List<ttr.TxtTocRule>? ruleList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg + REPLACE）
    await transaction(() async {
      if (rule != null) {
        await update(txtTocRules).replace(_txtTocRuleToCompanion(rule));
      }

      if (ruleList != null && ruleList.isNotEmpty) {
        // 批量提交，避免每条规则一次独立的 UPDATE 往返
        await batch((b) {
          for (final item in ruleList) {
            b.replace(txtTocRules, _txtTocRuleToCompanion(item));
          }
        });
      }
    });
  }

  /// 删除 TXT 目录规则（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteTxtTocRule(rule: rule1)
  /// - 批量删除：deleteTxtTocRule(ruleList: [rule1, rule2])
  /// - 同时传入：deleteTxtTocRule(rule: r1, ruleList: [r2, r3]) - 都执行
  Future<void> deleteTxtTocRule({
    ttr.TxtTocRule? rule,
    List<ttr.TxtTocRule>? ruleList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (rule != null) {
        await (delete(txtTocRules)..where((t) => t.id.equals(rule.id))).go();
      }

      if (ruleList != null && ruleList.isNotEmpty) {
        // 单条 id IN (...) 删除，替代循环里逐条 delete
        final ids = ruleList.map((item) => item.id).toList(growable: false);
        await (delete(txtTocRules)..where((t) => t.id.isIn(ids))).go();
      }
    });
  }

  /// 删除默认 TXT 目录规则（id < 0）（对应原项目 deleteDefault）
  Future<void> deleteDefault() async {
    // 对应原项目 TxtTocRuleDao.kt Line 43-44
    // delete from txtTocRules where id < 0
    await (delete(txtTocRules)..where((t) => t.id.isSmallerThanValue(0))).go();
  }

  // ==================== 辅助方法 ====================

  /// 将 Drift 行数据映射到 TxtTocRule 实体
  ttr.TxtTocRule _mapToTxtTocRule(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final id = row.id;
    final name = row.name;
    final rule = row.rule;
    final replacement = row.replacement;
    final example = row.example;
    final serialNumber = row.serialNumber;
    final enable = row.enable;

    return ttr.TxtTocRule(
      id: id is int ? id : DateTime.now().millisecondsSinceEpoch,
      name: name is String ? name : '',
      rule: rule is String ? rule : '',
      replacement: replacement is String ? replacement : '',
      example: example is String ? example : null,
      serialNumber: serialNumber is int ? serialNumber : -1,
      enable: enable is! int || enable == 1,
    );
  }

  /// 将 TxtTocRule 实体转换为 Drift Companion
  TxtTocRulesCompanion _txtTocRuleToCompanion(ttr.TxtTocRule rule) {
    return TxtTocRulesCompanion(
      id: Value(rule.id),
      name: Value(rule.name),
      rule: Value(rule.rule),
      replacement: Value(rule.replacement),
      example: Value(rule.example),
      serialNumber: Value(rule.serialNumber),
      enable: Value(rule.enable ? 1 : 0),
    );
  }
}
