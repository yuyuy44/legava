/// 样式1网格书籍适配器 - 对应原 Android 项目的 style1/books/BooksAdapterGrid.kt
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'base_books_adapter.dart';

/// 样式1网格书籍适配器
class BooksAdapterGrid extends BaseBooksAdapter {
  final ScrollController? scrollController;

  const BooksAdapterGrid({
    super.key,
    required super.books,
    required super.callback,
    this.scrollController,
  });

  @override
  State<BooksAdapterGrid> createState() => _BooksAdapterGridState();
}

class _BooksAdapterGridState extends State<BooksAdapterGrid> {
  @override
  Widget build(BuildContext context) {
    // 根据 bookshelfLayout 动态调整列数（对应原项目 bookshelfLayout + 2）
    // 原项目: GridLayoutManager(context, bookshelfLayout + 2)
    // bookshelfLayout: 0=列表, 1=网格3列, 2=网格4列, 3=网格5列, 4=网格6列
    final layout = AppConfig.instance.bookshelfLayout;
    final crossAxisCount = layout + 2;

    return GridView.builder(
      controller: widget.scrollController,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        childAspectRatio: 0.65, // 宽高比，对齐原项目
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: widget.books.length,
      itemBuilder: (context, index) {
        final book = widget.books[index];
        return _buildBookGridItem(book);
      },
    );
  }

  /// 构建网格书籍项（对齐原项目：书名2行居中，不显示作者，Badge显示未读数）
  Widget _buildBookGridItem(BookItem book) {
    final showUnread = AppConfig.instance.showUnread;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.callback.clickBook(book),
      onLongPress: () => widget.callback.longClickBook(book),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 封面图片 + Badge
          Expanded(
            child: Stack(
              children: [
                // 封面
                Positioned.fill(
                  child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                      ? Image(
                          image: ResizeImage(
                            NetworkImage(book.coverUrl!),
                            width: 360,
                          ),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Colors.grey[200],
                              child: const Center(
                                child: Icon(Icons.book, size: 48, color: Colors.grey),
                              ),
                            );
                          },
                        )
                      : Container(
                          color: Colors.grey[200],
                          child: const Center(
                            child: Icon(Icons.book, size: 48, color: Colors.grey),
                          ),
                        ),
                ),
                // 更新高亮（对应原项目 lastCheckCount > 0 时高亮显示）
                if (book.hasUpdate)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                // Badge 显示未读章节数（对应原项目 BadgeView）
                if (showUnread && book.unreadChapterNum > 0)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.error,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(minWidth: 16),
                      child: Text(
                        '${book.unreadChapterNum}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                // 文件缺失标识（本地书籍文件被删除或移动时显示）
                if (book.fileMissing)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.85),
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(4),
                          bottomRight: Radius.circular(4),
                        ),
                      ),
                      child: const Text(
                        '文件缺失',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // 书名（2行居中，不显示作者，对齐原项目）
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              book.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.2,
                // 有更新时书名加粗高亮（对应原项目更新状态显示）
                fontWeight: book.hasUpdate ? FontWeight.bold : FontWeight.normal,
                color: book.hasUpdate
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
