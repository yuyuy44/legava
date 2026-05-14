/// 样式1网格书籍适配器 - 对应原 Android 项目的 style1/books/BooksAdapterGrid.kt
library;

import 'package:flutter/material.dart';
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
    return GridView.builder(
      controller: widget.scrollController,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3, // 3列网格
        childAspectRatio: 0.75, // 宽高比
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: widget.books.length,
      itemBuilder: (context, index) {
        final book = widget.books[index];
        return _buildBookGridItem(book);
      },
    );
  }

  /// 构建网格书籍项
  Widget _buildBookGridItem(BookItem book) {
    return GestureDetector(
      onTap: () => widget.callback.clickBook(book),
      onLongPress: () => widget.callback.longClickBook(book),
      child: Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 封面图片
            Expanded(
              child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                  ? Image.network(
                      book.coverUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Icon(Icons.book, size: 48, color: Colors.grey),
                        );
                      },
                    )
                  : const Center(
                      child: Icon(Icons.book, size: 48, color: Colors.grey),
                    ),
            ),

            // 书名和作者
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
