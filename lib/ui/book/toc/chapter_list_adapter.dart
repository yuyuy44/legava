import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/data/entities/replace_rule.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';

/// 章节列表项 - 对应原 Android 项目的 item_chapter_list.xml
class ChapterListAdapter extends StatelessWidget {
  final BookChapter chapter;
  final bool isCurrentChapter;
  final bool hasCache;
  final List<ReplaceRule>? titleReplaceRules;
  final bool useReplace;
  /// 预计算的显示标题（对应原项目 ChapterListAdapter.displayTitleMap）
  final String? displayTitle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const ChapterListAdapter({
    super.key,
    required this.chapter,
    required this.isCurrentChapter,
    required this.hasCache,
    this.titleReplaceRules,
    this.useReplace = true,
    this.displayTitle,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isVipLocked = chapter.isVip && !chapter.isPay;
    final showWordCount = AppConfig.instance.tocCountWords &&
        chapter.wordCount != null &&
        chapter.wordCount!.isNotEmpty &&
        !chapter.isVolume;
    final showTag = chapter.tag != null &&
        chapter.tag!.isNotEmpty &&
        !chapter.isVolume;

    // 获取显示标题（对应原项目 ChapterListAdapter.getDisplayTitle）
    // 优先使用预计算的 displayTitle，否则使用 chapter.getDisplayTitle
    final title = displayTitle ??
        chapter.getDisplayTitle(
          replaceRules: titleReplaceRules,
          useReplace: useReplace,
        );

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          // 卷名特殊背景色（对应原项目 item.isVolume 时 setBackgroundColor）
          color: chapter.isVolume
              ? Theme.of(context).colorScheme.surfaceContainerHighest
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
            // 左侧：VIP锁图标（对应原项目 iv_locked，isVip && !isPay）
            if (isVipLocked)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  Icons.lock_outline,
                  size: 16,
                  color: Colors.red,
                ),
              ),

            // 中间：章节标题、字数和标签
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 章节标题（对应原项目 tv_chapter_name）
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: isCurrentChapter
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: isCurrentChapter
                          ? Theme.of(context).primaryColor
                          : null,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  // 字数和标签行（对应原项目 tv_word_count + tv_tag）
                  if (showWordCount || showTag)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          if (showWordCount)
                            Padding(
                              padding: const EdgeInsets.only(right: 18),
                              child: Text(
                                chapter.wordCount!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          if (showTag)
                            Expanded(
                              child: Text(
                                chapter.tag!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // 右侧：缓存/当前章节标记（对应原项目 iv_checked）
            if (isCurrentChapter)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(
                  Icons.check,
                  size: 16,
                  color: Theme.of(context).primaryColor,
                ),
              )
            else if (!hasCache)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(
                  Icons.cloud_outlined,
                  size: 16,
                  color: Theme.of(context).hintColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
