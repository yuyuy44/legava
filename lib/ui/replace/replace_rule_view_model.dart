/// 替换规则 ViewModel - 对应原 Android 项目的 ReplaceRuleViewModel.kt
library;

import 'dart:async';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/entities/replace_rule.dart';
import 'package:legava_flutter/models/debug.dart';
import 'package:legava_flutter/utils/app_i18n.dart'; // Debug

/// 替换规则查询模式
enum ReplaceRuleQueryMode {
  /// 全部规则
  all,

  /// 搜索（按关键字匹配 group 或 name）
  search,

  /// 未分组
  noGroup,

  /// 按分组搜索
  groupSearch,

  /// 已启用
  enabled,

  /// 已禁用
  disabled,
}

/// 替换规则状态
class ReplaceRuleState {
  final List<ReplaceRule> rules;
  final bool isLoading;

  const ReplaceRuleState({this.rules = const [], this.isLoading = false});

  ReplaceRuleState copyWith({List<ReplaceRule>? rules, bool? isLoading}) {
    return ReplaceRuleState(
      rules: rules ?? this.rules,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// 替换规则 ViewModel
class ReplaceRuleViewModel extends StateNotifier<ReplaceRuleState> {
  StreamSubscription<List<ReplaceRule>>? _rulesSubscription;
  StreamSubscription<List<String>>? _groupsSubscription;

  /// 当前查询模式
  ReplaceRuleQueryMode _queryMode = ReplaceRuleQueryMode.all;

  /// 搜索关键字
  String _searchKey = '';

  /// 分组搜索关键字
  String _groupSearchKey = '';

  ReplaceRuleViewModel() : super(const ReplaceRuleState()) {
    // 初始化时监听全部规则
    _subscribeRules();
  }

  @override
  void dispose() {
    _rulesSubscription?.cancel();
    _groupsSubscription?.cancel();
    super.dispose();
  }

  /// 订阅规则 Stream（根据当前查询模式）
  void _subscribeRules() {
    _rulesSubscription?.cancel();

    Stream<List<ReplaceRule>> stream;
    switch (_queryMode) {
      case ReplaceRuleQueryMode.search:
        stream = appDb.replaceRuleDao.flowSearch(_searchKey);
        break;
      case ReplaceRuleQueryMode.noGroup:
        stream = appDb.replaceRuleDao.flowNoGroup();
        break;
      case ReplaceRuleQueryMode.groupSearch:
        stream = appDb.replaceRuleDao.flowGroupSearch(_groupSearchKey);
        break;
      case ReplaceRuleQueryMode.enabled:
        stream = appDb.replaceRuleDao.flowEnabled();
        break;
      case ReplaceRuleQueryMode.disabled:
        stream = appDb.replaceRuleDao.flowDisabled();
        break;
      case ReplaceRuleQueryMode.all:
        stream = appDb.replaceRuleDao.flowAll();
        break;
    }

    _rulesSubscription = stream.listen((rules) {
      if (!mounted) return;
      state = state.copyWith(rules: rules, isLoading: false);
    });
  }

  /// 更新替换规则
  Future<void> update(ReplaceRule rule) async {
    try {
      await appDb.replaceRuleDao.updateReplaceRule(replaceRule: rule);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('update_replace_rule_failed_arg', [e]), print: false);
    }
  }

  /// 批量更新替换规则
  Future<void> updateBatch(List<ReplaceRule> rules) async {
    try {
      await appDb.replaceRuleDao.updateReplaceRule(replaceRulesList: rules);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('batch_update_replace_rule_failed_arg', [e]), print: false);
    }
  }

  /// 删除替换规则
  Future<void> delete(ReplaceRule rule) async {
    try {
      await appDb.replaceRuleDao.deleteReplaceRule(replaceRule: rule);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('delete_replace_rule_failed_arg', [e]), print: false);
    }
  }

  /// 批量删除替换规则
  Future<void> deleteBatch(List<ReplaceRule> rules) async {
    try {
      await appDb.replaceRuleDao.deleteReplaceRule(replaceRulesList: rules);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('batch_delete_replace_rule_failed_arg', [e]), print: false);
    }
  }

  /// 置顶单个规则
  Future<void> toTop(ReplaceRule rule) async {
    try {
      final minOrder = await appDb.replaceRuleDao.minOrder ?? 0;
      rule.order = minOrder - 1;
      await appDb.replaceRuleDao.updateReplaceRule(replaceRule: rule);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('top_rule_failed_arg', [e]), print: false);
    }
  }

  /// 置顶选中规则
  Future<void> topSelect(List<ReplaceRule> rules) async {
    try {
      final minOrder = await appDb.replaceRuleDao.minOrder ?? 0;
      var newOrder = minOrder - rules.length;

      // 先在内存中修改所有规则，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
      for (final rule in rules) {
        newOrder++;
        rule.order = newOrder;
      }
      await appDb.replaceRuleDao.updateReplaceRule(replaceRulesList: rules);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('top_selected_rule_failed_arg', [e]), print: false);
    }
  }

  /// 置底单个规则
  Future<void> toBottom(ReplaceRule rule) async {
    try {
      final maxOrder = await appDb.replaceRuleDao.maxOrder ?? 0;
      rule.order = maxOrder + 1;
      await appDb.replaceRuleDao.updateReplaceRule(replaceRule: rule);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('bottom_rule_failed_arg', [e]), print: false);
    }
  }

  /// 置底选中规则
  Future<void> bottomSelect(List<ReplaceRule> rules) async {
    try {
      var maxOrder = await appDb.replaceRuleDao.maxOrder ?? 0;

      // 先在内存中修改所有规则，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
      for (final rule in rules) {
        rule.order = maxOrder;
        maxOrder++;
      }
      await appDb.replaceRuleDao.updateReplaceRule(replaceRulesList: rules);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('bottom_selected_rule_failed_arg', [e]), print: false);
    }
  }

  /// 重新排序
  Future<void> upOrder() async {
    try {
      final allRules = await appDb.replaceRuleDao.all;

      // 批量更新避免 N+1 事务开销
      for (var i = 0; i < allRules.length; i++) {
        allRules[i].order = i + 1;
      }
      await appDb.replaceRuleDao.updateReplaceRule(replaceRulesList: allRules);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('reorder_failed_arg', [e]), print: false);
    }
  }

  /// 拖拽排序
  ///
  /// 将规则从 oldIndex 移动到 newIndex，并更新所有规则的 order
  Future<void> reorder(int oldIndex, int newIndex) async {
    try {
      final allRules = await appDb.replaceRuleDao.all;

      if (oldIndex < 0 ||
          oldIndex >= allRules.length ||
          newIndex < 0 ||
          newIndex >= allRules.length) {
        return;
      }

      // 移动元素
      final item = allRules.removeAt(oldIndex);
      allRules.insert(newIndex, item);

      // 更新所有规则的 order（批量更新避免 N+1 事务开销）
      for (var i = 0; i < allRules.length; i++) {
        allRules[i].order = i + 1;
      }
      await appDb.replaceRuleDao.updateReplaceRule(replaceRulesList: allRules);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('drag_sort_failed_arg', [e]), print: false);
    }
  }

  /// 启用选中规则
  Future<void> enableSelection(List<ReplaceRule> rules) async {
    try {
      final updatedRules = rules
          .map((rule) => rule.copyWith(isEnabled: true))
          .toList();
      await appDb.replaceRuleDao.updateReplaceRule(
        replaceRulesList: updatedRules,
      );
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('enable_selected_rule_failed_arg', [e]), print: false);
    }
  }

  /// 禁用选中规则
  Future<void> disableSelection(List<ReplaceRule> rules) async {
    try {
      final updatedRules = rules
          .map((rule) => rule.copyWith(isEnabled: false))
          .toList();
      await appDb.replaceRuleDao.updateReplaceRule(
        replaceRulesList: updatedRules,
      );
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('disable_selected_rule_failed_arg', [e]), print: false);
    }
  }

  /// 删除选中规则
  Future<void> delSelection(List<ReplaceRule> rules) async {
    await deleteBatch(rules);
  }

  /// 添加分组
  Future<void> addGroup(String group) async {
    try {
      final noGroupRules = await appDb.replaceRuleDao.noGroup;

      final updatedRules = noGroupRules
          .map((rule) => rule.copyWith(group: group))
          .toList();
      await appDb.replaceRuleDao.updateReplaceRule(
        replaceRulesList: updatedRules,
      );
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('add_group_failed_arg', [e]), print: false);
    }
  }

  /// 更新分组
  Future<void> upGroup(String oldGroup, String? newGroup) async {
    try {
      final rules = await appDb.replaceRuleDao.getByGroup(oldGroup);

      final updatedRules = rules.map((rule) {
        final groups =
            rule.group?.split(',').where((g) => g.isNotEmpty).toSet() ?? {};
        groups.remove(oldGroup);

        if (newGroup != null && newGroup.isNotEmpty) {
          groups.add(newGroup);
        }

        return rule.copyWith(group: groups.join(','));
      }).toList();

      await appDb.replaceRuleDao.updateReplaceRule(
        replaceRulesList: updatedRules,
      );
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('update_group_failed_arg', [e]), print: false);
    }
  }

  /// 删除分组
  Future<void> delGroup(String group) async {
    try {
      final rules = await appDb.replaceRuleDao.getByGroup(group);

      final updatedRules = rules.map((rule) {
        final groups =
            rule.group?.split(',').where((g) => g.isNotEmpty).toSet() ?? {};
        groups.remove(group);
        return rule.copyWith(group: groups.join(','));
      }).toList();

      await appDb.replaceRuleDao.updateReplaceRule(
        replaceRulesList: updatedRules,
      );
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('delete_group_failed_arg', [e]), print: false);
    }
  }

  /// 加载所有规则（切换到全部模式并监听 Stream）
  void loadRules() {
    _queryMode = ReplaceRuleQueryMode.all;
    _subscribeRules();
  }

  /// 搜索规则（切换到搜索模式并监听 Stream）
  void searchRules(String keyword) {
    _searchKey = keyword;
    _queryMode = ReplaceRuleQueryMode.search;
    _subscribeRules();
  }

  /// 按分组搜索（切换到分组搜索模式并监听 Stream）
  void searchByGroup(String group) {
    _groupSearchKey = group;
    _queryMode = ReplaceRuleQueryMode.groupSearch;
    _subscribeRules();
  }

  /// 获取无分组规则（切换到未分组模式并监听 Stream）
  void loadNoGroupRules() {
    _queryMode = ReplaceRuleQueryMode.noGroup;
    _subscribeRules();
  }

  /// 获取已启用规则（对应原项目搜索关键字"已启用"过滤）
  void loadEnabledRules() {
    _queryMode = ReplaceRuleQueryMode.enabled;
    _subscribeRules();
  }

  /// 获取已禁用规则（对应原项目搜索关键字"已禁用"过滤）
  void loadDisabledRules() {
    _queryMode = ReplaceRuleQueryMode.disabled;
    _subscribeRules();
  }

  /// 获取所有分组（一次性查询，非实时）
  Future<List<String>> getGroups() async {
    try {
      return await appDb.replaceRuleDao.getAllGroups();
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('get_groups_failed_arg', [e]), print: false);
      return [];
    }
  }

  /// 流式获取所有分组（实时监听分组变化）
  Stream<List<String>> flowGroups() {
    return appDb.replaceRuleDao.flowGroups();
  }
}

/// ReplaceRuleViewModel Provider
final replaceRuleViewModelProvider =
    StateNotifierProvider<ReplaceRuleViewModel, ReplaceRuleState>(
      (ref) => ReplaceRuleViewModel(),
    );
