import 'package:flutter/material.dart';
import 'search_result.dart';

/// 搜索结果列表项 - 对应原 Android 项目的 SearchContentAdapter.kt
class SearchContentItem extends StatelessWidget {
  final SearchResult result;
  final bool isCurrentChapter;
  final VoidCallback? onTap;

  const SearchContentItem({
    super.key,
    required this.result,
    required this.isCurrentChapter,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 章节标题
            Text(
              result.chapterTitle,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: isCurrentChapter
                    ? FontWeight.bold
                    : FontWeight.normal,
                color: isCurrentChapter
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            // 搜索结果文本
            _buildResultText(context),
          ],
        ),
      ),
    );
  }

  /// 构建结果文本（带高亮）
  Widget _buildResultText(BuildContext context) {
    if (result.query.isEmpty) {
      return Text(
        result.resultText,
        style: Theme.of(context).textTheme.bodyMedium,
      );
    }

    // 实现文本高亮（对应原项目 SearchResult.getHtmlCompat Line 20-56）
    final queryIndexInSurrounding = result.resultText.indexOf(result.query);

    if (queryIndexInSurrounding == -1) {
      // 如果找不到关键词，直接显示原文本
      return Text(
        result.resultText,
        style: Theme.of(context).textTheme.bodyMedium,
      );
    }

    final leftString = result.resultText.substring(0, queryIndexInSurrounding);
    final rightString = result.resultText.substring(
      queryIndexInSurrounding + result.query.length,
    );

    // 获取主题色
    final accentColor = Theme.of(context).colorScheme.primary;
    final textColor = Theme.of(context).colorScheme.onSurface;

    // 使用 RichText 实现高亮效果
    return RichText(
      text: TextSpan(
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: textColor),
        children: [
          // 左侧文本
          if (leftString.isNotEmpty) TextSpan(text: leftString),
          // 关键词（高亮显示）
          TextSpan(
            text: result.query,
            style: TextStyle(color: accentColor, fontWeight: FontWeight.bold),
          ),
          // 右侧文本
          if (rightString.isNotEmpty) TextSpan(text: rightString),
        ],
      ),
    );
  }
}
