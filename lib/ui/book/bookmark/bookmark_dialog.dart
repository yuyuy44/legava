import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/bookmark.dart';

/// 书签编辑对话框 - 对应原 Android 项目的 BookmarkDialog
class BookmarkDialog extends StatefulWidget {
  final Bookmark bookmark;
  final int position;
  final VoidCallback onDelete;
  final Function(Bookmark) onUpdate;
  final VoidCallback? onJump;

  const BookmarkDialog({
    super.key,
    required this.bookmark,
    required this.position,
    required this.onDelete,
    required this.onUpdate,
    this.onJump,
  });

  @override
  State<BookmarkDialog> createState() => _BookmarkDialogState();
}

class _BookmarkDialogState extends State<BookmarkDialog> {
  late TextEditingController _bookTextController;
  late TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _bookTextController = TextEditingController(text: widget.bookmark.bookText);
    _contentController = TextEditingController(text: widget.bookmark.content);
  }

  @override
  void dispose() {
    _bookTextController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.bookmark.chapterName),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 原文编辑
            TextField(
              controller: _bookTextController,
              decoration: const InputDecoration(
                labelText: '原文',
                border: OutlineInputBorder(),
              ),
              maxLines: 5,
            ),
            const SizedBox(height: 16),
            // 摘要编辑
            TextField(
              controller: _contentController,
              decoration: const InputDecoration(
                labelText: '摘要',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        // 跳转按钮（对应原项目点击书签跳转到阅读位置）
        if (widget.onJump != null)
          TextButton(
            onPressed: widget.onJump,
            child: const Text('跳转'),
          ),
        // 删除按钮（仅在编辑模式下显示）
        if (widget.position >= 0)
          TextButton(
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('确认删除'),
                  content: const Text('确定要删除这个书签吗？'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('取消'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context); // 关闭确认对话框
                        widget.onDelete(); // 调用删除回调
                      },
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                      child: const Text('删除'),
                    ),
                  ],
                ),
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            // 更新书签
            final updatedBookmark = widget.bookmark.copyWith(
              bookText: _bookTextController.text,
              content: _contentController.text,
            );
            widget.onUpdate(updatedBookmark);
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}
