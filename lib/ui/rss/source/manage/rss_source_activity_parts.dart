part of 'rss_source_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。
// 原 RssSourceActivity 中的内联 showDialog/AlertDialog 块，抽成同一 library 的
// 顶层私有函数 (part of)，减少母文件行数。
// 约定：统一命名参数；跨 await 的 context 改用 state.context / state.mounted 以规避
// use_build_context_synchronously；TextEditingController 在 finally 中 dispose。

/// 添加分组对话框（对应原项目 selectionAddToGroups，case 'add_group'）
Future<void> _showAddGroupDialogImpl({
  required _RssSourceActivityState state,
  required List<RssSource> selectedSources,
}) async {
  final controller = TextEditingController();
  try {
    final navigator = Navigator.of(state.context);
    final messenger = ScaffoldMessenger.of(state.context);
    await showDialog<void>(
      context: state.context,
      builder: (context) => AlertDialog(
        title: Text(AppI18n.t('add_group')),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: AppI18n.t('group_name')),
        ),
        actions: [
          TextButton(
            onPressed: () => navigator.pop(),
            child: Text(AppI18n.t('cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              final group = controller.text.trim();
              if (group.isNotEmpty) {
                navigator.pop();
                await state.ref
                    .read(rssSourceViewModelProvider.notifier)
                    .selectionAddToGroups(selectedSources, group);
                if (!state.mounted) return;
                state._listenSourcesStream();
                messenger.showSnackBar(
                  SnackBar(content: Text(AppI18n.t('tip_added_to_group'))),
                );
              }
            },
            child: Text(AppI18n.t('confirm')),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// 移除分组对话框（对应原项目 selectionRemoveFromGroups，case 'remove_group'）
Future<void> _showRemoveGroupDialogImpl({
  required _RssSourceActivityState state,
  required List<RssSource> selectedSources,
}) async {
  final controller = TextEditingController();
  try {
    final navigator = Navigator.of(state.context);
    final messenger = ScaffoldMessenger.of(state.context);
    await showDialog<void>(
      context: state.context,
      builder: (context) => AlertDialog(
        title: Text(AppI18n.t('remove_group')),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: AppI18n.t('group_name')),
        ),
        actions: [
          TextButton(
            onPressed: () => navigator.pop(),
            child: Text(AppI18n.t('cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              final group = controller.text.trim();
              if (group.isNotEmpty) {
                navigator.pop();
                await state.ref
                    .read(rssSourceViewModelProvider.notifier)
                    .selectionRemoveFromGroups(selectedSources, group);
                if (!state.mounted) return;
                state._listenSourcesStream();
                messenger.showSnackBar(
                  SnackBar(content: Text(AppI18n.t('tip_removed_from_group'))),
                );
              }
            },
            child: Text(AppI18n.t('confirm')),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// 显示删除确认对话框（对应原项目 delSourceDialog，批量删除选中）
Future<bool> _showDeleteConfirmDialogImpl({required BuildContext context}) async {
  return (await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('draw'.getString(context)),
          content: Text('sure_del'.getString(context)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('no'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text('yes'.getString(context)),
            ),
          ],
        ),
      )) ??
      false;
}

/// 确认删除单个源（对应原项目 del(source)，带 sourceName 提示）
Future<bool> _confirmDeleteImpl({
  required BuildContext context,
  required RssSource source,
}) async {
  return (await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('draw'.getString(context)),
          content: Text(
            '${'sure_del'.getString(context)}\n${source.sourceName}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('no'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text('yes'.getString(context)),
            ),
          ],
        ),
      )) ??
      false;
}
