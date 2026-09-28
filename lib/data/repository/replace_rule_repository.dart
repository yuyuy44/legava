/// 替换规则仓储 - 封装 ReplaceRule 聚合的数据访问与领域行为
///
/// 分层职责：
/// - [ReplaceRuleDao]：单表 SQL 操作（drift 生成 + 手写查询）
/// - 本 Repository：**领域行为**，如置顶/置底/重排/分组维护。这些原先写在
///   `ReplaceRuleViewModel` 里，导致 ViewModel 既管 UI 状态又算排序；下沉后
///   ViewModel 只保留状态管理与错误提示。
///
/// 异常约定：本层**不吞异常**，由调用方（ViewModel）决定如何提示用户，
/// 以便保留原有的 i18n 错误信息文案。
library;

import 'package:legava/data/app_database.dart';
import 'package:legava/data/dao/replace_rule_dao.dart';
import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/utils/java_hash_set.dart'; // javaHashSetOrder（对齐 toHashSet 顺序）
import 'package:legava/utils/string_extensions.dart'; // splitNotBlank

/// 替换规则仓储
class ReplaceRuleRepository {
  ReplaceRuleRepository({ReplaceRuleDao? dao})
    : _dao = dao ?? appDb.replaceRuleDao;

  final ReplaceRuleDao _dao;

  // ==================== 查询 ====================

  /// 监听全部规则
  Stream<List<ReplaceRule>> watchAll() => _dao.flowAll();

  /// 监听关键字搜索结果（匹配 group 或 name）
  Stream<List<ReplaceRule>> watchSearch(String key) => _dao.flowSearch(key);

  /// 监听分组搜索结果
  Stream<List<ReplaceRule>> watchGroupSearch(String key) =>
      _dao.flowGroupSearch(key);

  /// 监听未分组规则
  Stream<List<ReplaceRule>> watchNoGroup() => _dao.flowNoGroup();

  /// 监听已启用规则
  Stream<List<ReplaceRule>> watchEnabled() => _dao.flowEnabled();

  /// 监听已禁用规则
  Stream<List<ReplaceRule>> watchDisabled() => _dao.flowDisabled();

  /// 全量规则（一次性）
  Future<List<ReplaceRule>> all() => _dao.all;

  /// 已启用规则（一次性，供正文/标题替换时使用）
  Future<List<ReplaceRule>> allEnabled() => _dao.allEnabled;

  /// 按 id 查找
  Future<ReplaceRule?> findById(int id) => _dao.findById(id);

  /// 批量按 id 查找
  Future<List<ReplaceRule>> findByIds(List<int> ids) => _dao.findByIds(ids);

  /// 按内容作用域查找已启用规则（[name] 书名、[origin] 书源）
  Future<List<ReplaceRule>> findEnabledByContentScope(
    String name,
    String origin,
  ) => _dao.findEnabledByContentScope(name, origin);

  /// 按标题作用域查找已启用规则（[name] 书名、[origin] 书源）
  Future<List<ReplaceRule>> findEnabledByTitleScope(
    String name,
    String origin,
  ) => _dao.findEnabledByTitleScope(name, origin);

  /// 按分组查找（一次性）
  Future<List<ReplaceRule>> getByGroup(String group) => _dao.getByGroup(group);

  /// 未分组规则（一次性）
  Future<List<ReplaceRule>> noGroup() => _dao.noGroup;

  /// 所有分组（一次性）
  Future<List<String>> allGroups() => _dao.getAllGroups();

  /// 监听所有分组
  Stream<List<String>> watchGroups() => _dao.flowGroups();

  /// 规则总数
  Future<int> count() => _dao.summary;

  // ==================== 写入 ====================

  /// 新增单条规则
  Future<void> insert(ReplaceRule rule) =>
      _dao.insertReplaceRule(replaceRule: rule);

  /// 批量新增规则（单事务）
  Future<void> insertAll(List<ReplaceRule> rules) =>
      _dao.insertReplaceRule(replaceRulesList: rules);

  /// 保存单条规则
  Future<void> save(ReplaceRule rule) =>
      _dao.updateReplaceRule(replaceRule: rule);

  /// 批量保存规则（单事务）
  Future<void> saveAll(List<ReplaceRule> rules) =>
      _dao.updateReplaceRule(replaceRulesList: rules);

  /// 删除单条规则
  Future<void> remove(ReplaceRule rule) =>
      _dao.deleteReplaceRule(replaceRule: rule);

  /// 批量删除规则（单事务）
  Future<void> removeAll(List<ReplaceRule> rules) =>
      _dao.deleteReplaceRule(replaceRulesList: rules);

  /// 启用/禁用全部规则
  Future<void> setAllEnabled(bool enabled) => _dao.enableAll(enabled);

  // ==================== 领域行为 ====================
  // 以下方法原散布在 ReplaceRuleViewModel 中，均涉及 order 计算或多步读写，
  // 属于领域逻辑而非视图状态管理，故下沉至此。

  /// 当前最小排序值
  Future<int> get minOrder async => await _dao.minOrder ?? 0;

  /// 当前最大排序值
  Future<int> get maxOrder async => await _dao.maxOrder ?? 0;

  /// 单个规则置顶
  Future<void> moveToTop(ReplaceRule rule) async {
    final next = await minOrder;
    await save(rule.copyWith(order: next - 1));
  }

  /// 多个规则批量置顶（保持传入顺序）
  Future<void> moveSelectionToTop(List<ReplaceRule> rules) async {
    if (rules.isEmpty) return;
    var cursor = await minOrder - rules.length;
    // 先在内存中算好 order，再一次批量写回：避免 N 次独立事务
    //
    // 用后置自增：起始值 minOrder-len，依次得到
    // (minOrder-len) … (minOrder-1)，全部严格小于当前最小值，不会与既有
    // order 撞号。原实现用前置自增，会得到 (minOrder-len+1) … (minOrder)，
    // 末位恰好等于原最小 order，造成两条规则排序值相同。
    final updated = rules
        .map((rule) => rule.copyWith(order: cursor++))
        .toList(growable: false);
    await saveAll(updated);
  }

  /// 单个规则置底
  Future<void> moveToBottom(ReplaceRule rule) async {
    final next = await maxOrder;
    await save(rule.copyWith(order: next + 1));
  }

  /// 多个规则批量置底（保持传入顺序）
  Future<void> moveSelectionToBottom(List<ReplaceRule> rules) async {
    if (rules.isEmpty) return;
    // 起始值取 maxOrder + 1：确保新 order 严格大于当前最大值，
    // 否则首条会与原最大 order 撞号（原实现即如此）。
    var cursor = await maxOrder + 1;
    final updated = rules
        .map((rule) => rule.copyWith(order: cursor++))
        .toList(growable: false);
    await saveAll(updated);
  }

  /// 重排：按当前顺序重新分配 1..N 的连续 order
  Future<void> normalizeOrder() async {
    final rules = await all();
    await _reindexAndSave(rules);
  }

  /// 拖拽排序：把 oldIndex 处的规则移到 newIndex，并重排全部 order
  Future<void> reorder(int oldIndex, int newIndex) async {
    final rules = await all();
    if (oldIndex < 0 ||
        oldIndex >= rules.length ||
        newIndex < 0 ||
        newIndex >= rules.length) {
      return;
    }
    final item = rules.removeAt(oldIndex);
    rules.insert(newIndex, item);
    await _reindexAndSave(rules);
  }

  /// 批量启用/禁用
  Future<void> setEnabled(List<ReplaceRule> rules, {required bool enabled}) {
    if (rules.isEmpty) return Future.value();
    final updated = rules
        .map((rule) => rule.copyWith(isEnabled: enabled))
        .toList(growable: false);
    return saveAll(updated);
  }

  /// 把全部未分组规则归入 [group]
  Future<void> assignGroupToNoGroup(String group) async {
    final rules = await noGroup();
    if (rules.isEmpty) return;
    final updated = rules
        .map((rule) => rule.copyWith(group: group))
        .toList(growable: false);
    await saveAll(updated);
  }

  /// 重命名分组：把 [oldGroup] 改名为 [newGroup]（newGroup 为空表示移除该分组标签）
  Future<void> renameGroup(String oldGroup, String? newGroup) async {
    final rules = await getByGroup(oldGroup);
    if (rules.isEmpty) return;
    final updated = rules
        .map(
          (rule) => rule.copyWith(
            group: _regroupGroups(
              rule.group,
              remove: [oldGroup],
              add: newGroup,
            ),
          ),
        )
        .toList(growable: false);
    await saveAll(updated);
  }

  /// 删除分组：从所有规则中摘掉该分组标签（规则本身保留）
  Future<void> removeGroup(String group) async {
    final rules = await getByGroup(group);
    if (rules.isEmpty) return;
    final updated = rules
        .map(
          (rule) =>
              rule.copyWith(group: _regroupGroups(rule.group, remove: [group])),
        )
        .toList(growable: false);
    await saveAll(updated);
  }

  // ==================== 内部实现 ====================

  /// 按 1..N 重排 [rules] 的 order 并批量写回
  Future<void> _reindexAndSave(List<ReplaceRule> rules) async {
    if (rules.isEmpty) return;
    final updated = <ReplaceRule>[];
    for (var i = 0; i < rules.length; i++) {
      updated.add(rules[i].copyWith(order: i + 1));
    }
    await saveAll(updated);
  }

  /// 在逗号分隔的分组串上执行「移除 + 可选新增」
  ///
  /// 对应原项目 `ReplaceRuleViewModel.kt:106/121`：
  /// ```kotlin
  /// source.group?.splitNotBlank(",")?.toHashSet()?.let {
  ///     it.remove(oldGroup)          // delGroup 只有这一句
  ///     if (!newGroup.isNullOrEmpty()) it.add(newGroup)   // upGroup 才有
  ///     source.group = TextUtils.join(",", it)
  /// }
  /// ```
  /// 三点要对齐：① 分隔符是 `,` 但走 `splitNotBlank`，**会 trim**
  /// （改前的 `where(isNotEmpty)` 只判空、留下未 trim 的原串）；
  /// ② 顺序是 `toHashSet()` 的桶序（改前 `.toSet()` 是插入序），会写回字段；
  /// ③ 整块在 `?.let {}` 内——[raw] 为 null 时**原样返回 null**
  /// （改前会返回空串或只剩新分组名）。
  String? _regroupGroups(
    String? raw, {
    List<String> remove = const [],
    String? add,
  }) {
    if (raw == null) return null;
    final parts = raw.splitNotBlank(',');
    // 原项目：splitNotBlank(",").toHashSet() 之后才 remove / add
    final set = JavaHashSet(javaMapCapacity(parts.length));
    set.addAll(parts);
    for (final g in remove) {
      set.remove(g);
    }
    if (add != null && add.isNotEmpty) {
      set.add(add);
    }
    return set.toList().join(',');
  }
}
