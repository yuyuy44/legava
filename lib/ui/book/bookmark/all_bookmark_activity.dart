import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/bookmark.dart';
import 'package:legava/data/entities/book_progress.dart';
import 'package:legava/view_models/read_book.dart';
import 'package:legava/ui/book/read/open_read_book.dart';
import 'package:legava/ui/file/file_picker_dialog.dart';
import 'package:legava/ui/file/handle_file_contract.dart';
import 'package:legava/utils/app_i18n.dart';

import 'all_bookmark_view_model.dart';
import 'bookmark_adapter.dart';
import 'bookmark_decoration.dart';
import 'bookmark_dialog.dart';

/// 所有书签界面 - 对应原 Android 项目的 AllBookmarkActivity
class AllBookmarkActivity extends ConsumerStatefulWidget {
  const AllBookmarkActivity({super.key});

  @override
  ConsumerState<AllBookmarkActivity> createState() =>
      _AllBookmarkActivityState();
}

class _AllBookmarkActivityState extends ConsumerState<AllBookmarkActivity> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(allBookmarkViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('all_bookmark'.getString(context)),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              unawaited(_pickDirectoryAndExport(value));
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'json',
                child: Text('export'.getString(context)),
              ),
              PopupMenuItem(
                value: 'md',
                child: Text('export_md'.getString(context)),
              ),
            ],
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : state.error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(AppI18n.tFormat('error_arg', [state.error])),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      unawaited(
                        ref
                            .read(allBookmarkViewModelProvider.notifier)
                            .loadAllBookmarks(),
                      );
                    },
                    child: Text('retry'.getString(context)),
                  ),
                ],
              ),
            )
          : state.bookmarks.isEmpty
          ? EmptyView(text: 'no_bookmark'.getString(context))
          : _buildStickyHeaderList(state.bookmarks),
    );
  }

  /// 构建带粘性分组头部的书签列表（对应原项目 BookmarkDecoration + AllBookmarkActivity）
  Widget _buildStickyHeaderList(List<Bookmark> bookmarks) {
    final adapter = BookmarkAdapter(
      bookmarks: bookmarks,
      callback: _AllBookmarkCallback(this),
    );
    final decoration = BookmarkDecoration(adapter: adapter);
    final positions = List.generate(bookmarks.length, (i) => i);
    return decoration.buildStickyHeaderList(context, positions);
  }

  /// 选择目录并导出
  Future<void> _pickDirectoryAndExport(String format) async {
    // 显示文件选择器（对应原项目 Line 67-73）
    final result = await showDialog<String>(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.dir,
        title: 'select_export_dir'.getString(context),
        callback: _FilePickerCallback((path) {
          Navigator.pop(context, path);
        }),
      ),
    );

    if (result != null && mounted) {
      try {
        final notifier = ref.read(allBookmarkViewModelProvider.notifier);

        if (format == 'json') {
          await notifier.exportBookmarkJson(result);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('export_success'.getString(context))),
            );
          }
        } else {
          await notifier.exportBookmarkMd(result);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('export_success'.getString(context))),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppI18n.tFormat('export_failed_arg', [e]))),
          );
        }
      }
    }
  }

  /// 显示书签编辑对话框（对应原项目 Line 78-80）
  Future<void> _showBookmarkDialog(Bookmark bookmark, int position) async {
    await showDialog(
      context: context,
      builder: (context) => BookmarkDialog(
        bookmark: bookmark,
        position: position,
        onJump: () {
          Navigator.of(context).pop();
          unawaited(_jumpToBookmark(bookmark));
        },
        onDelete: () async {
          Navigator.of(context).pop();
          await ref
              .read(allBookmarkViewModelProvider.notifier)
              .deleteBookmark(bookmark);
        },
        onUpdate: (updatedBookmark) async {
          await ref
              .read(allBookmarkViewModelProvider.notifier)
              .updateBookmark(updatedBookmark);
          if (!context.mounted) return;
          Navigator.of(context).pop();
        },
      ),
    );
  }

  /// 跳转到书签位置（对应原项目点击书签跳转到阅读位置）
  Future<void> _jumpToBookmark(Bookmark bookmark) async {
    try {
      // 查找对应书籍
      final book = await appDb.bookDao.getBookByNameAuthor(
        bookmark.bookName,
        bookmark.bookAuthor,
      );
      if (!mounted) return;

      if (book == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('book_not_found'.getString(context))),
        );
        return;
      }

      // 构建阅读进度
      final progress = BookProgress.fromBook(book).copyWith(
        durChapterIndex: bookmark.chapterIndex,
        durChapterPos: bookmark.chapterPos,
      );

      // 检查是否正在阅读该书
      final readBookState = ref.read(readBookProvider);
      if (readBookState.book?.bookUrl == book.bookUrl) {
        // 已在阅读该书，直接跳转到书签位置
        await ref.read(readBookProvider.notifier).setProgress(progress);
      } else {
        // 不在阅读该书，打开阅读页面并跳转
        if (!mounted) return;
        await openReadBook(context, book: book);
        if (!mounted) return;
        // 打开书籍后跳转到书签位置
        await ref.read(readBookProvider.notifier).setProgress(progress);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('jump_failed_arg', [e]))),
      );
    }
  }
}

/// 文件选择器回调实现
class _FilePickerCallback implements FilePickerCallback {
  final void Function(String?) _callback;

  _FilePickerCallback(this._callback);

  @override
  void onResult(String? path) {
    _callback(path);
  }
}

/// 书签适配器回调实现 - 处理书签点击事件
class _AllBookmarkCallback implements BookmarkAdapterCallback {
  final _AllBookmarkActivityState _state;

  _AllBookmarkCallback(this._state);

  @override
  void onItemClick(Bookmark bookmark, int position) {
    unawaited(_state._showBookmarkDialog(bookmark, position));
  }
}
