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
    final theme = Theme.of(context);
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
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: isCurrentChapter
                    ? FontWeight.bold
                    : FontWeight.normal,
                color: isCurrentChapter
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            // 搜索结果文本
            _buildResultText(context, theme),
          ],
        ),
      ),
    );
  }

  /// 构建结果文本（带高亮）
  Widget _buildResultText(BuildContext context, ThemeData theme) {
    if (result.query.isEmpty) {
      return Text(
        result.resultText,
        style: theme.textTheme.bodyMedium,
      );
    }

    // 实现文本高亮（对应原项目 SearchResult.getHtmlCompat Line 20-56）
    //
    // 不能用 resultText.indexOf(query)：正则模式下 query 是模式串
    // （如 `第\d+章`），在结果文本里永远找不到，会导致整条结果不高亮。
    // ViewModel 已经算好了命中起点 queryIndexInResult 与命中长度
    // matchLength，直接按这两个值切分。
    final parts = highlightParts(result);
    if (parts == null) {
      return Text(
        result.resultText,
        style: theme.textTheme.bodyMedium,
      );
    }
    final leftString = parts.left;
    final rightString = parts.right;
    final matchedText = parts.matched;

    // 获取主题色
    final accentColor = theme.colorScheme.primary;
    final textColor = theme.colorScheme.onSurface;

    // 使用 RichText 实现高亮效果
    return RichText(
      text: TextSpan(
        style: theme.textTheme.bodyMedium?.copyWith(color: textColor),
        children: [
          // 左侧文本
          if (leftString.isNotEmpty) TextSpan(text: leftString),
          // 关键词（高亮显示）：用真实命中文本，正则模式下才是 `第12章`
          TextSpan(
            text: matchedText,
            style: TextStyle(color: accentColor, fontWeight: FontWeight.bold),
          ),
          // 右侧文本
          if (rightString.isNotEmpty) TextSpan(text: rightString),
        ],
      ),
    );
  }
}
