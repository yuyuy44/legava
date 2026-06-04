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
    // 根据 bookshelfLayout 动态调整列数（对应原项目）
    // bookshelfLayout: 0=网格3列, 1=列表, 2=网格4列
    final layout = AppConfig.instance.bookshelfLayout;
    final crossAxisCount = layout == 2 ? 4 : 3;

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

  /// 构建网格书籍项（对齐原项目：书名2行居中，不显示作者）
  Widget _buildBookGridItem(BookItem book) {
    return GestureDetector(
      onTap: () => widget.callback.clickBook(book),
      onLongPress: () => widget.callback.longClickBook(book),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 封面图片
          Expanded(
            child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                ? Image.network(
                    book.coverUrl!,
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

          // 书名（2行居中，不显示作者，对齐原项目）
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              book.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
