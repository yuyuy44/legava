/// 替换规则 ViewModel - 对应原 Android 项目的 ReplaceRuleViewModel.kt
library;

import 'dart:async';
import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/data/repository/replace_rule_repository.dart';
import 'package:legava/data/repository/repository_providers.dart';
import 'package:legava/models/debug.dart';
import 'package:legava/utils/app_i18n.dart'; // Debug
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'replace_rule_view_model.g.dart';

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
///
/// 职责收敛后本类只负责：订阅数据源 → 维护 UI 状态 → 把领域操作委派给
/// [ReplaceRuleRepository] → 捕获异常并转成用户可读的 i18n 文案。
/// 排序/分组等纯领域计算已下沉至 Repository，不在 ViewModel 内做算术。
@Riverpod(keepAlive: true)
class ReplaceRuleViewModel extends _$ReplaceRuleViewModel {
  StreamSubscription<List<ReplaceRule>>? _rulesSubscription;
  StreamSubscription<List<String>>? _groupsSubscription;

  /// 数据仓库（可在测试中注入替身）
  ReplaceRuleRepository get _repository => ref.read(replaceRuleRepositoryProvider);

  /// 当前查询模式
  ReplaceRuleQueryMode _queryMode = ReplaceRuleQueryMode.all;

  /// 搜索关键字
  String _searchKey = '';

  /// 分组搜索关键字
  String _groupSearchKey = '';
  @override
  ReplaceRuleState build() {
    // 原构造函数 body：build() 期间不允许读写 state，延迟到下一个 microtask
    unawaited(Future.microtask(() {
      // 初始化时监听全部规则
      _subscribeRules();
    }));
    // 原 dispose()：Notifier 无 dispose 可覆写，改为注册销毁回调
    ref.onDispose(() {
      unawaited(_rulesSubscription?.cancel());
      unawaited(_groupsSubscription?.cancel());
    });
    return const ReplaceRuleState();
  }

  /// 订阅规则 Stream（根据当前查询模式）
  void _subscribeRules() {
    unawaited(_rulesSubscription?.cancel());

    Stream<List<ReplaceRule>> stream;
    switch (_queryMode) {
      case ReplaceRuleQueryMode.search:
        stream = _repository.watchSearch(_searchKey);
        break;
      case ReplaceRuleQueryMode.noGroup:
        stream = _repository.watchNoGroup();
        break;
      case ReplaceRuleQueryMode.groupSearch:
        stream = _repository.watchGroupSearch(_groupSearchKey);
        break;
      case ReplaceRuleQueryMode.enabled:
        stream = _repository.watchEnabled();
        break;
      case ReplaceRuleQueryMode.disabled:
        stream = _repository.watchDisabled();
        break;
      case ReplaceRuleQueryMode.all:
        stream = _repository.watchAll();
        break;
    }

    _rulesSubscription = stream.listen((rules) {
      if (!ref.mounted) return;
      state = state.copyWith(rules: rules, isLoading: false);
    });
  }

  /// 更新替换规则
  Future<void> update(ReplaceRule rule) async {
    try {
      await _repository.save(rule);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('update_replace_rule_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 批量更新替换规则
  Future<void> updateBatch(List<ReplaceRule> rules) async {
    try {
      await _repository.saveAll(rules);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('batch_update_replace_rule_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 删除替换规则
  Future<void> delete(ReplaceRule rule) async {
    try {
      await _repository.remove(rule);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('delete_replace_rule_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 批量删除替换规则
  Future<void> deleteBatch(List<ReplaceRule> rules) async {
    try {
      await _repository.removeAll(rules);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('batch_delete_replace_rule_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 置顶单个规则
  Future<void> toTop(ReplaceRule rule) async {
    try {
      await _repository.moveToTop(rule);
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('top_rule_failed_arg', [e]), print: false);
    }
  }

  /// 置顶选中规则
  Future<void> topSelect(List<ReplaceRule> rules) async {
    try {
      await _repository.moveSelectionToTop(rules);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('top_selected_rule_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 置底单个规则
  Future<void> toBottom(ReplaceRule rule) async {
    try {
      await _repository.moveToBottom(rule);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('bottom_rule_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 置底选中规则
  Future<void> bottomSelect(List<ReplaceRule> rules) async {
    try {
      await _repository.moveSelectionToBottom(rules);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('bottom_selected_rule_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 重新排序
  Future<void> upOrder() async {
    try {
      await _repository.normalizeOrder();
    } catch (e) {
      Debug.log(msg: AppI18n.tFormat('reorder_failed_arg', [e]), print: false);
    }
  }

  /// 拖拽排序
  ///
  /// 将规则从 oldIndex 移动到 newIndex，并更新所有规则的 order
  Future<void> reorder(int oldIndex, int newIndex) async {
    try {
      await _repository.reorder(oldIndex, newIndex);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('drag_sort_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 启用选中规则
  Future<void> enableSelection(List<ReplaceRule> rules) async {
    try {
      await _repository.setEnabled(rules, enabled: true);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('enable_selected_rule_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 禁用选中规则
  Future<void> disableSelection(List<ReplaceRule> rules) async {
    try {
      await _repository.setEnabled(rules, enabled: false);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('disable_selected_rule_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 选中规则加入分组（对应原项目 `selectionAddToGroups`）
  ///
  /// 原项目对每条 `copy().addGroup(groups)` 后一次性 update，
  /// 这里同样逐条改内存对象再批量落库。
  Future<void> addToGroups(List<ReplaceRule> rules, String groups) async {
    try {
      for (final rule in rules) {
        rule.addGroup(groups);
      }
      await _repository.saveAll(rules);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('add_group_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 选中规则移出分组（对应原项目 `selectionRemoveFromGroups`）
  Future<void> removeFromGroups(List<ReplaceRule> rules, String groups) async {
    try {
      for (final rule in rules) {
        rule.removeGroup(groups);
      }
      await _repository.saveAll(rules);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('remove_group_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 删除选中规则
  Future<void> delSelection(List<ReplaceRule> rules) async {
    await deleteBatch(rules);
  }

  /// 添加分组
  Future<void> addGroup(String group) async {
    try {
      await _repository.assignGroupToNoGroup(group);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('add_group_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 更新分组
  Future<void> upGroup(String oldGroup, String? newGroup) async {
    try {
      await _repository.renameGroup(oldGroup, newGroup);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('update_group_failed_arg', [e]),
        print: false,
      );
    }
  }

  /// 删除分组
  Future<void> delGroup(String group) async {
    try {
      await _repository.removeGroup(group);
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('delete_group_failed_arg', [e]),
        print: false,
      );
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
      return await _repository.allGroups();
    } catch (e) {
      Debug.log(
        msg: AppI18n.tFormat('get_groups_failed_arg', [e]),
        print: false,
      );
      return [];
    }
  }

  /// 流式获取所有分组（实时监听分组变化）
  Stream<List<String>> flowGroups() {
    return _repository.watchGroups();
  }
}


