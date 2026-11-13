import 'package:material_ui/material_ui.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/text_search.dart';

/// 章节列表项 - 对应原 Android 项目的 item_chapter_list.xml
class ChapterListAdapter extends StatelessWidget {
  final BookChapter chapter;
  final bool isCurrentChapter;
  final bool hasCache;
  final List<ReplaceRule>? titleReplaceRules;
  final bool useReplace;

  /// 预计算的显示标题（对应原项目 ChapterListAdapter.displayTitleMap）
  final String? displayTitle;

  /// 目录搜索关键词；非空时标题按命中高亮（对应上游 TocAdapter 的 Spannable）
  final String searchKey;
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
    this.searchKey = '',
    this.onTap,
    this.onLongPress,
    this.isFolded = false,
    this.onToggleFold,
  });

  /// 目录搜索命中高亮（对应上游 TocAdapter 用 Spannable 给标题着色）
  Widget _buildTitle(String title, TextStyle? style) {
    if (searchKey.isEmpty) {
      return Text(
        title,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    final ranges = findTextRanges(title, searchKey);
    if (ranges.isEmpty) {
      return Text(
        title,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    final accent = Color(ThemeConfig.getAccentColor());
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final range in ranges) {
      if (range.start > cursor) {
        spans.add(TextSpan(text: title.substring(cursor, range.start)));
      }
      spans.add(
        TextSpan(
          text: title.substring(range.start, range.end),
          style: TextStyle(
            backgroundColor: accent.withValues(alpha: 0.3),
            fontWeight: FontWeight.bold,
          ),
        ),
      );
      cursor = range.end;
    }
    if (cursor < title.length) {
      spans.add(TextSpan(text: title.substring(cursor)));
    }
    return Text.rich(
      TextSpan(children: spans, style: style),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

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
                  _buildTitle(
                    title,
                    theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: isCurrentChapter
                          ? FontWeight.bold
                          : FontWeight.normal,
                      // 对应原项目 ChapterListAdapter.kt:132
                      // tvChapterName.setTextColor(context.accentColor)
                      color: isCurrentChapter
                          ? Color(ThemeConfig.getAccentColor())
                          : null,
                    ),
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
