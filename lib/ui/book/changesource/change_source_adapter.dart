import 'package:flutter/material.dart';
import 'package:legava_flutter/data/entities/search_book.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:legava_flutter/utils/color_utils.dart';

/// 换源列表项 - 对应原 Android 项目的 item_change_source.xml
///
/// 原项目布局：左侧赞/踩图标竖排 → 中间文字信息 → 右侧选中对勾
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
            // 左侧：赞/踩图标竖排（对应原项目 iv_good + iv_bad）
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 好评图标（对应原项目 iv_good，ic_praise）
                GestureDetector(
                  onTap: () => onSetScore?.call(bookScore > 0 ? 0 : 1),
                  child: Icon(
                    Icons.thumb_up,
                    size: 16,
                    color: bookScore > 0
                        ? Colors.red
                        : Theme.of(context).hintColor,
                  ),
                ),
                const SizedBox(height: 4),
                // 差评图标（对应原项目 iv_bad，ic_praise 旋转180度）
                GestureDetector(
                  onTap: () => onSetScore?.call(bookScore < 0 ? 0 : -1),
                  child: Icon(
                    Icons.thumb_down,
                    size: 16,
                    color: bookScore < 0
                        ? Colors.blue.shade300
                        : Theme.of(context).hintColor,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            // 中间：文字信息（对应原项目 tv_origin + tv_author + tv_last + tv_current_chapter_word_count + tv_respond_time）
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 第一行：源名称 + 作者（对应原项目 tv_origin + tv_author）
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          searchBook.originName,
                          style: const TextStyle(fontSize: 14),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 100,
                        child: Text(
                          searchBook.author,
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context).hintColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  // 第二行：最新章节（对应原项目 tv_last）
                  Text(
                    searchBook.getDisplayLastChapterTitle(),
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).hintColor,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  // 第三行：当前章节字数（对应原项目 tv_current_chapter_word_count，仅 changeSourceLoadWordCount 开启且非空时显示）
                  if (searchBook.chapterWordCountText != null &&
                      searchBook.chapterWordCountText!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      searchBook.chapterWordCountText!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).hintColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  // 第四行：响应时间（对应原项目 tv_respond_time，仅 respondTime >= 0 时显示）
                  if (searchBook.respondTime >= 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      AppI18n.tFormat('response_time_arg', [
                        searchBook.respondTime,
                      ]),
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            // 右侧：选中标记（对应原项目 iv_checked，仅当前使用的源显示）
            if (isChecked)
              Icon(
                Icons.check,
                size: 20,
                color: ColorUtils.getPrimaryTextColor(
                  Theme.of(context).brightness == Brightness.light,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
