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

  /// 构建列表书籍项（对齐原项目：显示最新章节、阅读进度为章节标题）
  Widget _buildBookListItem(BookItem book) {
    // 阅读进度显示为章节标题（对应原项目 durChapterTitle）
    final readProgress = book.durChapterTitle ?? '';
    // 最新章节标题
    final latestChapter = book.latestChapterTitle;

    return GestureDetector(
      onTap: () => widget.callback.clickBook(book),
      onLongPress: () => widget.callback.longClickBook(book),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 封面图片
            SizedBox(
              width: 50,
              height: 70,
              child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                  ? Image.network(
                      book.coverUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey[200],
                          child: const Icon(
                            Icons.book,
                            size: 36,
                            color: Colors.grey,
                          ),
                        );
                      },
                    )
                  : Container(
                      color: Colors.grey[200],
                      child: const Icon(Icons.book, size: 36, color: Colors.grey),
                    ),
            ),

            const SizedBox(width: 12),

            // 书籍信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 书名
                  Text(
                    book.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // 作者
                  Text(
                    book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                  const SizedBox(height: 2),
                  // 阅读进度（显示为章节标题，对应原项目）
                  if (readProgress.isNotEmpty)
                    Text(
                      readProgress,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.blue),
                    ),
                  // 最新章节
                  if (latestChapter != null && latestChapter.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      latestChapter,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
