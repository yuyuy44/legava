import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/search_book.dart';

/// 换源列表项 - 对应原 Android 项目的 item_change_source.xml
class ChangeSourceAdapter extends StatelessWidget {
  final SearchBook searchBook;
  final bool isChecked;
  final int bookScore;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onViewSource;
  final VoidCallback? onEditSource;
  final VoidCallback? onTopSource;
  final VoidCallback? onBottomSource;
  final Function(int score)? onSetScore;

  const ChangeSourceAdapter({
    super.key,
    required this.searchBook,
    required this.isChecked,
    required this.bookScore,
    this.onTap,
    this.onLongPress,
    this.onViewSource,
    this.onEditSource,
    this.onTopSource,
    this.onBottomSource,
    this.onSetScore,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            // 左侧：书源名称和评分图标
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // 书源名称
                      Expanded(
                        child: Text(
                          searchBook.originName,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // 评分图标（好评/差评）
                      if (bookScore > 0)
                        Icon(Icons.thumb_up, color: Colors.red, size: 16)
                      else if (bookScore < 0)
                        Icon(
                          Icons.thumb_down,
                          color: Colors.blue.shade100,
                          size: 16,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // 作者
                  Text(
                    searchBook.author,
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  // 最新章节
                  Text(
                    searchBook.getDisplayLastChapterTitle(),
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  // 响应时间和字数
                  Row(
                    children: [
                      Text(
                        '响应时间: ${searchBook.respondTime}ms',
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(fontSize: 11),
                      ),
                      const SizedBox(width: 16),
                      if (searchBook.chapterWordCountText != null &&
                          searchBook.chapterWordCountText!.isNotEmpty)
                        Text(
                          searchBook.chapterWordCountText!,
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(fontSize: 11),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // 右侧：选中标记和操作按钮
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 选中标记
                if (isChecked)
                  Icon(
                    Icons.check_circle,
                    color: Theme.of(context).primaryColor,
                    size: 24,
                  ),
                const SizedBox(height: 8),
                // 操作按钮
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 20),
                  onSelected: (value) {
                    switch (value) {
                      case 'view':
                        onViewSource?.call();
                        break;
                      case 'edit':
                        onEditSource?.call();
                        break;
                      case 'top':
                        onTopSource?.call();
                        break;
                      case 'bottom':
                        onBottomSource?.call();
                        break;
                      case 'good':
                        onSetScore?.call(1);
                        break;
                      case 'bad':
                        onSetScore?.call(-1);
                        break;
                      case 'neutral':
                        onSetScore?.call(0);
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem<String>(
                      value: 'view',
                      child: Text('查看书源'),
                    ),
                    const PopupMenuItem<String>(
                      value: 'edit',
                      child: Text('编辑书源'),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem<String>(
                      value: 'top',
                      child: Text('置顶'),
                    ),
                    const PopupMenuItem<String>(
                      value: 'bottom',
                      child: Text('置底'),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem<String>(
                      value: 'good',
                      child: Text('好评'),
                    ),
                    const PopupMenuItem<String>(
                      value: 'bad',
                      child: Text('差评'),
                    ),
                    if (bookScore != 0)
                      const PopupMenuItem<String>(
                        value: 'neutral',
                        child: Text('取消评分'),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
