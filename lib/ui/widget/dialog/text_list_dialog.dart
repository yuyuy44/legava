/// 文本列表对话框 - 对应原项目的 TextListDialog.kt (80行)
///
/// 功能：显示文本列表（dialog_recycler_view 布局）
/// 原项目 TextAdapter 仅有展示功能，registerListener 为空（无点击回调）
library;

import 'package:flutter/material.dart';

/// 文本列表对话框
class TextListDialog extends StatelessWidget {
  /// 标题
  final String title;

  /// 列表项
  final List<String> items;

  const TextListDialog({
    super.key,
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 TextListDialog.kt Line 33: setLayout(0.9f, 0.9f)
    final screen = MediaQuery.of(context).size;
    return Dialog(
      child: SizedBox(
        width: screen.width * 0.9,
        height: screen.height * 0.9,
        child: Column(
          children: [
            // Toolbar（对齐原项目 dialog_recycler_view.xml Line 9-15）
            Container(
              padding: const EdgeInsets.all(16),
              color: Theme.of(context).primaryColor,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: Theme.of(context).appBarTheme.foregroundColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // RecyclerView（对齐原项目 dialog_recycler_view.xml Line 22-27）
            // TextAdapter.registerListener 为空，仅展示文本（无点击回调）
            Expanded(
              child: ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  // 对齐原项目 ItemLogBinding: textView 展示文本，支持选择
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: SelectableText(items[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
