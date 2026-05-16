import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legado_flutter/data/entities/bookmark.dart';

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
  Widget buildItem(BuildContext context, int index) {
    if (index < 0 || index >= bookmarks.length) {
      return const SizedBox.shrink();
    }

    final bookmark = bookmarks[index];
    final isHeader = isItemHeader(index);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 分组头部（如果需要）
        if (isHeader)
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

        // 书签内容
        InkWell(
          onTap: () => callback.onItemClick(bookmark, index),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 章节名称
                Text(
                  bookmark.chapterName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 8),

                // 原文（如果有）
                if (bookmark.bookText.isNotEmpty) ...[
                  Text(
                    '原文',
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(bookmark.bookText, style: const TextStyle(fontSize: 14)),
                  const SizedBox(height: 8),
                ],

                // 摘要（如果有）
                if (bookmark.content.isNotEmpty) ...[
                  Text(
                    '摘要',
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(bookmark.content, style: const TextStyle(fontSize: 14)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
