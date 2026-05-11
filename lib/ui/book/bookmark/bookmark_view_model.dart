import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/bookmark.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/ui/file/file_picker_dialog.dart';
import 'package:legado_flutter/ui/file/handle_file_contract.dart';

/// 所有书签状态
class BookmarkState {
  final List<Bookmark> bookmarkList;
  final bool isLoading;
  final String? error;

  const BookmarkState({
    this.bookmarkList = const [],
    this.isLoading = false,
    this.error,
  });

  BookmarkState copyWith({
    List<Bookmark>? bookmarkList,
    bool? isLoading,
    String? error,
  }) {
    return BookmarkState(
      bookmarkList: bookmarkList ?? this.bookmarkList,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

/// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）
class BookmarkViewModel extends StateNotifier<BookmarkState> {
  final _bookmarkDao = appDb.bookmarkDao;

  BookmarkViewModel() : super(const BookmarkState()) {
    loadAllBookmarks();
  }

  /// 加载所有书签
  Future<void> loadAllBookmarks() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final bookmarkList = await _bookmarkDao.getAll();
      state = state.copyWith(bookmarkList: bookmarkList, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '加载失败: $e');
      AppLog().put('Bookmark: 加载所有书签异常', error: e);
    }
  }

  /// 删除书签
  Future<void> deleteBookmark(Bookmark bookmark) async {
    try {
      await _bookmarkDao.delete(bookmark);

      // 从列表中移除
      state = state.copyWith(
        bookmarkList: state.bookmarkList
            .where((b) => b.time != bookmark.time)
            .toList(),
      );
    } catch (e) {
      AppLog().put('Bookmark: 删除书签失败', error: e);
      rethrow;
    }
  }

  /// 更新书签内容
  Future<void> updateBookmark(Bookmark bookmark) async {
    try {
      await _bookmarkDao.update(bookmark);

      // 更新列表中的书签
      final updatedList = state.bookmarkList.map((b) {
        return b.time == bookmark.time ? bookmark : b;
      }).toList();

      state = state.copyWith(bookmarkList: updatedList);
    } catch (e) {
      AppLog().put('Bookmark: 更新书签失败', error: e);
      rethrow;
    }
  }

  /// 导出书签为 JSON（对应原项目 exportBookmark）
  Future<void> exportBookmarks(BuildContext context) async {
    if (state.bookmarkList.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('没有可导出的书签')));
      return;
    }

    try {
      // 使用 file_picker 选择保存位置（对应原项目 Line 95-103）
      final directory = await _pickDirectory(context);
      if (directory == null || !context.mounted) return;

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'bookmark-$timestamp.json';
      final file = File('${directory.path}/$fileName');

      // 转换为 JSON
      final jsonList = state.bookmarkList.map((b) => b.toJson()).toList();
      final jsonString = JsonEncoder.withIndent('  ').convert(jsonList);

      await file.writeAsString(jsonString);

      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已导出到: ${file.path}')));
    } catch (e) {
      AppLog().put('Bookmark: 导出书签失败', error: e);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
    }
  }

  /// 导出书签为 Markdown（对应原项目 exportBookmarkMd）
  Future<void> exportBookmarksMd(BuildContext context) async {
    if (state.bookmarkList.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('没有可导出的书签')));
      return;
    }

    try {
      // 使用 file_picker 选择保存位置（对应原项目 Line 127-135）
      final directory = await _pickDirectory(context);
      if (directory == null || !context.mounted) return;

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'bookmark-$timestamp.md';
      final file = File('${directory.path}/$fileName');

      final buffer = StringBuffer();
      String lastName = '';
      String lastAuthor = '';

      for (final bookmark in state.bookmarkList) {
        // 如果书籍名称或作者变化，添加书籍标题
        if (bookmark.bookName != lastName ||
            bookmark.bookAuthor != lastAuthor) {
          lastName = bookmark.bookName;
          lastAuthor = bookmark.bookAuthor;
          buffer.writeln('## ${bookmark.bookName} ${bookmark.bookAuthor}\n');
        }

        buffer.writeln('#### ${bookmark.chapterName}\n');
        buffer.writeln('###### 原文\n ${bookmark.bookText}\n');
        buffer.writeln('###### 摘要\n ${bookmark.content}\n');
      }

      await file.writeAsString(buffer.toString());

      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已导出到: ${file.path}')));
    } catch (e) {
      AppLog().put('Bookmark: 导出 Markdown 失败', error: e);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
    }
  }

  /// 选择目录（对应原项目 Line 95-103）
  Future<Directory?> _pickDirectory(BuildContext context) async {
    // 显示文件选择器
    final result = await showDialog<String>(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.dir,
        title: '选择导出目录',
        callback: _BookmarkFilePickerCallback((path) {
          Navigator.pop(context, path);
        }),
      ),
    );

    if (result == null || result.isEmpty) return null;
    return Directory(result);
  }
}

/// Bookmark ViewModel Provider
final bookmarkViewModelProvider =
    StateNotifierProvider<BookmarkViewModel, BookmarkState>(
      (ref) => BookmarkViewModel(),
    );

/// 文件选择器回调实现（对应 FilePickerCallbackImpl）
class _BookmarkFilePickerCallback implements FilePickerCallback {
  final void Function(String?) _callback;

  _BookmarkFilePickerCallback(this._callback);

  @override
  void onResult(String? path) {
    _callback(path);
  }
}
