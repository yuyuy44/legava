/// 定时任务管理页 - 对应原项目 ui/autoTask/AutoTaskActivity.kt
///
/// 功能（对齐上游管理页）：
/// - 列表（启用开关、Cron、上次运行信息）
/// - 搜索（名称/注释/脚本）
/// - 滑动多选 → 批量改 Cron / 批量启用 / 批量禁用 / 批量删除
/// - 单项菜单：编辑 / 立即运行 / 清除日志 / 删除
/// - 拖拽重排（非搜索非多选时）
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/models/auto_task/auto_task.dart';
import 'package:legava/models/auto_task/cron_schedule.dart';
import 'package:legava/services/auto_task_runner.dart';
import 'package:legava/utils/app_i18n.dart';
import 'auto_task_edit_page.dart';
import 'auto_task_view_model.dart';

/// 定时任务管理页
class AutoTaskManagePage extends ConsumerStatefulWidget {
  const AutoTaskManagePage({super.key});

  @override
  ConsumerState<AutoTaskManagePage> createState() => _AutoTaskManagePageState();
}

class _AutoTaskManagePageState extends ConsumerState<AutoTaskManagePage> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(autoTaskManageProvider.notifier).load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(autoTaskManageProvider);
    final notifier = ref.read(autoTaskManageProvider.notifier);
    final visible = state.visibleTasks;

    return Scaffold(
      appBar: state.isMultiSelectMode
          ? _buildSelectionAppBar(state, notifier)
          : _buildNormalAppBar(state, notifier),
      body: Column(
        children: [
          // 搜索框（对应上游 SearchView）
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 20),
                hintText: AppI18n.t('search'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: notifier.setSearchKey,
            ),
          ),
          Expanded(
            child: state.tasks.isEmpty
                ? _buildEmpty()
                : visible.isEmpty
                ? Center(child: Text(AppI18n.t('settings_search_empty')))
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    itemCount: visible.length,
                    onReorderItem: (oldIndex, newIndex) {
                      // 拖拽重排（对应上游 reorder）
                      final ids = visible.map((t) => t.id).toList();
                      if (state.searchKey.trim().isNotEmpty) return;
                      final moved = ids.removeAt(oldIndex);
                      ids.insert(newIndex, moved);
                      unawaited(notifier.reorder(ids));
                    },
                    itemBuilder: (context, index) {
                      final task = visible[index];
                      return _buildTaskItem(task, state, notifier);
                    },
                  ),
          ),
        ],
      ),
      // 多选操作栏（对应上游 SelectActionBar）
      bottomNavigationBar: state.isMultiSelectMode && state.selectedIds.isNotEmpty
          ? _buildSelectActionBar(state, notifier)
          : null,
      floatingActionButton: state.isMultiSelectMode
          ? null
          : FloatingActionButton(
              tooltip: AppI18n.t('add'),
              onPressed: () => unawaited(_openEditor(null)),
              child: const Icon(Icons.add),
            ),
    );
  }

  AppBar _buildNormalAppBar(
    AutoTaskManageState state,
    AutoTaskManageViewModel notifier,
  ) {
    return AppBar(
      title: Text(AppI18n.t('auto_task_manage')),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: AppI18n.t('refresh'),
          onPressed: () => unawaited(notifier.load()),
        ),
      ],
    );
  }

  /// 多选模式 AppBar（对应上游 selectActionBar 配套标题栏）
  AppBar _buildSelectionAppBar(
    AutoTaskManageState state,
    AutoTaskManageViewModel notifier,
  ) {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close),
        onPressed: notifier.exitMultiSelect,
      ),
      title: Text(AppI18n.tFormat('selected_count_arg', [state.selectedIds.length])),
      actions: [
        IconButton(
          icon: Icon(
            state.isAllVisibleSelected
                ? Icons.deselect
                : Icons.select_all,
          ),
          tooltip: AppI18n.t('select_all'),
          onPressed: notifier.toggleSelectAllVisible,
        ),
      ],
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.timer_off, size: 48, color: Colors.grey),
          const SizedBox(height: 12),
          Text(AppI18n.t('auto_task_empty')),
          const SizedBox(height: 4),
          Text(
            AppI18n.t('auto_task_empty_hint'),
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTaskItem(
    AutoTaskRule task,
    AutoTaskManageState state,
    AutoTaskManageViewModel notifier,
  ) {
    final selected = state.selectedIds.contains(task.id);
    return ListTile(
      key: ValueKey(task.id),
      leading: state.isMultiSelectMode
          ? Checkbox(
              value: selected,
              onChanged: (_) => notifier.toggleSelect(task.id),
            )
          : Switch(
              value: task.enable,
              onChanged: (value) =>
                  unawaited(notifier.setEnabled(task, value)),
            ),
      title: Text(
        task.name.isEmpty ? task.id : task.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        _subtitleText(task),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: state.isMultiSelectMode
          ? null
          : PopupMenuButton<String>(
              tooltip: AppI18n.t('more_options'),
              onSelected: (value) =>
                  unawaited(_handleItemMenu(value, task, notifier)),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'edit',
                  child: Text(AppI18n.t('edit')),
                ),
                PopupMenuItem(
                  value: 'run',
                  child: Text(AppI18n.t('auto_task_run_now')),
                ),
                PopupMenuItem(
                  value: 'clear_log',
                  child: Text(AppI18n.t('auto_task_clear_log')),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(AppI18n.t('delete')),
                ),
              ],
            ),
      onTap: () {
        if (state.isMultiSelectMode) {
          notifier.toggleSelect(task.id);
        } else {
          unawaited(_openEditor(task));
        }
      },
      onLongPress: () {
        if (!state.isMultiSelectMode) notifier.enterMultiSelect(task.id);
      },
    );
  }

  String _subtitleText(AutoTaskRule task) {
    final buffer = StringBuffer(task.cron ?? AutoTask.defaultCron);
    if (task.lastRunAt > 0) {
      buffer.write(' · ');
      buffer.write(AppI18n.t('auto_task_last_run'));
      buffer.write(' ');
      buffer.write(_formatTime(task.lastRunAt));
      if (task.lastError != null && task.lastError!.isNotEmpty) {
        buffer.write(' · ${AppI18n.t('error')}');
      } else if (task.lastResult != null && task.lastResult!.isNotEmpty) {
        buffer.write(' · ${task.lastResult}');
      }
    } else {
      buffer.write(' · ${AppI18n.t('auto_task_never_run')}');
    }
    return buffer.toString();
  }

  String _formatTime(int epochMs) {
    final time = DateTime.fromMillisecondsSinceEpoch(epochMs);
    return '${time.year}-${_pad2(time.month)}-${_pad2(time.day)} '
        '${_pad2(time.hour)}:${_pad2(time.minute)}';
  }

  /// 多选操作栏（对应上游 SelectActionBar：批量 Cron/启用/禁用/导出/删除）
  Widget _buildSelectActionBar(
    AutoTaskManageState state,
    AutoTaskManageViewModel notifier,
  ) {
    return BottomAppBar(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _actionButton(
            icon: Icons.schedule,
            label: AppI18n.t('auto_task_batch_cron'),
            onPressed: () => unawaited(_showBatchCronDialog(notifier)),
          ),
          _actionButton(
            icon: Icons.play_arrow,
            label: AppI18n.t('enable_selection'),
            onPressed: () async {
              await notifier.updateSelectionEnabled(true);
            },
          ),
          _actionButton(
            icon: Icons.pause,
            label: AppI18n.t('disable_selection'),
            onPressed: () async {
              await notifier.updateSelectionEnabled(false);
            },
          ),
          _actionButton(
            icon: Icons.delete,
            label: AppI18n.t('delete'),
            onPressed: () async {
              final ok = await _confirm(
                AppI18n.t('auto_task_delete_selection_confirm'),
              );
              if (ok) await notifier.deleteSelection();
            },
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(fontSize: 11),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleItemMenu(
    String value,
    AutoTaskRule task,
    AutoTaskManageViewModel notifier,
  ) async {
    switch (value) {
      case 'edit':
        await _openEditor(task);
      case 'run':
        await _runNow(task);
      case 'clear_log':
        await notifier.clearRunLog(task.id);
      case 'delete':
        final ok = await _confirm(AppI18n.t('auto_task_delete_confirm'));
        if (ok) await notifier.deleteOne(task.id);
    }
  }

  /// 立即运行（对应上游调试页的运行入口）
  Future<void> _runNow(AutoTaskRule task) async {
    final result = await AutoTaskRunner.runTask(task);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(task.name.isEmpty ? task.id : task.name),
        content: SingleChildScrollView(
          child: Text(result.log.isEmpty ? (result.error ?? '') : result.log),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppI18n.t('ok')),
          ),
        ],
      ),
    );
    if (mounted) {
      await ref.read(autoTaskManageProvider.notifier).load();
    }
  }

  Future<void> _openEditor(AutoTaskRule? task) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AutoTaskEditPage(task: task),
      ),
    );
    if (mounted) {
      await ref.read(autoTaskManageProvider.notifier).load();
    }
  }

  /// 批量改 Cron 对话框（对应上游 showBatchCronDialog）
  Future<void> _showBatchCronDialog(
    AutoTaskManageViewModel notifier,
  ) async {
    final controller = TextEditingController(text: AutoTask.defaultCron);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppI18n.t('auto_task_batch_cron')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: AppI18n.t('auto_task_cron_hint'),
            errorText: _cronError(controller.text),
          ),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () {
              if (_cronError(controller.text) != null) return;
              Navigator.pop(dialogContext, true);
            },
            child: Text(AppI18n.t('ok')),
          ),
        ],
      ),
    );
    final cron = controller.text.trim();
    controller.dispose();
    if (confirmed != true) return;
    await notifier.updateSelectionCron(cron);
  }

  String? _cronError(String cron) {
    final trimmed = cron.trim();
    if (trimmed.isEmpty) return AppI18n.t('auto_task_cron_empty');
    if (CronSchedule.parse(trimmed) == null) {
      return AppI18n.t('auto_task_cron_invalid');
    }
    return null;
  }

  Future<bool> _confirm(String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppI18n.t('ok')),
          ),
        ],
      ),
    );
    return result == true;
  }
}

/// 两位补零
String _pad2(int value) => value.toString().padLeft(2, '0');
