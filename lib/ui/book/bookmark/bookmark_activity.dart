import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/data/entities/bookmark.dart';
import 'bookmark_view_model.dart';
import 'bookmark_dialog.dart';

/// 所有书签界面 - 对应原 Android 项目的 AllBookmarkActivity
class BookmarkActivity extends ConsumerWidget {
  const BookmarkActivity({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookmarkState = ref.watch(bookmarkViewModelProvider);
    final notifier = ref.read(bookmarkViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text('所有书签 (${bookmarkState.bookmarkList.length})'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'export_json':
                  notifier.exportBookmarks(context);
                  break;
                case 'export_md':
                  notifier.exportBookmarksMd(context);
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'export_json',
                child: Row(
                  children: [
                    Icon(Icons.file_download),
                    SizedBox(width: 8),
                    Text('导出为JSON'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'export_md',
                child: Row(
                  children: [
                    Icon(Icons.description),
                    SizedBox(width: 8),
                    Text('导出为Markdown'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: bookmarkState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : bookmarkState.error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('错误: ${bookmarkState.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => notifier.loadAllBookmarks(),
                    child: const Text('重试'),
                  ),
                ],
              ),
            )
          : bookmarkState.bookmarkList.isEmpty
          ? const Center(child: Text('暂无书签'))
          : ListView.builder(
              itemCount: bookmarkState.bookmarkList.length,
              itemBuilder: (context, index) {
                final bookmark = bookmarkState.bookmarkList[index];

                return ListTile(
                  title: Text(bookmark.chapterName),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${bookmark.bookName} - ${bookmark.bookAuthor}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        '第${bookmark.chapterIndex + 1}章 · 位置${bookmark.chapterPos}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (bookmark.content.isNotEmpty)
                        Text(
                          bookmark.content,
                          style: const TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                  trailing: const Icon(Icons.bookmark, size: 20),
                  onTap: () {
                    // 显示书签编辑对话框（对应原项目 BookmarkDialog）
                    _showBookmarkDialog(context, bookmark, notifier, index);
                  },
                );
              },
            ),
    );
  }

  /// 显示书签编辑对话框
  void _showBookmarkDialog(
    BuildContext context,
    Bookmark bookmark,
    BookmarkViewModel notifier,
    int position,
  ) {
    showDialog(
      context: context,
      builder: (context) => BookmarkDialog(
        bookmark: bookmark,
        position: position,
        onDelete: () async {
          await notifier.deleteBookmark(bookmark);
          if (!context.mounted) return;
          Navigator.pop(context);
        },
        onUpdate: (updatedBookmark) async {
          await notifier.updateBookmark(updatedBookmark);
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }
}
