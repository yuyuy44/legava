import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/bookmark.dart';
import 'package:legava/utils/app_i18n.dart';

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
        title: Text(
          AppI18n.tFormat('all_bookmark_count_arg', [
            bookmarkState.bookmarkList.length,
          ]),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'export_json':
                  unawaited(notifier.exportBookmarks(context));
                  break;
                case 'export_md':
                  unawaited(notifier.exportBookmarksMd(context));
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'export_json',
                child: Row(
                  children: [
                    const Icon(Icons.file_download),
                    const SizedBox(width: 8),
                    Text('export_as_json'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'export_md',
                child: Row(
                  children: [
                    const Icon(Icons.description),
                    const SizedBox(width: 8),
                    Text('export_as_markdown'.getString(context)),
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
                  Text(AppI18n.tFormat('error_arg', [bookmarkState.error])),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => notifier.loadAllBookmarks(),
                    child: Text('retry'.getString(context)),
                  ),
                ],
              ),
            )
          : bookmarkState.bookmarkList.isEmpty
          ? EmptyView(text: 'no_bookmark'.getString(context))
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
                        AppI18n.tFormat('bookmark_chapter_pos_arg', [
                          bookmark.chapterIndex + 1,
                          bookmark.chapterPos,
                        ]),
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
    unawaited(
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
      ),
    );
  }
}
