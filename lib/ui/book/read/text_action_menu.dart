import 'package:flutter/material.dart';

/// 文本操作菜单 - 对应原 Android 项目的 TextActionMenu.kt
///
/// TODO: 需要实现文本选择后的操作菜单
/// 包括：复制、书签、笔记、分享等功能
class TextActionMenu extends StatelessWidget {
  final String selectedText;
  final VoidCallback? onCopy;
  final VoidCallback? onBookmark;
  final VoidCallback? onNote;
  final VoidCallback? onShare;

  const TextActionMenu({
    super.key,
    required this.selectedText,
    this.onCopy,
    this.onBookmark,
    this.onNote,
    this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
            icon: const Icon(Icons.copy),
            onPressed: onCopy,
            tooltip: '复制',
          ),
          IconButton(
            icon: const Icon(Icons.bookmark_add),
            onPressed: onBookmark,
            tooltip: '添加书签',
          ),
          IconButton(
            icon: const Icon(Icons.note_add),
            onPressed: onNote,
            tooltip: '添加笔记',
          ),
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: onShare,
            tooltip: '分享',
          ),
        ],
      ),
    );
  }
}
