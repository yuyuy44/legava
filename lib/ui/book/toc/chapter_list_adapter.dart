import 'package:flutter/material.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';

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

  /// 分卷是否已折叠（仅卷名行有效；对应上游卷标题右侧折叠按钮）
  final bool isFolded;

  /// 点击分卷折叠按钮回调（仅卷名行有效）
  final VoidCallback? onToggleFold;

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
    this.isFolded = false,
    this.onToggleFold,
  });

  @override
  Widget build(BuildContext context) {
    // 缓存 Theme 一次，避免 8 次重复调用（对应原项目 ViewBinding 直接引用资源色）
    final theme = Theme.of(context);
    final isVipLocked = chapter.isVip && !chapter.isPay;
    final showWordCount =
        AppConfig.instance.tocCountWords &&
        chapter.wordCount != null &&
        chapter.wordCount!.isNotEmpty &&
        !chapter.isVolume;
    final showTag =
        chapter.tag != null && chapter.tag!.isNotEmpty && !chapter.isVolume;

    // 获取显示标题（对应原项目 ChapterListAdapter.getDisplayTitle）
    // 优先使用预计算的 displayTitle，否则使用 chapter.getDisplayTitle
    final title =
        displayTitle ??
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
              ? theme.colorScheme.surfaceContainerHighest
              : null,
          border: Border(
            bottom: BorderSide(
              color: theme.dividerColor.withValues(alpha: 0.3),
              width: 0.5,
            ),
          ),
        ),
        child: Row(
          children: [
            // 左侧：VIP锁图标（对应原项目 iv_locked，isVip && !isPay）
            // item_chapter_list.xml: 24dp, tint=@color/secondaryText, paddingEnd=8dp
            if (isVipLocked)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  Icons.lock_outline,
                  size: 24,
                  // 对应原项目 @color/secondaryText
                  color: theme.textTheme.bodySmall?.color ?? Colors.grey,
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
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: isCurrentChapter
                          ? FontWeight.bold
                          : FontWeight.normal,
                      // 对应原项目 ChapterListAdapter.kt:132
                      // tvChapterName.setTextColor(context.accentColor)
                      color: isCurrentChapter
                          ? Color(ThemeConfig.getAccentColor())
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
                                style: theme.textTheme.bodySmall?.copyWith(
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
                                style: theme.textTheme.bodySmall?.copyWith(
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

            // 右侧：分卷折叠按钮（对应上游卷标题右侧折叠/展开按钮）
            if (chapter.isVolume && onToggleFold != null)
              IconButton(
                onPressed: onToggleFold,
                iconSize: 20,
                visualDensity: VisualDensity.compact,
                tooltip: isFolded ? 'expand_volume' : 'collapse_volume',
                icon: Icon(
                  isFolded ? Icons.expand_more : Icons.expand_less,
                  color: theme.hintColor,
                ),
              ),

            // 右侧：缓存/当前章节标记（对应原项目 iv_checked）
            // item_chapter_list.xml: 24dp, padding=4dp
            if (isCurrentChapter)
              Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  Icons.check,
                  size: 24,
                  // 对应原项目 ChapterListAdapter.kt:194-197
                  // ivChecked 保留原 tint (accentColor)
                  color: Color(ThemeConfig.getAccentColor()),
                ),
              )
            else if (!hasCache && !chapter.isVolume)
              Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  Icons.cloud_outlined,
                  size: 24,
                  color: theme.hintColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
