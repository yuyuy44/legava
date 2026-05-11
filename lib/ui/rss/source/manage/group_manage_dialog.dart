/// 分组管理对话框 - 对应原项目的 GroupManageDialog.kt
library;

import 'package:flutter/material.dart';

/// 分组管理对话框
class GroupManageDialog extends StatefulWidget {
  const GroupManageDialog({super.key});

  @override
  State<GroupManageDialog> createState() => _GroupManageDialogState();
}

class _GroupManageDialogState extends State<GroupManageDialog> {
  List<String> _groups = [];

  @override
  void initState() {
    super.initState();
    // TODO: 加载分组列表
    _groups = ['默认分组'];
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
            return ListTile(
              title: Text(_groups[index]),
              trailing: IconButton(
                icon: const Icon(Icons.delete),
                onPressed: () {
                  // TODO: 删除分组
                },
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
        ElevatedButton(
          onPressed: () {
            // TODO: 添加分组
          },
          child: const Text('添加'),
        ),
      ],
    );
  }
}
