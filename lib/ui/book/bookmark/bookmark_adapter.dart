import 'package:flutter/material.dart';
import 'package:legava_flutter/data/entities/bookmark.dart';

/// 书签列表项回调接口
abstract class BookmarkAdapterCallback {
  /// 点击书签项
  void onItemClick(Bookmark bookmark, int position);
}

/// 书签适配器 - 对应原项目 BookmarkAdapter
///
/// 在 Flutter 中，我们使用 ListView.builder 代替 RecyclerView.Adapter
/// 这个类提供辅助方法来管理书签列表的显示逻辑
class BookmarkAdapter {
  final List<Bookmark> bookmarks;
  final BookmarkAdapterCallback callback;

  BookmarkAdapter({required this.bookmarks, required this.callback});

  /// 获取分组标题文本（对应原项目 getHeaderText Line 40-44）
  String getHeaderText(int position) {
    if (position < 0 || position >= bookmarks.length) return '';

    final bookmark = bookmarks[position];
    return '${bookmark.bookName}(${bookmark.bookAuthor})';
  }

  /// 判断是否为分组头部（对应原项目 isItemHeader Line 46-52）
  bool isItemHeader(int position) {
    if (position == 0) return true;

    final lastItem = bookmarks[position - 1];
    final curItem = bookmarks[position];

    return !(lastItem.bookName == curItem.bookName &&
        lastItem.bookAuthor == curItem.bookAuthor);
  }

  /// 构建书签列表项 Widget
  /// [showHeader] 是否在项内显示分组头部（使用粘性头部列表时应为 false）
  /// 对应原项目 item_bookmark.xml 布局
  Widget buildItem(BuildContext context, int index, {bool showHeader = true}) {
    if (index < 0 || index >= bookmarks.length) {
      return const SizedBox.shrink();
    }

    final bookmark = bookmarks[index];
    final isHeader = isItemHeader(index);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 分组头部（如果需要且未使用粘性头部）
        if (showHeader && isHeader)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Theme.of(context).colorScheme.surface,
            child: Text(
              getHeaderText(index),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),

        // 书签内容（对应原项目 item_bookmark.xml）
        InkWell(
          onTap: () => callback.onItemClick(bookmark, index),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 章节名称（对应 tv_chapter_name，singleLine）
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    bookmark.chapterName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),

                // 原文（对应 tv_book_text，12sp，singleLine）
                if (bookmark.bookText.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      bookmark.bookText,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                // 摘要（对应 tv_content，12sp，singleLine）
                if (bookmark.content.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      bookmark.content,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
