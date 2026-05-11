import 'package:flutter/material.dart';

/// 内容编辑对话框 - 对应原 Android 项目的 ContentEditDialog.kt
///
/// TODO: 需要实现章节内容编辑功能
/// 主要用于本地书籍的内容修正
class ContentEditDialog extends StatefulWidget {
  final String chapterTitle;
  final String currentContent;

  const ContentEditDialog({
    super.key,
    required this.chapterTitle,
    required this.currentContent,
  });

  @override
  State<ContentEditDialog> createState() => _ContentEditDialogState();
}

class _ContentEditDialogState extends State<ContentEditDialog> {
  late TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController(text: widget.currentContent);
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('编辑章节: ${widget.chapterTitle}'),
      content: SizedBox(
        width: double.maxFinite,
        child: TextField(
          controller: _contentController,
          maxLines: null,
          expands: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: '编辑章节内容...',
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            // TODO: 保存编辑后的内容
            Navigator.pop(context, _contentController.text);
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}
