import 'dart:async';
import 'package:flutter/material.dart';
import 'package:legado_flutter/data/app_database.dart';

/// 分组管理对话框 - 对应原 Android 项目的 GroupManageDialog.kt
///
/// 通过 flowGroups() 实时监听分组变化自动刷新列表（对应原项目 Line 57-63: initData）
class GroupManageDialog extends StatefulWidget {
  /// 初始分组列表（用于首次显示，后续通过 flowGroups() 实时更新）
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

  /// 内部分组列表（通过 flowGroups() 实时更新）
  List<String> _groups = [];

  /// 分组数据流订阅（对应原项目 lifecycleScope.launch { flowGroups().collect }）
  StreamSubscription<List<String>>? _groupsSubscription;

  @override
  void initState() {
    super.initState();
    // 使用传入的初始分组列表（对应原项目 adapter 初始数据）
    _groups = List.from(widget.groups);
    // 启动 flowGroups() 实时监听（对应原项目 Line 57-63: initData）
    _subscribeToGroups();
  }

  @override
  void dispose() {
    _newGroupNameController.dispose();
    _groupsSubscription?.cancel();
    super.dispose();
  }

  /// 订阅分组数据流（对应原项目 Line 57-63: initData）
  ///
  /// 通过 flowGroups() 实时监听分组变化自动刷新列表
  void _subscribeToGroups() {
    _groupsSubscription = appDb.bookSourceDao.flowGroups().listen(
      (groups) {
        if (mounted) {
          setState(() {
            _groups = groups;
          });
        }
      },
      onError: (e) {
        // 监听错误时忽略，保留当前显示的数据
        debugPrint('GroupManageDialog: 监听分组变化失败: $e');
      },
    );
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
            // 分组列表（使用 _groups 实时数据，对应原项目 adapter.setItems(it)）
            Expanded(
              child: ListView.builder(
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
  Future<void> _showRenameDialog(BuildContext context, String oldName) async {
    final controller = TextEditingController(text: oldName);

    try {
      await showDialog(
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
    } finally {
      controller.dispose();
    }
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
