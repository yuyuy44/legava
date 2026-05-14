/// 样式1列表书籍适配器 - 对应原 Android 项目的 style1/books/BooksAdapterList.kt
library;

import 'package:flutter/material.dart';
import 'base_books_adapter.dart';

/// 样式1列表书籍适配器
class BooksAdapterList extends BaseBooksAdapter {
  final ScrollController? scrollController;

  const BooksAdapterList({
    super.key,
    required super.books,
    required super.callback,
    this.scrollController,
  });

  @override
  State<BooksAdapterList> createState() => _BooksAdapterListState();
}

class _BooksAdapterListState extends State<BooksAdapterList> {
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: widget.scrollController,
      itemCount: widget.books.length,
      itemBuilder: (context, index) {
        final book = widget.books[index];
        return _buildBookListItem(book);
      },
    );
  }

  /// 构建列表书籍项
  Widget _buildBookListItem(BookItem book) {
    return GestureDetector(
      onTap: () => widget.callback.clickBook(book),
      onLongPress: () => widget.callback.longClickBook(book),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // 封面图片
              SizedBox(
                width: 60,
                height: 80,
                child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                    ? Image.network(
                        book.coverUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(
                            Icons.book,
                            size: 48,
                            color: Colors.grey,
                          );
                        },
                      )
                    : const Icon(Icons.book, size: 48, color: Colors.grey),
              ),

              const SizedBox(width: 12),

              // 书籍信息
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                    const SizedBox(height: 8),

                    // 阅读进度
                    Text(
                      '已读: ${book.durChapterIndex}/${book.totalChapterNum}',
                      style: const TextStyle(fontSize: 12, color: Colors.blue),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
