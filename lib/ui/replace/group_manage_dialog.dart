/// 分组管理对话框 - 对应原 Android 项目的 GroupManageDialog.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    _groupsSubscription?.cancel();
    super.dispose();
  }

  /// 订阅分组 Stream（实时监听分组变化）
  void _subscribeGroups() {
    _groupsSubscription?.cancel();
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
      title: const Text('分组管理'),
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
          child: const Text('关闭'),
        ),
        ElevatedButton(onPressed: _addGroup, child: const Text('添加分组')),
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
          title: const Text('添加分组'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: '分组名称'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: const Text('确定'),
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
          title: const Text('编辑分组'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: '分组名称'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: const Text('确定'),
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
  // TODO: 原项目 GroupManageDialog.kt 删除分组无确认对话框，需确认是否应删除
  Future<void> _deleteGroup(String group) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('提醒'),
        content: Text('是否确认删除？\n$group'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('否'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('是'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(replaceRuleViewModelProvider.notifier).delGroup(group);
    }
  }
}
