/// 文本列表对话框 - 对应原项目的 TextListDialog.kt
///
/// 功能：显示可选择的项目列表
library;

import 'package:flutter/material.dart';

/// 文本列表对话框
class TextListDialog extends StatelessWidget {
  /// 标题
  final String title;

  /// 列表项
  final List<String> items;

  /// 选择回调
  final Function(int)? onItemSelected;

  const TextListDialog({
    super.key,
    required this.title,
    required this.items,
    this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, index) {
            return ListTile(
              title: Text(items[index]),
              onTap: () {
                onItemSelected?.call(index);
                Navigator.of(context).pop();
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
