/// RuleSubDao - 使用 Drift ORM 实现
///
/// 对应原项目的 RuleSubDao.kt
library;

import 'dart:async';
import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/rule_sub.dart' as rs;

part 'rule_sub_dao.g.dart';

/// RuleSubDao 使用 Drift 实现
@DriftAccessor(tables: [RuleSubs])
class RuleSubDao extends DatabaseAccessor<AppDatabase> with _$RuleSubDaoMixin {
  RuleSubDao(super.db);

  // ==================== 查询方法 ====================

  /// 获取所有规则订阅（按 customOrder 排序）（对应原项目 val all）
  ///
  /// 对应原项目 RuleSubDao.kt Line 11:
  /// val all: List< RuleSub >
  Future<List<rs.RuleSub>> get all async {
    // 对应原项目 RuleSubDao.kt Line 10-11
    // select * from ruleSubs order by customOrder
    final rows = await (select(
      ruleSubs,
    )..orderBy([(t) => OrderingTerm.asc(t.customOrder)])).get();
    return rows.map((row) => _mapToRuleSub(row)).toList();
  }

  /// 流式获取所有规则订阅（按 customOrder 排序）（对应原项目 flowAll）
  Stream<List<rs.RuleSub>> flowAll() {
    // 对应原项目 RuleSubDao.kt Line 13-14
    // select * from ruleSubs order by customOrder
    return (select(ruleSubs)..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map((row) => _mapToRuleSub(row)).toList());
  }

  /// 获取最大排序号
  ///对应原项目 RuleSubDao.kt - val maxOrder:Int
  Future<int> get maxOrder async {
    final result = await customSelect(
      'SELECT custom_order FROM rule_subs ORDER BY custom_order LIMIT 1',
      readsFrom: {ruleSubs},
    ).getSingleOrNull();

    if (result == null) {
      return 0;
    }

    final customOrder = result.data['custom_order'];
    if (customOrder is int) {
      return customOrder;
    }
    return 0;
  }

  /// 根据 URL 查找规则订阅（对应原项目 findByUrl）
  Future<rs.RuleSub?> findByUrl(String url) async {
    // 对应原项目 RuleSubDao.kt Line 19-20
    // select * from ruleSubs where url = :url
    final row = await (select(
      ruleSubs,
    )..where((t) => t.url.equals(url))).getSingleOrNull();

    if (row == null) {
      return null;
    }

    return _mapToRuleSub(row);
  }

  // ==================== 插入/更新/删除方法 ====================

  /// 插入规则订阅（对应原项目 insert）
  ///
  /// 支持单个插入和批量插入，冲突时替换：
  /// - 单个插入：insertRuleSub(ruleSub: ruleSub1)
  /// - 批量插入：insertRuleSub(ruleSubList: [ruleSub1, ruleSub2])
  /// - 同时传入：insertRuleSub(ruleSub: r1, ruleSubList: [r2, r3]) - 都执行
  Future<void> insertRuleSub({
    rs.RuleSub? ruleSub,
    List<rs.RuleSub>? ruleSubList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Insert + vararg + REPLACE）
    await transaction(() async {
      if (ruleSub != null) {
        await into(
          ruleSubs,
        ).insert(_ruleSubToCompanion(ruleSub), mode: InsertMode.replace);
      }

      if (ruleSubList != null && ruleSubList.isNotEmpty) {
        await batch((b) {
          b.insertAll(
            ruleSubs,
            ruleSubList.map((item) => _ruleSubToCompanion(item)).toList(),
            mode: InsertMode.replace,
          );
        });
      }
    });
  }

  /// 删除规则订阅（对应原项目 delete）
  ///
  /// 支持单个删除和批量删除：
  /// - 单个删除：deleteRuleSub(ruleSub: ruleSub1)
  /// - 批量删除：deleteRuleSub(ruleSubList: [ruleSub1, ruleSub2])
  /// - 同时传入：deleteRuleSub(ruleSub: r1, ruleSubList: [r2, r3]) - 都执行
  Future<void> deleteRuleSub({
    rs.RuleSub? ruleSub,
    List<rs.RuleSub>? ruleSubList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Delete + vararg）
    await transaction(() async {
      if (ruleSub != null) {
        await (delete(ruleSubs)..where((t) => t.id.equals(ruleSub.id))).go();
      }

      if (ruleSubList != null && ruleSubList.isNotEmpty) {
        await batch((b) {
          for (final item in ruleSubList) {
            b.delete(ruleSubs, _ruleSubToCompanion(item));
          }
        });
      }
    });
  }

  /// 更新规则订阅（对应原项目 update）
  ///
  /// 支持单个更新和批量更新：
  /// - 单个更新：updateRuleSub(ruleSub: ruleSub1)
  /// - 批量更新：updateRuleSub(ruleSubList: [ruleSub1, ruleSub2])
  /// - 同时传入：updateRuleSub(ruleSub: r1, ruleSubList: [r2, r3]) - 都执行
  Future<void> updateRuleSub({
    rs.RuleSub? ruleSub,
    List<rs.RuleSub>? ruleSubList,
  }) async {
    // 使用 transaction 确保原子性（对应原项目 @Update + vararg）
    await transaction(() async {
      if (ruleSub != null) {
        await update(ruleSubs).replace(_ruleSubToCompanion(ruleSub));
      }

      if (ruleSubList != null && ruleSubList.isNotEmpty) {
        await batch((b) {
          for (final item in ruleSubList) {
            b.replace(ruleSubs, _ruleSubToCompanion(item));
          }
        });
      }
    });
  }

  // ==================== 辅助方法 ====================

  /// 将 Drift 行数据映射到 RuleSub 实体
  rs.RuleSub _mapToRuleSub(dynamic row) {
    // 安全提取字段值，避免使用 as 强制转换
    final id = row.id;
    final name = row.name;
    final url = row.url;
    final type = row.type;
    final customOrder = row.customOrder;
    final autoUpdate = row.autoUpdate;
    final update = row.update;
    final updateInterval = row.updateInterval;
    final silentUpdate = row.silentUpdate;
    final js = row.js;
    final showRule = row.showRule;
    final sourceUrl = row.sourceUrl;

    return rs.RuleSub(
      id: id is int ? id : 0,
      name: name is String ? name : '',
      url: url is String ? url : '',
      type: type is int ? type : 0,
      customOrder: customOrder is int ? customOrder : 0,
      autoUpdate: autoUpdate is int && autoUpdate == 1,
      update: update is int ? update : DateTime.now().millisecondsSinceEpoch,
      updateInterval: updateInterval is int ? updateInterval : 0,
      silentUpdate: silentUpdate is int && silentUpdate == 1,
      js: js is String ? js : '',
      showRule: showRule is String ? showRule : null,
      sourceUrl: sourceUrl is String ? sourceUrl : '',
    );
  }

  /// 将 RuleSub 实体转换为 Drift Companion
  RuleSubsCompanion _ruleSubToCompanion(rs.RuleSub ruleSub) {
    return RuleSubsCompanion(
      id: Value(ruleSub.id),
      name: Value(ruleSub.name),
      url: Value(ruleSub.url),
      type: Value(ruleSub.type),
      customOrder: Value(ruleSub.customOrder),
      autoUpdate: Value(ruleSub.autoUpdate ? 1 : 0),
      update: Value(ruleSub.update),
      updateInterval: Value(ruleSub.updateInterval),
      silentUpdate: Value(ruleSub.silentUpdate ? 1 : 0),
      js: Value(ruleSub.js),
      showRule: Value(ruleSub.showRule),
      sourceUrl: Value(ruleSub.sourceUrl),
    );
  }
}
