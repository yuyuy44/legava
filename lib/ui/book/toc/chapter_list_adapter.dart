import 'package:flutter/material.dart';
import 'package:legava_flutter/data/entities/book_chapter.dart';
import 'package:legava_flutter/data/entities/replace_rule.dart';

/// 章节列表项 - 对应原 Android 项目的 item_chapter_list.xml
class ChapterListAdapter extends StatelessWidget {
  final BookChapter chapter;
  final bool isCurrentChapter;
  final bool hasCache;
  final List<ReplaceRule>? titleReplaceRules;
  final bool useReplace;

  /// 目录是否显示字数
  ///
  /// 由调用方统一读取 AppConfig 后传入。原实现在 build 内直接读
  /// `AppConfig.instance.tocCountWords`（即 prefs.getBool）：滚动时每帧要构建
  /// 十余个 item，等于每帧十余次 prefs 读取，是长目录滚动掉帧的主因。
  final bool tocCountWords;

  /// 当前章节的强调色
  ///
  /// 同样由调用方统一读取：[ThemeConfig.getAccentColor] 内部需读 3 次 prefs，
  /// 放在 build 内会让每个 item 都重复读取。
  final Color accentColor;

  /// 预计算的显示标题（对应原项目 ChapterListAdapter.displayTitleMap）
  final String? displayTitle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const ChapterListAdapter({
    super.key,
    required this.chapter,
    required this.isCurrentChapter,
    required this.hasCache,
    required this.tocCountWords,
    required this.accentColor,
    this.titleReplaceRules,
    this.useReplace = true,
    this.displayTitle,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    // 缓存 Theme 一次，避免 8 次重复调用（对应原项目 ViewBinding 直接引用资源色）
    final theme = Theme.of(context);
    final isVipLocked = chapter.isVip && !chapter.isPay;
    final showWordCount =
        tocCountWords &&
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
                      color: isCurrentChapter ? accentColor : null,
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
                  color: accentColor,
                ),
              )
            else if (!hasCache)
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
