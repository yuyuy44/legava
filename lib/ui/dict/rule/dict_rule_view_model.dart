/// 词典规则 ViewModel - 对应原 Android 项目的 DictRuleViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/dict_rule.dart';

/// 词典规则状态
class DictRuleState {
  final List<DictRule> rules;
  final bool isLoading;

  const DictRuleState({this.rules = const [], this.isLoading = false});

  DictRuleState copyWith({List<DictRule>? rules, bool? isLoading}) {
    return DictRuleState(
      rules: rules ?? this.rules,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// 词典规则 ViewModel
class DictRuleViewModel extends StateNotifier<DictRuleState> {
  DictRuleViewModel() : super(const DictRuleState());

  /// 加载所有词典规则
  Future<void> loadRules() async {
    try {
      state = state.copyWith(isLoading: true);
      final rules = await appDb.dictRuleDao.getAll();
      state = state.copyWith(rules: rules, isLoading: false);
    } catch (e) {
      print('加载词典规则失败: $e');
      state = state.copyWith(isLoading: false);
    }
  }

  /// 更新词典规则
  Future<void> update(DictRule dictRule) async {
    try {
      await appDb.dictRuleDao.update(dictRule);
    } catch (e) {
      print('更新字典规则出错: $e');
      // TODO: 显示错误提示
    }
  }

  /// 批量更新词典规则
  Future<void> updateAll(List<DictRule> rules) async {
    try {
      for (final rule in rules) {
        await appDb.dictRuleDao.update(rule);
      }
    } catch (e) {
      print('批量更新字典规则出错: $e');
      // TODO: 显示错误提示
    }
  }

  /// 删除词典规则
  Future<void> delete(DictRule dictRule) async {
    try {
      await appDb.dictRuleDao.delete(dictRule.name);
    } catch (e) {
      print('删除字典规则出错: $e');
      // TODO: 显示错误提示
    }
  }

  /// 批量删除词典规则
  Future<void> deleteAll(List<DictRule> rules) async {
    try {
      for (final rule in rules) {
        await appDb.dictRuleDao.delete(rule.name);
      }
    } catch (e) {
      print('批量删除字典规则出错: $e');
      // TODO: 显示错误提示
    }
  }

  /// 更新排序号
  Future<void> upSortNumber() async {
    try {
      final rules = await appDb.dictRuleDao.getAll();
      for (int i = 0; i < rules.length; i++) {
        rules[i].sortNumber = i + 1;
      }
      await appDb.dictRuleDao.insertAll(rules);
    } catch (e) {
      print('更新排序号出错: $e');
      // TODO: 显示错误提示
    }
  }

  /// 启用选中的规则
  Future<void> enableSelection(List<DictRule> rules) async {
    try {
      final updatedRules = rules.map((rule) {
        return rule.copyWith(enabled: true);
      }).toList();
      await appDb.dictRuleDao.insertAll(updatedRules);
    } catch (e) {
      print('启用规则出错: $e');
      // TODO: 显示错误提示
    }
  }

  /// 禁用选中的规则
  Future<void> disableSelection(List<DictRule> rules) async {
    try {
      final updatedRules = rules.map((rule) {
        return rule.copyWith(enabled: false);
      }).toList();
      await appDb.dictRuleDao.insertAll(updatedRules);
    } catch (e) {
      print('禁用规则出错: $e');
      // TODO: 显示错误提示
    }
  }

  /// 导入默认词典规则
  Future<void> importDefault() async {
    try {
      // TODO: 实现 DefaultData.importDefaultDictRules()
      print('TODO: 导入默认词典规则');
      // 这里需要实现导入默认数据的逻辑
    } catch (e) {
      print('导入默认规则出错: $e');
      // TODO: 显示错误提示
    }
  }
}

/// DictRuleViewModel Provider
final dictRuleViewModelProvider =
    StateNotifierProvider<DictRuleViewModel, DictRuleState>(
      (ref) => DictRuleViewModel(),
    );
