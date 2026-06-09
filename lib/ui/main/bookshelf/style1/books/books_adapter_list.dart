/// 样式1列表书籍适配器 - 对应原 Android 项目的 style1/books/BooksAdapterList.kt
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/utils/time_utils.dart' as legado_time;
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

  /// 格式化时间戳为相对时间描述（对应原项目 DateUtils.getTimeString）
  String _formatTime(int timestamp) {
    if (timestamp <= 0) return '';
    return legado_time.TimeUtils.formatRelativeTime(timestamp);
  }

  /// 构建列表书籍项（对齐原项目：显示最新章节、阅读进度为章节标题、Badge、更新时间）
  Widget _buildBookListItem(BookItem book) {
    final showUnread = AppConfig.instance.showUnread;
    final showLastUpdateTime = AppConfig.instance.showLastUpdateTime;
    final showWaitUpCount = AppConfig.instance.showWaitUpCount;

    // 阅读进度显示为章节标题（对应原项目 durChapterTitle）
    final readProgress = book.durChapterTitle ?? '';
    // 最新章节标题
    final latestChapter = book.latestChapterTitle;

    return GestureDetector(
      onTap: () => widget.callback.clickBook(book),
      onLongPress: () => widget.callback.longClickBook(book),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: double.infinity),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 封面图片 + Badge
            SizedBox(
              width: 50,
              height: 70,
              child: Stack(
                children: [
                  // 封面
                  Positioned.fill(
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
                  // 更新高亮边框（对应原项目 lastCheckCount > 0 时高亮显示）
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
                      top: 2,
                      right: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.error,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        constraints: const BoxConstraints(minWidth: 14),
                        child: Text(
                          '${book.unreadChapterNum}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(width: 12),

            // 书籍信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 书名（有更新时高亮）
                  Text(
                    book.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      // 有更新时书名颜色高亮（对应原项目更新状态显示）
                      color: book.hasUpdate
                          ? Theme.of(context).colorScheme.primary
                          : null,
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
                      style: TextStyle(
                        fontSize: 12,
                        color: book.hasUpdate
                            ? Theme.of(context).colorScheme.primary
                            : Colors.grey,
                      ),
                    ),
                  ],
                  // 最后更新时间（对应原项目 showLastUpdateTime）
                  if (showLastUpdateTime && book.latestChapterTime > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      _formatTime(book.latestChapterTime),
                      maxLines: 1,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                  // 等待更新数（对应原项目 showWaitUpCount）
                  if (showWaitUpCount && book.lastCheckCount > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${book.lastCheckCount}章待更新',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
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
