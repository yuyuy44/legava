import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/bookmark.dart';
import 'package:legado_flutter/data/entities/book_progress.dart';
import 'package:legado_flutter/models/read_book.dart';
import 'package:legado_flutter/ui/book/read/open_read_book.dart';
import 'package:legado_flutter/ui/file/file_picker_dialog.dart';
import 'package:legado_flutter/ui/file/handle_file_contract.dart';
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
    final state = ref.watch(allBookmarkProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('所有书签'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              _pickDirectoryAndExport(value);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'json',
                child: Text('导出'),
              ),
              const PopupMenuItem(
                value: 'md',
                child: Text('导出MD'),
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
                  Text('错误: ${state.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      ref.read(allBookmarkProvider.notifier).loadAllBookmarks();
                    },
                    child: const Text('重试'),
                  ),
                ],
              ),
            )
          : state.bookmarks.isEmpty
          ? const Center(child: Text('暂无书签'))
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
        title: '选择导出目录',
        callback: _FilePickerCallback((path) {
          Navigator.pop(context, path);
        }),
      ),
    );

    if (result != null && mounted) {
      try {
        final notifier = ref.read(allBookmarkProvider.notifier);

        if (format == 'json') {
          await notifier.exportBookmarkJson(result);
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('导出成功')));
          }
        } else {
          await notifier.exportBookmarkMd(result);
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('导出成功')));
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
        }
      }
    }
  }

  /// 显示删除确认对话框
  // TODO: 原项目 AllBookmarkActivity.kt 无对应删除确认对话框（点击仅打开 BookmarkDialog），需确认是否应删除
  Future<void> _showDeleteConfirmDialog(Bookmark bookmark, int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('提醒'),
        content: const Text('是否确认删除？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('否'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('是'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(allBookmarkProvider.notifier).deleteBookmark(bookmark);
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
          _jumpToBookmark(bookmark);
        },
        onDelete: () async {
          Navigator.of(context).pop();
          await _showDeleteConfirmDialog(bookmark, position);
        },
        onUpdate: (updatedBookmark) async {
          await ref
              .read(allBookmarkProvider.notifier)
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('未找到对应书籍')));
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('跳转失败: $e')));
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
    _state._showBookmarkDialog(bookmark, position);
  }
}
