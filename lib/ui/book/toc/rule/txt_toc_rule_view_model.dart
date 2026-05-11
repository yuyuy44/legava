import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/txt_toc_rule.dart';

/// TXT 目录规则状态
class TxtTocRuleState {
  final List<TxtTocRule> rules;
  final List<TxtTocRule> selectedRules;
  final bool isLoading;

  const TxtTocRuleState({
    this.rules = const [],
    this.selectedRules = const [],
    this.isLoading = false,
  });

  TxtTocRuleState copyWith({
    List<TxtTocRule>? rules,
    List<TxtTocRule>? selectedRules,
    bool? isLoading,
  }) {
    return TxtTocRuleState(
      rules: rules ?? this.rules,
      selectedRules: selectedRules ?? this.selectedRules,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// TXT 目录规则 Notifier - 对应原 Android 项目的 TxtTocRuleViewModel.kt
///
/// TODO: 需要实现完整的 TXT 目录规则管理逻辑
class TxtTocRuleViewModel extends StateNotifier<TxtTocRuleState> {
  TxtTocRuleViewModel() : super(const TxtTocRuleState()) {
    _loadRules();
  }

  /// 加载规则列表
  Future<void> _loadRules() async {
    state = state.copyWith(isLoading: true);

    try {
      // TODO: 需要从数据库获取规则列表
      // final rules = await appDb.txtTocRuleDao.getAll();

      if (!mounted) return;

      state = state.copyWith(
        rules: [], // TODO: 替换为实际数据
        isLoading: false,
      );
    } catch (e) {
      if (!mounted) return;

      state = state.copyWith(isLoading: false);
      // TODO: 错误处理
    }
  }

  /// 保存规则（对应原项目 save 方法，Line 11-15）
  Future<void> save(TxtTocRule rule) async {
    try {
      await appDb.txtTocRuleDao.insert(rule);
      await _loadRules();
    } catch (e) {
      // TODO: 错误处理
    }
  }

  /// 删除规则（对应原项目 del 方法，Line 17-21）
  Future<void> delete(List<TxtTocRule> rules) async {
    try {
      for (final rule in rules) {
        await appDb.txtTocRuleDao.delete(rule);
      }
      await _loadRules();
    } catch (e) {
      // TODO: 错误处理
    }
  }

  /// 更新规则（对应原项目 update 方法，Line 23-27）
  Future<void> update(List<TxtTocRule> rules) async {
    try {
      for (final rule in rules) {
        await appDb.txtTocRuleDao.update(rule);
      }
      await _loadRules();
    } catch (e) {
      // TODO: 错误处理
    }
  }

  /// 导入默认规则（对应原项目 importDefault 方法，Line 29-33）
  Future<void> importDefault() async {
    try {
      // TODO: 需要实现 DefaultData.importDefaultTocRules
      throw UnimplementedError('DefaultData.importDefaultTocRules 尚未实现');
    } catch (e) {
      // TODO: 错误处理
    }
  }

  /// 置顶规则（对应原项目 toTop 方法，Line 35-43）
  Future<void> toTop(List<TxtTocRule> rules) async {
    try {
      // TODO: 需要实现置顶逻辑
      throw UnimplementedError('置顶功能尚未实现');
    } catch (e) {
      // TODO: 错误处理
    }
  }

  /// 置底规则（对应原项目 toBottom 方法，Line 45-53）
  Future<void> toBottom(List<TxtTocRule> rules) async {
    try {
      // TODO: 需要实现置底逻辑
      throw UnimplementedError('置底功能尚未实现');
    } catch (e) {
      // TODO: 错误处理
    }
  }

  /// 重新排序（对应原项目 upOrder 方法，Line 55-63）
  Future<void> reorder() async {
    try {
      // TODO: 需要实现重新排序逻辑
      throw UnimplementedError('重新排序功能尚未实现');
    } catch (e) {
      // TODO: 错误处理
    }
  }

  /// 启用选中的规则（对应原项目 enableSelection 方法，Line 65-70）
  Future<void> enableSelection(List<TxtTocRule> rules) async {
    try {
      for (final rule in rules) {
        final enabledRule = rule.copyWith(enable: true);
        await appDb.txtTocRuleDao.insert(enabledRule);
      }
      await _loadRules();
    } catch (e) {
      // TODO: 错误处理
    }
  }

  /// 禁用选中的规则（对应原项目 disableSelection 方法，Line 72-77）
  Future<void> disableSelection(List<TxtTocRule> rules) async {
    try {
      for (final rule in rules) {
        final disabledRule = rule.copyWith(enable: false);
        await appDb.txtTocRuleDao.insert(disabledRule);
      }
      await _loadRules();
    } catch (e) {
      // TODO: 错误处理
    }
  }

  /// 选择/取消选择规则
  void toggleRuleSelection(TxtTocRule rule) {
    final selectedRules = List<TxtTocRule>.from(state.selectedRules);

    if (selectedRules.contains(rule)) {
      selectedRules.remove(rule);
    } else {
      selectedRules.add(rule);
    }

    state = state.copyWith(selectedRules: selectedRules);
  }

  /// 全选/取消全选
  void selectAllRules() {
    if (state.selectedRules.length == state.rules.length) {
      state = state.copyWith(selectedRules: []);
    } else {
      state = state.copyWith(selectedRules: List.from(state.rules));
    }
  }
}

final txtTocRuleViewModelProvider =
    StateNotifierProvider<TxtTocRuleViewModel, TxtTocRuleState>(
      (ref) => TxtTocRuleViewModel(),
    );
