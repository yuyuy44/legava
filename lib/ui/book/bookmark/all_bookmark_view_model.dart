import 'dart:io';
import 'dart:convert';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/bookmark.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:intl/intl.dart';

/// 所有书签状态
class AllBookmarkState {
  final List<Bookmark> bookmarks;
  final bool isLoading;
  final String? error;

  const AllBookmarkState({
    this.bookmarks = const [],
    this.isLoading = false,
    this.error,
  });

  AllBookmarkState copyWith({
    List<Bookmark>? bookmarks,
    bool? isLoading,
    String? error,
  }) {
    return AllBookmarkState(
      bookmarks: bookmarks ?? this.bookmarks,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）
class AllBookmarkViewModel extends StateNotifier<AllBookmarkState> {
  final _bookmarkDao = appDb.bookmarkDao;

  AllBookmarkViewModel() : super(const AllBookmarkState());

  /// 加载所有书签
  Future<void> loadAllBookmarks() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final bookmarks = await _bookmarkDao.getAll();

      state = state.copyWith(bookmarks: bookmarks, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '加载书签失败: $e');
      AppLog().put('AllBookmark: 加载书签失败', error: e);
    }
  }

  /// 删除书签
  Future<void> deleteBookmark(Bookmark bookmark) async {
    try {
      await _bookmarkDao.delete(bookmark);

      // 从列表中移除（使用 time 作为唯一标识）
      final newBookmarks = state.bookmarks
          .where((b) => b.time != bookmark.time)
          .toList();
      state = state.copyWith(bookmarks: newBookmarks);
    } catch (e) {
      AppLog().put('AllBookmark: 删除书签失败', error: e);
    }
  }

  /// 更新书签（对应原项目 BookmarkDialog Line 58-66）
  Future<void> updateBookmark(Bookmark bookmark) async {
    try {
      await _bookmarkDao.update(bookmark);

      // 更新列表中的书签
      final newBookmarks = state.bookmarks.map((b) {
        return b.time == bookmark.time ? bookmark : b;
      }).toList();
      state = state.copyWith(bookmarks: newBookmarks);
    } catch (e) {
      AppLog().put('AllBookmark: 更新书签失败', error: e);
      rethrow;
    }
  }

  /// 导出书签为 JSON（对应原项目 exportBookmark Line 24-37）
  Future<void> exportBookmarkJson(String directoryPath) async {
    try {
      final dateFormat = DateFormat('yyMMddHHmmss');
      final fileName = 'bookmark-${dateFormat.format(DateTime.now())}.json';
      final filePath = '$directoryPath/$fileName';

      // 获取所有书签
      final bookmarks = await _bookmarkDao.getAll();

      // 转换为 JSON
      final jsonList = bookmarks.map((b) => b.toJson()).toList();
      final jsonString = JsonEncoder.withIndent('  ').convert(jsonList);

      // 写入文件
      final file = File(filePath);
      await file.writeAsString(jsonString);

      AppLog().put('书签导出成功: $filePath');
    } catch (e) {
      AppLog().put('AllBookmark: 导出书签失败', error: e);
      rethrow;
    }
  }

  /// 导出书签为 Markdown（对应原项目 exportBookmarkMd Line 40-65）
  Future<void> exportBookmarkMd(String directoryPath) async {
    try {
      final dateFormat = DateFormat('yyMMddHHmmss');
      final fileName = 'bookmark-${dateFormat.format(DateTime.now())}.md';
      final filePath = '$directoryPath/$fileName';

      // 获取所有书签
      final bookmarks = await _bookmarkDao.getAll();

      // 按书籍分组
      final buffer = StringBuffer();
      String lastName = '';
      String lastAuthor = '';

      for (final bookmark in bookmarks) {
        // 如果书籍名称或作者变化，添加书籍标题
        if (bookmark.bookName != lastName ||
            bookmark.bookAuthor != lastAuthor) {
          lastName = bookmark.bookName;
          lastAuthor = bookmark.bookAuthor;
          buffer.writeln('## ${bookmark.bookName} ${bookmark.bookAuthor}\n');
        }

        // 添加章节标题
        buffer.writeln('#### ${bookmark.chapterName}\n');

        // 添加原文
        buffer.writeln('###### 原文\n ${bookmark.bookText}\n');

        // 添加摘要
        buffer.writeln('###### 摘要\n ${bookmark.content}\n');
      }

      // 写入文件
      final file = File(filePath);
      await file.writeAsString(buffer.toString());

      AppLog().put('书签导出成功: $filePath');
    } catch (e) {
      AppLog().put('AllBookmark: 导出书签失败', error: e);
      rethrow;
    }
  }
}

/// Provider
final allBookmarkProvider =
    StateNotifierProvider<AllBookmarkViewModel, AllBookmarkState>(
      (ref) => AllBookmarkViewModel(),
    );
