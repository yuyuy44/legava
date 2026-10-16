/// 定时任务管理视图模型 - 对应原项目 ui/autoTask/AutoTaskActivity 的 VM 部分
///
/// 手写 Riverpod 而非代码生成：本项目跑 build_runner 代价较高，
/// 而这里没有需要生成的样板（与 highlight_rule_view_model 同模式）。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/models/auto_task/auto_task.dart';

/// 定时任务管理状态
class AutoTaskManageState {
  /// 全部任务（按 customOrder 升序）
  final List<AutoTaskRule> tasks;

  /// 搜索关键字（对应上游 searchView.query）
  final String searchKey;

  /// 多选选中的任务 ID
  final Set<String> selectedIds;

  /// 是否多选模式
  final bool isMultiSelectMode;

  const AutoTaskManageState({
    this.tasks = const [],
    this.searchKey = '',
    this.selectedIds = const {},
    this.isMultiSelectMode = false,
  });

  AutoTaskManageState copyWith({
    List<AutoTaskRule>? tasks,
    String? searchKey,
    Set<String>? selectedIds,
    bool? isMultiSelectMode,
  }) {
    return AutoTaskManageState(
      tasks: tasks ?? this.tasks,
      searchKey: searchKey ?? this.searchKey,
      selectedIds: selectedIds ?? this.selectedIds,
      isMultiSelectMode: isMultiSelectMode ?? this.isMultiSelectMode,
    );
  }

  /// 搜索过滤后的任务（名称/注释/脚本，对应上游 updateTaskList）
  List<AutoTaskRule> get visibleTasks {
    final key = searchKey.trim().toLowerCase();
    if (key.isEmpty) return tasks;
    return tasks.where((task) {
      return task.name.toLowerCase().contains(key) ||
          (task.comment ?? '').toLowerCase().contains(key) ||
          task.script.toLowerCase().contains(key);
    }).toList();
  }

  /// 可见任务是否全部已选中
  bool get isAllVisibleSelected {
    final visible = visibleTasks;
    if (visible.isEmpty) return false;
    return visible.every((t) => selectedIds.contains(t.id));
  }
}

/// 定时任务管理 Provider
final autoTaskManageProvider =
    NotifierProvider<AutoTaskManageViewModel, AutoTaskManageState>(
  AutoTaskManageViewModel.new,
);

class AutoTaskManageViewModel extends Notifier<AutoTaskManageState> {
  @override
  AutoTaskManageState build() => const AutoTaskManageState();

  /// 加载全部任务
  Future<void> load() async {
    final tasks = await AutoTask.all();
    state = state.copyWith(tasks: tasks);
  }

  /// 设置搜索关键字
  void setSearchKey(String key) {
    state = state.copyWith(searchKey: key);
  }

  // ==================== 多选 ====================

  /// 进入多选模式并选中首个（对应上游 selectActionBar 交互）
  void enterMultiSelect(String id) {
    state = state.copyWith(
      isMultiSelectMode: true,
      selectedIds: {id},
    );
  }

  /// 切换选中
  void toggleSelect(String id) {
    final selected = Set<String>.of(state.selectedIds);
    if (!selected.add(id)) selected.remove(id);
    state = state.copyWith(selectedIds: selected);
  }

  /// 全选/取消全选可见任务
  void toggleSelectAllVisible() {
    final visible = state.visibleTasks;
    final selected = Set<String>.of(state.selectedIds);
    if (state.isAllVisibleSelected) {
      selected.removeAll(visible.map((t) => t.id));
    } else {
      selected.addAll(visible.map((t) => t.id));
    }
    state = state.copyWith(selectedIds: selected);
  }

  /// 退出多选
  void exitMultiSelect() {
    state = state.copyWith(isMultiSelectMode: false, selectedIds: const {});
  }

  // ==================== 写操作 ====================

  /// 保存（新增或更新，对应上游 upsert）
  Future<AutoTaskRule> save(AutoTaskRule rule) async {
    final saved = await AutoTask.upsert(rule);
    await load();
    return saved;
  }

  /// 删除单个
  Future<void> deleteOne(String id) async {
    await AutoTask.delete([id]);
    final selected = Set<String>.of(state.selectedIds)..remove(id);
    state = state.copyWith(selectedIds: selected);
    await load();
  }

  /// 批量删除（对应上游 deleteSelection）
  Future<void> deleteSelection() async {
    final ids = state.selectedIds.toList();
    if (ids.isEmpty) return;
    await AutoTask.delete(ids);
    exitMultiSelect();
    await load();
  }

  /// 批量启用/禁用（对应上游 updateSelectionEnabled）
  Future<int> updateSelectionEnabled(bool enabled) async {
    final ids = state.selectedIds.toList();
    final changed = await AutoTask.updateEnabled(ids, enabled);
    await load();
    return changed;
  }

  /// 批量更新 Cron（对应上游 AutoTask.updateCron）
  Future<int> updateSelectionCron(String cron) async {
    final ids = state.selectedIds.toList();
    final changed = await AutoTask.updateCron(ids, cron);
    await load();
    return changed;
  }

  /// 清除单个任务运行日志（对应上游 clearRunLog）
  Future<void> clearRunLog(String id) async {
    await AutoTask.clearRunLog(id);
    await load();
  }

  /// 重排（对应上游 reorder）
  Future<void> reorder(List<String> orderedIds) async {
    await AutoTask.reorder(orderedIds);
    await load();
  }

  /// 切换启用态（列表开关）
  Future<void> setEnabled(AutoTaskRule rule, bool enabled) async {
    await AutoTask.updateEnabled([rule.id], enabled);
    await load();
  }
}
