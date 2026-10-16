/// AutoTaskDao - 使用 Drift ORM 实现
///
/// 对应原项目的 AutoTaskDao.kt（2026/09 持久化定时任务）
library;

import 'package:drift/drift.dart';

import '../app_database_schema.dart';
import '../entities/auto_task_rule.dart' as at;

part 'auto_task_dao.g.dart';

/// AutoTaskDao 使用 Drift 实现
@DriftAccessor(tables: [AutoTaskRules])
class AutoTaskDao extends DatabaseAccessor<AppDatabase>
    with _$AutoTaskDaoMixin {
  AutoTaskDao(super.db);

  // ==================== 查询方法 ====================

  /// 获取全部任务（按 customOrder 升序，对应原项目 val all）
  Future<List<at.AutoTaskRule>> get all async {
    final rows = await (select(
      autoTaskRules,
    )..orderBy([(t) => OrderingTerm.asc(t.customOrder)])).get();
    return rows.map(_mapToRule).toList();
  }

  /// 流式获取全部任务（对应原项目 flowAll）
  Stream<List<at.AutoTaskRule>> flowAll() {
    return (select(autoTaskRules)
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .watch()
        .map((rows) => rows.map(_mapToRule).toList());
  }

  /// 获取已启用任务（对应原项目 enabled）
  Future<List<at.AutoTaskRule>> getEnabled() async {
    final rows = await (select(autoTaskRules)
          ..where((t) => t.enable.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
        .get();
    return rows.map(_mapToRule).toList();
  }

  /// 按关键字搜索（名称/注释/脚本，对应原项目 search）
  Future<List<at.AutoTaskRule>> search(String key) async {
    if (key.isEmpty) return all;
    final rows =
        await (select(autoTaskRules)
              ..where((t) =>
                  t.name.like('%$key%') |
                  t.comment.like('%$key%') |
                  t.script.like('%$key%'))
              ..orderBy([(t) => OrderingTerm.asc(t.customOrder)]))
            .get();
    return rows.map(_mapToRule).toList();
  }

  /// 根据 ID 获取任务（对应原项目 get）
  Future<at.AutoTaskRule?> getById(String id) async {
    final row = await (select(
      autoTaskRules,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _mapToRule(row);
  }

  /// 任务数量（对应原项目 count）
  Future<int> count() async {
    final result = await customSelect(
      'SELECT COUNT(*) as count FROM auto_task_rules',
      readsFrom: {autoTaskRules},
    ).getSingleOrNull();
    return result?.data['count'] as int? ?? 0;
  }

  /// 最小 customOrder（用于新任务置顶，对应原项目 minOrder）
  Future<int> minOrder() async {
    final result = await customSelect(
      'SELECT MIN(custom_order) as min_order FROM auto_task_rules',
      readsFrom: {autoTaskRules},
    ).getSingleOrNull();
    return result?.data['min_order'] as int? ?? 0;
  }

  /// 最大 customOrder（新任务追加到末尾，对应原项目 maxOrder）
  Future<int> maxOrder() async {
    final result = await customSelect(
      'SELECT MAX(custom_order) as max_order FROM auto_task_rules',
      readsFrom: {autoTaskRules},
    ).getSingleOrNull();
    return result?.data['max_order'] as int? ?? 0;
  }

  // ==================== 写入方法 ====================

  /// 插入或更新任务（对应原项目 insert/update 合并语义）
  Future<void> save(at.AutoTaskRule rule) async {
    await into(autoTaskRules).insertOnConflictUpdate(_toCompanion(rule));
  }

  /// 批量插入（导入场景，对应原项目 insert(vararg)）
  Future<void> insertAll(List<at.AutoTaskRule> rules) async {
    await batch((b) {
      b.insertAllOnConflictUpdate(
        autoTaskRules,
        rules.map(_toCompanion).toList(),
      );
    });
  }

  /// 删除任务（对应原项目 delete）
  Future<void> deleteRule(at.AutoTaskRule rule) => deleteById(rule.id);

  /// 按 ID 删除（对应原项目 delete(id)）
  Future<void> deleteById(String id) async {
    await (delete(autoTaskRules)..where((t) => t.id.equals(id))).go();
  }

  /// 批量删除（对应原项目 delete(vararg)）
  Future<void> deleteAll(List<at.AutoTaskRule> rules) async {
    await batch((b) {
      for (final rule in rules) {
        b.deleteWhere(autoTaskRules, (t) => t.id.equals(rule.id));
      }
    });
  }

  /// 按 ID 批量删除（对应原项目 deleteByIds）
  Future<void> deleteByIds(List<String> ids) async {
    if (ids.isEmpty) return;
    await (delete(autoTaskRules)..where((t) => t.id.isIn(ids))).go();
  }

  /// 批量更新启用状态（对应原项目 updateEnabled）
  Future<int> updateEnabled(List<String> ids, bool enabled) async {
    if (ids.isEmpty) return 0;
    return await (update(autoTaskRules)..where((t) => t.id.isIn(ids)))
        .write(AutoTaskRulesCompanion(enable: Value(enabled)));
  }

  /// 批量更新 Cron（对应原项目 updateCron）
  Future<int> updateCron(List<String> ids, String cron) async {
    if (ids.isEmpty) return 0;
    return await (update(autoTaskRules)..where((t) => t.id.isIn(ids)))
        .write(AutoTaskRulesCompanion(cron: Value(cron)));
  }

  /// 清除运行日志（对应原项目 clearRunLog）
  Future<void> clearRunLog(String id) async {
    await (update(autoTaskRules)..where((t) => t.id.equals(id))).write(
      const AutoTaskRulesCompanion(
        lastResult: Value(null),
        lastError: Value(null),
        lastLog: Value(null),
      ),
    );
  }

  /// 更新排序（拖拽排序，对应原项目 upOrder）
  Future<void> updateOrders(List<at.AutoTaskRule> orderedRules) async {
    await batch((b) {
      for (var i = 0; i < orderedRules.length; i++) {
        final rule = orderedRules[i];
        b.update(
          autoTaskRules,
          AutoTaskRulesCompanion(
            customOrder: Value(rule.customOrder),
          ),
          where: (t) => t.id.equals(rule.id),
        );
      }
    });
  }

  // ==================== 映射 ====================

  at.AutoTaskRule _mapToRule(AutoTaskRuleRow row) {
    return at.AutoTaskRule(
      id: row.id,
      name: row.name,
      enable: row.enable,
      cron: row.cron,
      loginUrl: row.loginUrl,
      loginUi: row.loginUi,
      loginCheckJs: row.loginCheckJs,
      comment: row.comment,
      script: row.script,
      header: row.header,
      jsLib: row.jsLib,
      concurrentRate: row.concurrentRate,
      enabledCookieJar: row.enabledCookieJar,
      customOrder: row.customOrder,
      lastRunAt: row.lastRunAt,
      lastResult: row.lastResult,
      lastError: row.lastError,
      lastLog: row.lastLog,
    );
  }

  AutoTaskRulesCompanion _toCompanion(at.AutoTaskRule rule) {
    return AutoTaskRulesCompanion(
      id: Value(rule.id),
      name: Value(rule.name),
      enable: Value(rule.enable),
      cron: Value(rule.cron),
      loginUrl: Value(rule.loginUrl),
      loginUi: Value(rule.loginUi),
      loginCheckJs: Value(rule.loginCheckJs),
      comment: Value(rule.comment),
      script: Value(rule.script),
      header: Value(rule.header),
      jsLib: Value(rule.jsLib),
      concurrentRate: Value(rule.concurrentRate),
      enabledCookieJar: Value(rule.enabledCookieJar),
      customOrder: Value(rule.customOrder),
      lastRunAt: Value(rule.lastRunAt),
      lastResult: Value(rule.lastResult),
      lastError: Value(rule.lastError),
      lastLog: Value(rule.lastLog),
    );
  }
}
