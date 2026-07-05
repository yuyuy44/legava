import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/helpers/config/theme_config.dart';
import 'package:legado_flutter/utils/color_utils.dart';

/// 章节换源目录列表项 - 对应原 Android 项目的 ChangeChapterTocAdapter
class ChangeChapterTocAdapter extends StatelessWidget {
  final BookChapter chapter;
  final bool isCurrentChapter;
  final VoidCallback? onTap;

  const ChangeChapterTocAdapter({
    super.key,
    required this.chapter,
    required this.isCurrentChapter,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          // 卷名使用特殊背景色（对应原项目 R.color.btn_bg_press）
          color: chapter.isVolume
              ? Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
              : null,
          border: Border(
            bottom: BorderSide(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
              width: 0.5,
            ),
          ),
        ),
        child: Row(
          children: [
            // 左侧：章节标题和标签
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chapter.title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      // 当前章节使用主题色（对应原项目 accentColor）
                      color: isCurrentChapter
                          ? Color(ThemeConfig.getAccentColor())
                          : Theme.of(context).textTheme.bodyMedium?.color,
                      fontWeight: isCurrentChapter
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (chapter.tag != null &&
                      chapter.tag!.isNotEmpty &&
                      !chapter.isVolume)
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

            // 右侧：选中标记（对应原项目 Line 54-55）
            if (isCurrentChapter)
              Icon(
                Icons.check,
                color: ColorUtils.getSecondaryTextColor(
                  Theme.of(context).brightness == Brightness.light,
                ),
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
