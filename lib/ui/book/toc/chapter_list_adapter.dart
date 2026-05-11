import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';

/// 章节列表项 - 对应原 Android 项目的 item_chapter_list.xml
class ChapterListAdapter extends StatelessWidget {
  final BookChapter chapter;
  final bool isCurrentChapter;
  final bool hasCache;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const ChapterListAdapter({
    super.key,
    required this.chapter,
    required this.isCurrentChapter,
    required this.hasCache,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
              width: 0.5,
            ),
          ),
        ),
        child: Row(
          children: [
            // 左侧：缓存标记
            if (hasCache)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  Icons.download_done,
                  size: 16,
                  color: Theme.of(context).primaryColor,
                ),
              ),

            // 中间：章节标题和标签
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chapter.getDisplayTitle(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: isCurrentChapter
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: isCurrentChapter
                          ? Theme.of(context).primaryColor
                          : null,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (chapter.tag != null && chapter.tag!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        chapter.tag!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),

            // 右侧：VIP/付费标记
            if (chapter.isVip || chapter.isPay)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: chapter.isVip ? Colors.red : Colors.orange,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    chapter.isVip ? 'VIP' : '付费',
                    style: const TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
