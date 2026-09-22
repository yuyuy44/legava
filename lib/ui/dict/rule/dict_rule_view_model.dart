/// 词典规则 ViewModel - 对应原 Android 项目的 DictRuleViewModel.kt
library;

import 'package:legava/data/entities/dict_rule.dart';
import 'package:legava/data/repository/dict_rule_repository.dart';
import 'package:legava/models/debug.dart'; // Debug
import 'package:legava/helpers/default_data.dart'; // DefaultData
import 'package:legava/constants/app_log.dart';
import 'package:legava/utils/app_i18n.dart'; // AppLog
import 'package:legava/data/repository/repository_providers.dart';
import 'dart:async';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'dict_rule_view_model.g.dart';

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
@Riverpod(keepAlive: true)
class DictRuleViewModel extends _$DictRuleViewModel {
  @override
  DictRuleState build() {
    return const DictRuleState();
  }

  /// 词典规则仓储（可在测试中注入替身）
  DictRuleRepository get _rules => ref.read(dictRuleRepositoryProvider);

  /// 加载所有词典规则
  Future<void> loadRules() async {
    try {
      state = state.copyWith(isLoading: true);
      final rules = await _rules.all();
      state = state.copyWith(rules: rules, isLoading: false);
    } catch (e) {
      AppLog().put('加载词典规则失败', error: e);
      state = state.copyWith(isLoading: false);
    }
  }

  /// 更新词典规则（对应原项目 Line 14-22）
  Future<void> update(DictRule dictRule) async {
    try {
      await _rules.update(dictRule: dictRule);
    } catch (e) {
      final msg = AppI18n.tFormat('update_dict_rule_error_arg', [e]);
      Debug.log(msg: msg, print: false);
    }
  }

  /// 批量更新词典规则
  Future<void> updateAll(List<DictRule> rules) async {
    try {
      await _rules.update(dictRuleList: rules);
    } catch (e) {
      final msg = AppI18n.tFormat('batch_update_dict_rule_error_arg', [e]);
      Debug.log(msg: msg, print: false);
    }
  }

  /// 删除词典规则（对应原项目 Line 24-32）
  Future<void> delete(DictRule dictRule) async {
    try {
      await _rules.remove(dictRule: dictRule);
    } catch (e) {
      final msg = AppI18n.tFormat('delete_dict_rule_error_arg', [e]);
      Debug.log(msg: msg, print: false);
    }
  }

  /// 批量删除词典规则
  Future<void> deleteAll(List<DictRule> rules) async {
    try {
      await _rules.remove(dictRuleList: rules);
    } catch (e) {
      final msg = AppI18n.tFormat('batch_delete_dict_rule_error_arg', [e]);
      Debug.log(msg: msg, print: false);
    }
  }

  /// 更新排序号（对应原项目 Line 34-42）
  Future<void> upSortNumber() async {
    try {
      final rules = await _rules.all();
      for (int i = 0; i < rules.length; i++) {
        rules[i] = rules[i].copyWith(sortNumber: i + 1);
      }
      await _rules.insert(dictRuleList: rules);
    } catch (e) {
      final msg = AppI18n.tFormat('update_sort_number_error_arg', [e]);
      Debug.log(msg: msg, print: false);
    }
  }

  /// 启用选中的规则（对应原项目 Line 44-49）
  Future<void> enableSelection(List<DictRule> rules) async {
    try {
      final updatedRules = rules.map((rule) {
        return rule.copyWith(enabled: true);
      }).toList();
      await _rules.insert(dictRuleList: updatedRules);
    } catch (e) {
      final msg = AppI18n.tFormat('enable_rule_error_arg', [e]);
      Debug.log(msg: msg, print: false);
    }
  }

  /// 禁用选中的规则（对应原项目 Line 51-56）
  Future<void> disableSelection(List<DictRule> rules) async {
    try {
      final updatedRules = rules.map((rule) {
        return rule.copyWith(enabled: false);
      }).toList();
      await _rules.insert(dictRuleList: updatedRules);
    } catch (e) {
      final msg = AppI18n.tFormat('disable_rule_error_arg', [e]);
      Debug.log(msg: msg, print: false);
    }
  }

  /// 拖拽排序（对应原项目 DictRuleAdapter.swap + onClearView）
  Future<void> reorder(int oldIndex, int newIndex) async {
    try {
      final allRules = await _rules.all();

      if (oldIndex < 0 ||
          oldIndex >= allRules.length ||
          newIndex < 0 ||
          newIndex >= allRules.length) {
        return;
      }

      // 移动元素
      final item = allRules.removeAt(oldIndex);
      allRules.insert(newIndex, item);

      // 更新所有规则的 sortNumber（批量更新避免 N+1 事务开销）
      for (var i = 0; i < allRules.length; i++) {
        allRules[i] = allRules[i].copyWith(sortNumber: i + 1);
      }
      await _rules.update(dictRuleList: allRules);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('drag_sort_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 导入默认词典规则（对应原项目 Line 58-62）
  Future<void> importDefault() async {
    try {
      // 调用 DefaultData.importDefaultDictRules()
      await DefaultData.importDefaultDictRules();
    } catch (e) {
      final msg = AppI18n.tFormat('import_default_rule_error_arg', [e]);
      Debug.log(msg: msg, print: false);
    }
  }
}


