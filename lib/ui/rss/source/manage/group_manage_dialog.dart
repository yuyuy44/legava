/// 分组管理对话框 - 对应原项目的 GroupManageDialog.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/ui/rss/source/manage/rss_source_view_model.dart';

/// 分组管理对话框
class GroupManageDialog extends ConsumerStatefulWidget {
  const GroupManageDialog({super.key});

  @override
  ConsumerState<GroupManageDialog> createState() => _GroupManageDialogState();
}

class _GroupManageDialogState extends ConsumerState<GroupManageDialog> {
  List<String> _groups = [];

  @override
  void initState() {
    super.initState();
    _loadGroups();
  }

  /// 加载分组列表（对应原项目 Line 64-70）
  Future<void> _loadGroups() async {
    final groups = await ref
        .read(rssSourceViewModelProvider.notifier)
        .getGroups();
    if (mounted) {
      setState(() {
        _groups = groups;
      });
    }
  }

  /// 添加分组（对应原项目 Line 80-95）
  void _addGroup() {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('添加分组'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: '分组名称'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              final groupName = controller.text.trim();
              if (groupName.isNotEmpty) {
                // 提前捕获 navigator
                final navigator = Navigator.of(context);
                await ref
                    .read(rssSourceViewModelProvider.notifier)
                    .addGroup(groupName);
                if (mounted) {
                  navigator.pop();
                  _loadGroups(); // 重新加载分组列表
                }
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 编辑分组（对应原项目 Line 98-110）
  void _editGroup(String oldGroupName) {
    final controller = TextEditingController(text: oldGroupName);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('编辑分组'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: '分组名称'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newGroupName = controller.text.trim();
              if (newGroupName.isNotEmpty && newGroupName != oldGroupName) {
                // 提前捕获 navigator
                final navigator = Navigator.of(context);
                await ref
                    .read(rssSourceViewModelProvider.notifier)
                    .upGroup(oldGroupName, newGroupName);
                if (mounted) {
                  navigator.pop();
                  _loadGroups(); // 重新加载分组列表
                }
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 删除分组（对应原项目 Line 139-143）
  void _delGroup(String groupName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除分组 "$groupName" 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              // 提前捕获 navigator
              final navigator = Navigator.of(context);
              await ref
                  .read(rssSourceViewModelProvider.notifier)
                  .delGroup(groupName);
              if (mounted) {
                navigator.pop();
                _loadGroups(); // 重新加载分组列表
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('删除', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('分组管理'),
      content: SizedBox(
        width: double.maxFinite,
        child: _groups.isEmpty
            ? const Center(child: Text('暂无分组'))
            : ListView.builder(
                shrinkWrap: true,
                itemCount: _groups.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    title: Text(_groups[index]),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () => _editGroup(_groups[index]),
                          tooltip: '编辑',
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete),
                          onPressed: () => _delGroup(_groups[index]),
                          tooltip: '删除',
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
        ElevatedButton(onPressed: _addGroup, child: const Text('添加')),
      ],
    );
  }
}
