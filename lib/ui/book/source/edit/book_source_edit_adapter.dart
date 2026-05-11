import 'package:flutter/material.dart';

/// 书源编辑规则项 - 对应原 Android 项目的 BookSourceEditAdapter.kt
///
/// TODO: 需要实现规则编辑列表项（支持不同类型的规则输入）
class BookSourceRuleAdapter extends StatelessWidget {
  final String title;
  final String value;
  final String? hint;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTest;

  const BookSourceRuleAdapter({
    super.key,
    required this.title,
    required this.value,
    this.hint,
    this.maxLines = 1,
    this.onChanged,
    this.onTest,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                if (onTest != null)
                  IconButton(
                    icon: const Icon(Icons.play_arrow, size: 18),
                    onPressed: onTest,
                    tooltip: '测试规则',
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: InputDecoration(
                hintText: hint,
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              controller: TextEditingController(text: value),
              maxLines: maxLines,
              minLines: 1,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}
