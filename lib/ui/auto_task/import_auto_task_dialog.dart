/// 定时任务导入对话框 - 对应原项目 ui/autoTask/ImportAutoTaskDialog.kt
///
/// 支持来源：JSON 对象/数组、URL、URI（文件）、分享口令（口令解析后走 URL）。
/// 预览列表带状态（新增/待更新/已存在）、勾选、单条 JSON 编辑。
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/ui/widget/dialog/code_dialog.dart';
import 'package:legava/utils/app_i18n.dart';

import 'import_auto_task_view_model.dart';

/// 定时任务导入对话框
class ImportAutoTaskDialog extends ConsumerStatefulWidget {
  /// 待导入的文本（JSON / URL / URI / 口令）
  final String source;

  const ImportAutoTaskDialog({super.key, required this.source});

  @override
  ConsumerState<ImportAutoTaskDialog> createState() =>
      _ImportAutoTaskDialogState();
}

class _ImportAutoTaskDialogState extends ConsumerState<ImportAutoTaskDialog> {
  @override
  void initState() {
    super.initState();
    unawaited(
      ref.read(importAutoTaskProvider.notifier).importSource(widget.source),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(importAutoTaskProvider);
    final notifier = ref.read(importAutoTaskProvider.notifier);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: Theme.of(context).primaryColor,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      AppI18n.t('import_auto_task'),
                      style: TextStyle(
                        color: Theme.of(context).appBarTheme.foregroundColor,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context, false),
                    child: Text(
                      AppI18n.t('cancel'),
                      style: TextStyle(
                        color: Theme.of(context).appBarTheme.foregroundColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: state.selectCount == 0 || state.isLoading
                        ? null
                        : () => unawaited(_importSelected()),
                    child: Text(
                      AppI18n.t('ok'),
                      style: TextStyle(
                        color: Theme.of(context).appBarTheme.foregroundColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 内容
            Flexible(child: _buildBody(state, notifier)),
            // 底部全选栏
            if (state.allTasks.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.isSelectAll
                            ? AppI18n.t('select_cancel_count')
                            : AppI18n.t('select_all_count'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: notifier.toggleSelectAll,
                      child: Text(
                        state.isSelectAll
                            ? AppI18n.t('cancel')
                            : AppI18n.t('select_all'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    ImportAutoTaskState state,
    ImportAutoTaskViewModel notifier,
  ) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            I18nFmt.importFailedFormat(state.error),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (state.allTasks.isEmpty) {
      return EmptyView(text: AppI18n.t('wrong_format'));
    }
    return ListView.builder(
      itemCount: state.allTasks.length,
      itemBuilder: (context, index) {
        final task = state.allTasks[index];
        final local = index < state.localTasks.length
            ? state.localTasks[index]
            : null;
        final selected =
            index < state.selectStatus.length && state.selectStatus[index];
        return ListTile(
          leading: Checkbox(
            value: selected,
            onChanged: (_) => notifier.toggleSelect(index),
          ),
          title: Text(task.name.isEmpty ? task.id : task.name),
          subtitle: Text(_statusText(local, task)),
          trailing: IconButton(
            icon: const Icon(Icons.code),
            tooltip: AppI18n.t('edit'),
            onPressed: () => unawaited(_editTask(index, task)),
          ),
          onTap: () => notifier.toggleSelect(index),
        );
      },
    );
  }

  String _statusText(AutoTaskRule? local, AutoTaskRule task) {
    if (local == null) return AppI18n.t('import_status_new');
    if (!ImportAutoTaskViewModel.isSameForImport(task, local)) {
      return AppI18n.t('import_status_update');
    }
    return AppI18n.t('import_status_exist');
  }

  Future<void> _editTask(int index, AutoTaskRule task) async {
    final code = jsonEncode(task.toJson());
    final result = await showDialog<String>(
      context: context,
      builder: (_) => CodeDialog(code: code, disableEdit: false),
    );
    if (result == null) return;
    try {
      final decoded = jsonDecode(result);
      if (decoded is! Map) return;
      final edited = AutoTaskRule.fromJson(Map<String, dynamic>.from(decoded));
      ref.read(importAutoTaskProvider.notifier).updateTaskAt(index, edited);
    } catch (_) {
      // 编辑结果非法时忽略（对应上游 getOrNull）
    }
  }

  Future<void> _importSelected() async {
    await ref.read(importAutoTaskProvider.notifier).importSelected();
    if (!mounted) return;
    Navigator.pop(context, true);
  }
}
