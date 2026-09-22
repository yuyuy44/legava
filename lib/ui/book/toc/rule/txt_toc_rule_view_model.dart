import 'dart:async';
import 'package:legava/data/entities/txt_toc_rule.dart';
import 'package:legava/data/repository/txt_toc_rule_repository.dart';
import 'package:legava/helpers/default_data.dart';
import 'package:legava/data/repository/repository_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'txt_toc_rule_view_model.g.dart';

/// TXT 目录规则状态
class TxtTocRuleState {
  final List<TxtTocRule> rules;
  final List<TxtTocRule> selectedRules;
  final bool isLoading;
  final String searchKey; // 搜索关键字

  const TxtTocRuleState({
    this.rules = const [],
    this.selectedRules = const [],
    this.isLoading = false,
    this.searchKey = '',
  });

  TxtTocRuleState copyWith({
    List<TxtTocRule>? rules,
    List<TxtTocRule>? selectedRules,
    bool? isLoading,
    String? searchKey,
  }) {
    return TxtTocRuleState(
      rules: rules ?? this.rules,
      selectedRules: selectedRules ?? this.selectedRules,
      isLoading: isLoading ?? this.isLoading,
      searchKey: searchKey ?? this.searchKey,
    );
  }
}

/// TXT 目录规则 Notifier - 对应原 Android 项目的 TxtTocRuleViewModel.kt
@Riverpod(keepAlive: true)
class TxtTocRuleViewModel extends _$TxtTocRuleViewModel {
  @override
  TxtTocRuleState build() {
    // 原构造函数 body：build() 期间不允许读写 state，延迟到下一个 microtask
    unawaited(Future.microtask(() {
      unawaited(_loadRules());
    }));
    return const TxtTocRuleState();
  }

  /// 目录规则仓储（可在测试中注入替身）
  TxtTocRuleRepository get _rules => ref.read(txtTocRuleRepositoryProvider);

  /// 加载规则列表
  Future<void> _loadRules() async {
    state = state.copyWith(isLoading: true);

    try {
      final allRules = await _rules.all();

      // 根据搜索关键字过滤
      final filteredRules = state.searchKey.isEmpty
          ? allRules
          : allRules.where((rule) {
              return rule.name.contains(state.searchKey) ||
                  rule.rule.contains(state.searchKey);
            }).toList();

      if (!ref.mounted) return;

      state = state.copyWith(rules: filteredRules, isLoading: false);
    } catch (e) {
      if (!ref.mounted) return;

      state = state.copyWith(isLoading: false);
    }
  }

  /// 设置搜索关键字并重新加载
  Future<void> setSearchKey(String key) async {
    state = state.copyWith(searchKey: key);
    await _loadRules();
  }

  /// 保存规则（对应原项目 save 方法，Line 11-15）
  Future<void> save(TxtTocRule rule) async {
    try {
      await _rules.insert(rule: rule);
      await _loadRules();
    } catch (e) {
      // 错误处理
    }
  }

  /// 删除规则（对应原项目 del 方法，Line 17-21）
  Future<void> delete(List<TxtTocRule> rules) async {
    try {
      // 批量删除（单事务，避免逐条 await 的 N 次事务开销）
      await _rules.remove(ruleList: rules);
      await _loadRules();
    } catch (e) {
      // 错误处理
    }
  }

  /// 更新规则（对应原项目 update 方法，Line 23-27）
  Future<void> update(List<TxtTocRule> rules) async {
    try {
      // 批量更新（单事务，避免逐条 await 的 N 次事务开销）
      await _rules.update(ruleList: rules);
      await _loadRules();
    } catch (e) {
      // 错误处理
    }
  }

  /// 导入默认规则（对应原项目 importDefault 方法，Line 29-33）
  Future<void> importDefault() async {
    try {
      await DefaultData.importDefaultTocRules();
      await _loadRules();
    } catch (e) {
      // 错误处理
    }
  }

  /// 置顶规则（对应原项目 toTop 方法，Line 35-43）
  Future<void> toTop(List<TxtTocRule> rules) async {
    try {
      final minOrder = await _rules.minOrder;
      // 先在内存中生成所有更新规则，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
      final updatedRules = <TxtTocRule>[];
      for (var i = 0; i < rules.length; i++) {
        updatedRules.add(rules[i].copyWith(serialNumber: minOrder - 1 - i));
      }
      await _rules.update(ruleList: updatedRules);
      await _loadRules();
    } catch (e) {
      // 错误处理
    }
  }

  /// 置底规则（对应原项目 toBottom 方法，Line 45-53）
  Future<void> toBottom(List<TxtTocRule> rules) async {
    try {
      final maxOrder = await _rules.maxOrder;
      // 先在内存中生成所有更新规则，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
      final updatedRules = <TxtTocRule>[];
      for (var i = 0; i < rules.length; i++) {
        updatedRules.add(rules[i].copyWith(serialNumber: maxOrder + 1 + i));
      }
      await _rules.update(ruleList: updatedRules);
      await _loadRules();
    } catch (e) {
      // 错误处理
    }
  }

  /// 重新排序（对应原项目 upOrder 方法，Line 55-63）
  Future<void> reorder() async {
    try {
      final rules = await _rules.all();
      // 先在内存中生成所有更新规则，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
      final updatedRules = <TxtTocRule>[];
      for (var i = 0; i < rules.length; i++) {
        updatedRules.add(rules[i].copyWith(serialNumber: i + 1));
      }
      await _rules.update(ruleList: updatedRules);
      await _loadRules();
    } catch (e) {
      // 错误处理
    }
  }

  /// 启用选中的规则（对应原项目 enableSelection 方法，Line 65-70）
  Future<void> enableSelection(List<TxtTocRule> rules) async {
    try {
      // 先在内存中生成所有启用规则，再批量插入（单事务，避免逐条 await 的 N 次事务开销）
      final enabledRules = rules.map((r) => r.copyWith(enable: true)).toList();
      await _rules.insert(ruleList: enabledRules);
      await _loadRules();
    } catch (e) {
      // 错误处理
    }
  }

  /// 禁用选中的规则（对应原项目 disableSelection 方法，Line 72-77）
  Future<void> disableSelection(List<TxtTocRule> rules) async {
    try {
      // 先在内存中生成所有禁用规则，再批量插入（单事务，避免逐条 await 的 N 次事务开销）
      final disabledRules = rules
          .map((r) => r.copyWith(enable: false))
          .toList();
      await _rules.insert(ruleList: disabledRules);
      await _loadRules();
    } catch (e) {
      // 错误处理
    }
  }

  /// 选择/取消选择规则（对应原项目 adapter.toggleSelection）
  void toggleRuleSelection(TxtTocRule rule) {
    final selectedRules = List<TxtTocRule>.from(state.selectedRules);

    if (selectedRules.contains(rule)) {
      selectedRules.remove(rule);
    } else {
      selectedRules.add(rule);
    }

    state = state.copyWith(selectedRules: selectedRules);
  }

  /// 选择/取消选择规则（基于 bool 参数，对应原项目 DragSelectTouchHelper.AdvanceCallback.updateSelectState）
  ///
  /// 用于 DragSelectReorderableListView 的拖拽区间多选
  void selectRule(TxtTocRule rule, bool selected) {
    final selectedRules = List<TxtTocRule>.from(state.selectedRules);
    if (selected) {
      if (!selectedRules.contains(rule)) {
        selectedRules.add(rule);
      }
    } else {
      selectedRules.remove(rule);
    }
    state = state.copyWith(selectedRules: selectedRules);
  }

  /// 全选（对应原项目 adapter.selectAll）
  void selectAll() {
    state = state.copyWith(selectedRules: List.from(state.rules));
  }

  /// 清除选择
  void clearSelection() {
    state = state.copyWith(selectedRules: []);
  }

  /// 反选（对应原项目 adapter.revertSelection）
  void revertSelection() {
    final allRules = state.rules;
    final currentSelected = state.selectedRules;
    final newSelection = <TxtTocRule>[];
    for (final rule in allRules) {
      if (!currentSelected.contains(rule)) {
        newSelection.add(rule);
      }
    }
    state = state.copyWith(selectedRules: newSelection);
  }

  /// 全选/取消全选（保留用于兼容性）
  void selectAllRules() {
    if (state.selectedRules.length == state.rules.length) {
      state = state.copyWith(selectedRules: []);
    } else {
      state = state.copyWith(selectedRules: List.from(state.rules));
    }
  }
}


