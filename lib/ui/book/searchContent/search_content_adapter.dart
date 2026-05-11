import 'package:flutter/material.dart';
import 'search_result.dart';

/// 搜索结果列表项 - 对应原 Android 项目的 SearchContentAdapter.kt
///
/// TODO: 需要实现搜索结果的文本高亮显示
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

    // TODO: 实现文本高亮（使用 RichText + TextSpan）
    // 原项目使用 getHtmlCompat 方法生成 HTML 格式的高亮文本
    // Flutter 中需要使用 RichText 和 TextSpan 来实现类似效果
    return Text(
      result.resultText,
      style: Theme.of(context).textTheme.bodyMedium,
    );
  }
}
