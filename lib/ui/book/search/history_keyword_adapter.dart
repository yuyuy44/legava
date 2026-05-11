import 'package:flutter/material.dart';

/// 历史关键词适配器 - 对应原 Android 项目的 HistoryKeyAdapter.kt
///
/// TODO: 需要实现搜索历史关键词列表项
class HistoryKeywordAdapter extends StatelessWidget {
  final String keyword;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const HistoryKeywordAdapter({
    super.key,
    required this.keyword,
    this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history, size: 16),
            const SizedBox(width: 4),
            Text(keyword),
            if (onDelete != null) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onDelete,
                child: const Icon(Icons.close, size: 16),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
