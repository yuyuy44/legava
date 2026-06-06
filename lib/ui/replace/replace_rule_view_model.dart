/// 替换规则 ViewModel - 对应原 Android 项目的 ReplaceRuleViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/replace_rule.dart';
import 'package:legado_flutter/models/debug.dart'; // Debug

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
  ReplaceRuleViewModel() : super(const ReplaceRuleState());

  /// 更新替换规则
  Future<void> update(ReplaceRule rule) async {
    try {
      await appDb.replaceRuleDao.updateReplaceRule(replaceRule: rule);
      // 重新加载列表
      await loadRules();
    } catch (e) {
      Debug.log(msg: '更新替换规则失败: $e', print: false);
    }
  }

  /// 批量更新替换规则
  Future<void> updateBatch(List<ReplaceRule> rules) async {
    try {
      await appDb.replaceRuleDao.updateReplaceRule(replaceRulesList: rules);
      // 重新加载列表
      await loadRules();
    } catch (e) {
      Debug.log(msg: '批量更新替换规则失败: $e', print: false);
    }
  }

  /// 删除替换规则
  Future<void> delete(ReplaceRule rule) async {
    try {
      await appDb.replaceRuleDao.deleteReplaceRule(replaceRule: rule);
      // 重新加载列表
      await loadRules();
    } catch (e) {
      Debug.log(msg: '删除替换规则失败: $e', print: false);
    }
  }

  /// 批量删除替换规则
  Future<void> deleteBatch(List<ReplaceRule> rules) async {
    try {
      await appDb.replaceRuleDao.deleteReplaceRule(replaceRulesList: rules);
      // 重新加载列表
      await loadRules();
    } catch (e) {
      Debug.log(msg: '批量删除替换规则失败: $e', print: false);
    }
  }

  /// 置顶单个规则
  Future<void> toTop(ReplaceRule rule) async {
    try {
      final minOrder = await appDb.replaceRuleDao.minOrder ?? 0;
      rule.order = minOrder - 1;
      await appDb.replaceRuleDao.updateReplaceRule(replaceRule: rule);
      await loadRules();
    } catch (e) {
      Debug.log(msg: '置顶规则失败: $e', print: false);
    }
  }

  /// 置顶选中规则
  Future<void> topSelect(List<ReplaceRule> rules) async {
    try {
      final minOrder = await appDb.replaceRuleDao.minOrder ?? 0;
      var newOrder = minOrder - rules.length;

      for (final rule in rules) {
        newOrder++;
        rule.order = newOrder;
        await appDb.replaceRuleDao.updateReplaceRule(replaceRule: rule);
      }

      await loadRules();
    } catch (e) {
      Debug.log(msg: '置顶选中规则失败: $e', print: false);
    }
  }

  /// 置底单个规则
  Future<void> toBottom(ReplaceRule rule) async {
    try {
      final maxOrder = await appDb.replaceRuleDao.maxOrder ?? 0;
      rule.order = maxOrder + 1;
      await appDb.replaceRuleDao.updateReplaceRule(replaceRule: rule);
      await loadRules();
    } catch (e) {
      Debug.log(msg: '置底规则失败: $e', print: false);
    }
  }

  /// 置底选中规则
  Future<void> bottomSelect(List<ReplaceRule> rules) async {
    try {
      var maxOrder = await appDb.replaceRuleDao.maxOrder ?? 0;

      for (final rule in rules) {
        rule.order = maxOrder;
        maxOrder++;
        await appDb.replaceRuleDao.updateReplaceRule(replaceRule: rule);
      }

      await loadRules();
    } catch (e) {
      Debug.log(msg: '置底选中规则失败: $e', print: false);
    }
  }

  /// 重新排序
  Future<void> upOrder() async {
    try {
      final allRules = await appDb.replaceRuleDao.all;

      for (var i = 0; i < allRules.length; i++) {
        allRules[i].order = i + 1;
        await appDb.replaceRuleDao.updateReplaceRule(replaceRule: allRules[i]);
      }

      await loadRules();
    } catch (e) {
      Debug.log(msg: '重新排序失败: $e', print: false);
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

      // 更新所有规则的 order
      for (var i = 0; i < allRules.length; i++) {
        allRules[i].order = i + 1;
        await appDb.replaceRuleDao.updateReplaceRule(replaceRule: allRules[i]);
      }

      await loadRules();
    } catch (e) {
      Debug.log(msg: '拖拽排序失败: $e', print: false);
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
      await loadRules();
    } catch (e) {
      Debug.log(msg: '启用选中规则失败: $e', print: false);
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
      await loadRules();
    } catch (e) {
      Debug.log(msg: '禁用选中规则失败: $e', print: false);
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

      await loadRules();
    } catch (e) {
      Debug.log(msg: '添加分组失败: $e', print: false);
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
      await loadRules();
    } catch (e) {
      Debug.log(msg: '更新分组失败: $e', print: false);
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
      await loadRules();
    } catch (e) {
      Debug.log(msg: '删除分组失败: $e', print: false);
    }
  }

  /// 加载所有规则
  Future<void> loadRules() async {
    try {
      state = state.copyWith(isLoading: true);
      final rules = await appDb.replaceRuleDao.all;
      state = state.copyWith(rules: rules, isLoading: false);
    } catch (e) {
      Debug.log(msg: '加载替换规则失败: $e', print: false);
      state = state.copyWith(isLoading: false);
    }
  }

  /// 搜索规则
  Future<void> searchRules(String keyword) async {
    try {
      state = state.copyWith(isLoading: true);
      final rules = await appDb.replaceRuleDao.flowSearch(keyword).first;
      state = state.copyWith(rules: rules, isLoading: false);
    } catch (e) {
      Debug.log(msg: '搜索替换规则失败: $e', print: false);
      state = state.copyWith(isLoading: false);
    }
  }

  /// 按分组搜索
  Future<void> searchByGroup(String group) async {
    try {
      state = state.copyWith(isLoading: true);
      final rules = await appDb.replaceRuleDao.getByGroup(group);
      state = state.copyWith(rules: rules, isLoading: false);
    } catch (e) {
      Debug.log(msg: '按分组搜索失败: $e', print: false);
      state = state.copyWith(isLoading: false);
    }
  }

  /// 获取无分组规则
  Future<void> loadNoGroupRules() async {
    try {
      state = state.copyWith(isLoading: true);
      final rules = await appDb.replaceRuleDao.noGroup;
      state = state.copyWith(rules: rules, isLoading: false);
    } catch (e) {
      Debug.log(msg: '加载无分组规则失败: $e', print: false);
      state = state.copyWith(isLoading: false);
    }
  }

  /// 获取所有分组
  Future<List<String>> getGroups() async {
    try {
      return await appDb.replaceRuleDao.getAllGroups();
    } catch (e) {
      Debug.log(msg: '获取分组失败: $e', print: false);
      return [];
    }
  }
}

/// ReplaceRuleViewModel Provider
final replaceRuleViewModelProvider =
    StateNotifierProvider<ReplaceRuleViewModel, ReplaceRuleState>(
      (ref) => ReplaceRuleViewModel(),
    );
