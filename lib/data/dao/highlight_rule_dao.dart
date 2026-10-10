/// HighlightRuleDao - 高亮规则的持久化
///
/// 对应原项目: data/dao/HighlightRuleDao.kt
library;

import 'package:drift/drift.dart';
import '../app_database_schema.dart';
import '../entities/highlight_rule.dart' as hr;
import '../../helpers/highlight/highlight_rule_merge.dart'
    show mergeImportedHighlightRules, reorderHighlightRules;

part 'highlight_rule_dao.g.dart';

/// 高亮规则 DAO
///
/// 导入 / 排序这类**纯逻辑**放在 helpers/highlight/highlight_rule_merge.dart，
/// 这里只负责读写与事务边界。
@DriftAccessor(tables: [HighlightRules])
class HighlightRuleDao extends DatabaseAccessor<AppDatabase>
    with _$HighlightRuleDaoMixin {
  HighlightRuleDao(super.db);

  /// 全部规则，按 sortOrder、id 升序（对应原项目 val all）
  Future<List<hr.HighlightRule>> get all async {
    final rows = await (select(highlightRules)..orderBy([
          (t) => OrderingTerm.asc(t.sortOrder),
          (t) => OrderingTerm.asc(t.id),
        ]))
        .get();
    return rows.map(_mapRow).toList();
  }

  /// 同上，但返回流式（对应原项目 flowAll）
  Stream<List<hr.HighlightRule>> watchAll() {
    return (select(highlightRules)..orderBy([
      (t) => OrderingTerm.asc(t.sortOrder),
      (t) => OrderingTerm.asc(t.id),
    ]))
        .watch()
        .map((rows) => rows.map(_mapRow).toList());
  }

  /// 已有分组（对应原项目 flowGroups）
  ///
  /// 上游用 SQL 的 `trim("group") <> ''` 去重并排序；这里在 Dart 侧做，
  /// 结果一致，且避免为 trim 写自定义 SQL 表达式。
  Future<List<String>> groups() async {
    final rules = await all;
    final result = <String>{};
    for (final rule in rules) {
      final g = rule.group?.trim() ?? '';
      if (g.isNotEmpty) result.add(g);
    }
    final list = result.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  /// 按 id 查（对应原项目 findById）
  Future<hr.HighlightRule?> findById(int id) async {
    final row = await (select(highlightRules)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _mapRow(row);
  }

  /// 取适用于某本书的启用规则（对应原项目 findEnabledByBook）
  ///
  /// 上游用 `instr(scope, :name) > 0` 在 SQL 里做包含判断。这里放到 Dart 侧：
  /// 规则条数是十量级，逐条判断的开销可忽略，换来的是不必为 instr 写
  /// 自定义 SQL 表达式。
  Future<List<hr.HighlightRule>> findEnabledByBook(
    String name,
    String origin,
  ) async {
    final rules = await all;
    return rules.where((rule) {
      if (!rule.isEnabled) return false;
      final scope = rule.scope;
      if (scope == null || scope.isEmpty) return true;
      if (name.isNotEmpty && scope.contains(name)) return true;
      if (origin.isNotEmpty && scope.contains(origin)) return true;
      return false;
    }).toList();
  }

  /// 插入，返回新 id（对应原项目 insert，冲突时替换）
  Future<int> insertRule(hr.HighlightRule rule) =>
      into(highlightRules).insert(_toCompanion(rule));

  /// 批量插入（恢复备份用，对应原项目 @Insert(onConflict = REPLACE)）
  ///
  /// 走事务 + `insertAllOnConflictUpdate`：uuid 有唯一索引，同一条规则重复
  /// 恢复时按 uuid 覆盖而不是报错。与 bookmarkDao 的批量插入同一套写法。
  ///
  /// 不用 `insertAllOnConflictUpdate`：drift 的 upsert 只针对**主键**，而
  /// id 是自增的（恢复进来的行 id 各不相同），不会触发冲突，反而会撞上 uuid
  /// 的唯一索引抛 UNIQUE constraint failed。因此显式「先删同 uuid、再插入」。
  Future<void> insertRules(List<hr.HighlightRule> rules) async {
    if (rules.isEmpty) return;
    await transaction(() async {
      final uuids = rules.map((r) => r.uuid).toList();
      // SQLite 的 IN 参数上限通常是 999，分块避免超限
      for (var i = 0; i < uuids.length; i += 500) {
        final chunk = uuids.sublist(
          i,
          i + 500 > uuids.length ? uuids.length : i + 500,
        );
        await (delete(highlightRules)
              ..where((t) => t.uuid.isIn(chunk)))
            .go();
      }
      await batch((b) {
        b.insertAll(highlightRules, rules.map(_toCompanion).toList());
      });
    });
  }

  /// 更新（对应原项目 update）
  Future<bool> updateRule(hr.HighlightRule rule) =>
      update(highlightRules).replace(_toCompanion(rule).copyWith(id: Value(rule.id)));

  /// 删除（对应原项目 delete）
  Future<int> deleteRule(hr.HighlightRule rule) =>
      (delete(highlightRules)..where((t) => t.id.equals(rule.id))).go();

  /// 清空（对应原项目 deleteAll）
  Future<int> deleteAll() => delete(highlightRules).go();

  /// 重命名分组（对应原项目 moveGroup）
  ///
  /// 上游用 `trim("group") = trim(:source)` 匹配；这里在 Dart 侧匹配后按 id
  /// 更新，语义等价。
  Future<void> moveGroup(String source, String? target) async {
    final rules = await all;
    for (final rule in rules) {
      if ((rule.group ?? '').trim() == source.trim()) {
        await (update(highlightRules)..where((t) => t.id.equals(rule.id)))
            .write(HighlightRulesCompanion(group: Value(target)));
      }
    }
  }

  /// 删除整个分组（对应原项目 deleteGroup）
  Future<void> deleteGroup(String group) async {
    final rules = await all;
    for (final rule in rules) {
      if ((rule.group ?? '').trim() == group.trim()) {
        await deleteRule(rule);
      }
    }
  }

  /// 导入规则（对应原项目 importRules）
  ///
  /// 合并语义由 [mergeImportedHighlightRules] 决定：uuid 相同的覆盖（保留
  /// 本地 id），新的插入。整体放在事务里，中途失败不会留下半合并的状态。
  Future<void> importRules(List<hr.HighlightRule> rules) async {
    if (rules.isEmpty) return;
    await transaction(() async {
      final current = await all;
      final merged = mergeImportedHighlightRules(current, rules);
      final currentIds = current.map((e) => e.id).toSet();
      for (final rule in merged) {
        if (currentIds.contains(rule.id)) {
          await updateRule(rule);
        } else {
          await insertRule(rule);
        }
      }
    });
  }

  /// 把选中的规则移到最前 / 最后（对应原项目 move）
  Future<void> move(Set<String> uuids, bool toTop) async {
    if (uuids.isEmpty) return;
    await transaction(() async {
      final current = await all;
      final reordered = reorderHighlightRules(current, uuids, toTop);
      for (final rule in reordered) {
        await updateRule(rule);
      }
    });
  }

  /// 全量替换（对应原项目 replaceAll，用于恢复备份）
  Future<void> replaceAll(List<hr.HighlightRule> rules) async {
    await transaction(() async {
      final restored = mergeImportedHighlightRules(const [], rules);
      await deleteAll();
      for (final rule in restored) {
        await insertRule(rule);
      }
    });
  }

  hr.HighlightRule _mapRow(HighlightRuleRow row) => hr.HighlightRule(
        id: row.id,
        uuid: row.uuid,
        name: row.name,
        pattern: row.pattern,
        isRegex: row.isRegex,
        scope: row.scope,
        isEnabled: row.isEnabled,
        style: row.style,
        order: row.sortOrder,
        timeoutMillisecond: row.timeoutMillisecond,
        group: row.group,
        applyToTitle: row.applyToTitle,
        applyToBody: row.applyToBody,
      );

  HighlightRulesCompanion _toCompanion(hr.HighlightRule rule) =>
      HighlightRulesCompanion.insert(
        id: rule.id == 0 ? const Value.absent() : Value(rule.id),
        uuid: rule.uuid,
        name: Value(rule.name),
        pattern: Value(rule.pattern),
        isRegex: Value(rule.isRegex),
        scope: Value(rule.scope),
        isEnabled: Value(rule.isEnabled),
        style: Value(rule.style),
        sortOrder: Value(rule.order),
        timeoutMillisecond: Value(rule.timeoutMillisecond),
        group: Value(rule.group),
        applyToTitle: Value(rule.applyToTitle),
        applyToBody: Value(rule.applyToBody),
      );
}
