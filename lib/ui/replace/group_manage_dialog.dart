/// 分组管理对话框 - 对应原 Android 项目的 GroupManageDialog.kt
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'replace_rule_view_model.dart';

/// 分组管理对话框
class GroupManageDialog extends ConsumerStatefulWidget {
  const GroupManageDialog({super.key});

  @override
  ConsumerState<GroupManageDialog> createState() => _GroupManageDialogState();
}

class _GroupManageDialogState extends ConsumerState<GroupManageDialog> {
  List<String> _groups = [];
  StreamSubscription<List<String>>? _groupsSubscription;

  @override
  void initState() {
    super.initState();
    _subscribeGroups();
  }

  @override
  void dispose() {
    unawaited(_groupsSubscription?.cancel());
    super.dispose();
  }

  /// 订阅分组 Stream（实时监听分组变化）
  void _subscribeGroups() {
    unawaited(_groupsSubscription?.cancel());
    _groupsSubscription = ref
        .read(replaceRuleViewModelProvider.notifier)
        .flowGroups()
        .listen((groups) {
          if (!mounted) return;
          setState(() {
            _groups = groups;
          });
        });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('group_manage'.getString(context)),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: _groups.length,
          itemBuilder: (context, index) {
            final group = _groups[index];
            return ListTile(
              title: Text(group),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => _editGroup(group),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () => _deleteGroup(group),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('close'.getString(context)),
        ),
        ElevatedButton(
          onPressed: _addGroup,
          child: Text('add_group'.getString(context)),
        ),
      ],
    );
  }

  /// 添加分组
  Future<void> _addGroup() async {
    final controller = TextEditingController();

    try {
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('add_group'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'group_name'.getString(context),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('cancel'.getString(context)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );

      if (result != null && result.isNotEmpty) {
        await ref.read(replaceRuleViewModelProvider.notifier).addGroup(result);
      }
    } finally {
      controller.dispose();
    }
  }

  /// 编辑分组
  Future<void> _editGroup(String oldGroup) async {
    final controller = TextEditingController(text: oldGroup);

    try {
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('group_edit'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'group_name'.getString(context),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('cancel'.getString(context)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );

      if (result != null && result.isNotEmpty && result != oldGroup) {
        await ref
            .read(replaceRuleViewModelProvider.notifier)
            .upGroup(oldGroup, result);
      }
    } finally {
      controller.dispose();
    }
  }

  /// 删除分组
  Future<void> _deleteGroup(String group) async {
    await ref.read(replaceRuleViewModelProvider.notifier).delGroup(group);
  }
}
