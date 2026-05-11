import 'package:flutter/material.dart';

/// 生效替换规则对话框 - 对应原 Android 项目的 EffectiveReplacesDialog.kt
///
/// TODO: 需要显示当前章节应用的替换规则列表
class EffectiveReplacesDialog extends StatelessWidget {
  final String chapterTitle;

  const EffectiveReplacesDialog({super.key, required this.chapterTitle});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('生效的替换规则 - $chapterTitle'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: const [
            // TODO: 显示实际应用的替换规则列表
            ListTile(
              leading: Icon(Icons.rule),
              title: Text('替换规则功能待实现'),
              subtitle: Text('需要集成 ReplaceRule 模块'),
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
}
