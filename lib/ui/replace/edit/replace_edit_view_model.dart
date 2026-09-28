/// 编辑替换规则 ViewModel - 对应原 Android 项目的 ReplaceEditViewModel.kt
library;

import 'dart:convert';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/utils/app_i18n.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'replace_edit_view_model.g.dart';

/// 编辑替换规则状态
class ReplaceEditState {
  final ReplaceRule? rule;
  final bool isLoading;
  final String? error;

  const ReplaceEditState({this.rule, this.isLoading = false, this.error});

  ReplaceEditState copyWith({
    ReplaceRule? rule,
    bool? isLoading,
    String? error,
  }) {
    return ReplaceEditState(
      rule: rule ?? this.rule,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 编辑替换规则 ViewModel
@Riverpod()
class ReplaceEditViewModel extends _$ReplaceEditViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  /// family 参数：替换规则 id（null 表示新建）
  ///
  /// 每条规则一份独立实例与 state，编辑 B 规则不会残留 A 规则的内容。
  /// autoDispose 使页面关闭即释放。
  late final int? _id;

  @override
  ReplaceEditState build(int? id) {
    _id = id;
    return const ReplaceEditState();
  }

  /// 初始化数据
  Future<void> initData({
    String? pattern,
    bool? isRegex,
    String? scope,
  }) async {
    final id = _id;
    try {
      state = state.copyWith(isLoading: true);

      ReplaceRule? rule;

      if (id != null && id > 0) {
        // 编辑现有规则
        rule = await _appDb.replaceRuleDao.findById(id);
      } else {
        // 创建新规则
        rule = ReplaceRule(
          name: pattern ?? '',
          pattern: pattern ?? '',
          isRegex: isRegex ?? false,
          scope: scope,
        );
      }

      state = state.copyWith(rule: rule, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: AppI18n.tFormat('load_data_failed_arg', [e]));
    }
  }

  /// 从剪贴板粘贴规则（对应原项目 ReplaceEditViewModel.pasteRule Line 39-53）
  Future<void> pasteRule(String clipboardText) async {
    try {
      if (clipboardText.isEmpty) {
        state = state.copyWith(error: AppI18n.t('clipboard_empty'));
        return;
      }

      // 解析 JSON（对应原项目 Line 45）
      final jsonMap = jsonDecode(clipboardText) as Map<String, dynamic>;
      final rule = ReplaceRule.fromJson(jsonMap);

      // 更新状态
      state = state.copyWith(rule: rule, error: null);
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('wrong_format_arg', [e]));
    }
  }

  /// 保存规则
  Future<bool> save(ReplaceRule rule) async {
    try {
      // 验证规则
      rule.checkValid();

      // 设置排序（对应原项目 order == Int.MIN_VALUE 时自动排序）
      if (rule.order == -2147483648) {
        final maxOrder = await _appDb.replaceRuleDao.maxOrder ?? 0;
        rule = rule.copyWith(order: maxOrder + 1);
      }

      // 插入或更新
      await _appDb.replaceRuleDao.insertReplaceRule(replaceRule: rule);

      return true;
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('save_failed', [e]));
      return false;
    }
  }

  /// 清除错误
  void clearError() {
    state = state.copyWith(error: null);
  }
}


