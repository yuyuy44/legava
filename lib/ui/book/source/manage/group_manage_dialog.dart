import 'package:flutter/material.dart';

/// 分组管理对话框 - 对应原 Android 项目的 GroupManageDialog.kt
///
/// TODO: 需要实现完整的分组管理功能（添加、删除、重命名分组）
class GroupManageDialog extends StatefulWidget {
  final List<String> groups;
  final Function(String) onAddGroup;
  final Function(String) onDeleteGroup;
  final Function(String, String) onRenameGroup;

  const GroupManageDialog({
    super.key,
    required this.groups,
    required this.onAddGroup,
    required this.onDeleteGroup,
    required this.onRenameGroup,
  });

  @override
  State<GroupManageDialog> createState() => _GroupManageDialogState();
}

class _GroupManageDialogState extends State<GroupManageDialog> {
  final _newGroupNameController = TextEditingController();

  @override
  void dispose() {
    _newGroupNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('分组管理'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 添加新分组
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newGroupNameController,
                    decoration: const InputDecoration(
                      labelText: '新分组名称',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () {
                    final name = _newGroupNameController.text.trim();
                    if (name.isNotEmpty) {
                      widget.onAddGroup(name);
                      _newGroupNameController.clear();
                    }
                  },
                ),
              ],
            ),
            const Divider(),
            // 分组列表
            Expanded(
              child: ListView.builder(
                itemCount: widget.groups.length,
                itemBuilder: (context, index) {
                  final group = widget.groups[index];
                  return ListTile(
                    title: Text(group),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () {
                            _showRenameDialog(context, group);
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete),
                          onPressed: () {
                            _showDeleteConfirmDialog(context, group);
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }

  /// 显示重命名对话框
  void _showRenameDialog(BuildContext context, String oldName) {
    final controller = TextEditingController(text: oldName);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('重命名分组'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: '新名称',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final newName = controller.text.trim();
              if (newName.isNotEmpty && newName != oldName) {
                widget.onRenameGroup(oldName, newName);
              }
              Navigator.pop(context);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示删除确认对话框
  void _showDeleteConfirmDialog(BuildContext context, String groupName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除分组'),
        content: Text('确定要删除分组 "$groupName" 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              widget.onDeleteGroup(groupName);
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}
