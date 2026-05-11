import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/data/entities/bookmark.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'dart:io';

/// 目录页状态
class TocState {
  final Book? book;
  final List<BookChapter> chapterList;
  final List<Bookmark> bookmarkList;
  final bool isLoading;
  final String? error;
  final int? currentChapterIndex;

  const TocState({
    this.book,
    this.chapterList = const [],
    this.bookmarkList = const [],
    this.isLoading = false,
    this.error,
    this.currentChapterIndex,
  });

  TocState copyWith({
    Book? book,
    List<BookChapter>? chapterList,
    List<Bookmark>? bookmarkList,
    bool? isLoading,
    String? error,
    int? currentChapterIndex,
  }) {
    return TocState(
      book: book ?? this.book,
      chapterList: chapterList ?? this.chapterList,
      bookmarkList: bookmarkList ?? this.bookmarkList,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      currentChapterIndex: currentChapterIndex ?? this.currentChapterIndex,
    );
  }
}

/// 目录页 Notifier（对应原项目 TocViewModel）
class TocNotifier extends StateNotifier<TocState> {
  final _bookDao = appDb.bookDao;
  final _chapterDao = appDb.bookChapterDao;
  final _bookmarkDao = appDb.bookmarkDao;

  String? _searchKey; // 搜索关键词
  bool _isReversed = false; // 是否倒序

  TocNotifier() : super(const TocState());

  /// 加载书籍和章节列表
  Future<void> loadBook(String bookUrl) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // 1. 加载书籍信息
      final book = await _bookDao.getByUrl(bookUrl);
      if (book == null) {
        state = state.copyWith(isLoading: false, error: '未找到书籍');
        AppLog().put('Toc: 未找到书籍 - bookUrl: $bookUrl');
        return;
      }

      // 2. 加载章节列表
      List<BookChapter> chapterList = await _chapterDao.getChapterList(bookUrl);

      // 如果之前是倒序，保持倒序状态
      if (_isReversed) {
        chapterList = chapterList.reversed.toList();
      }

      // 3. 加载书签列表
      final bookmarkList = await _bookmarkDao.getByBook(book.name, book.author);

      state = state.copyWith(
        book: book,
        chapterList: chapterList,
        bookmarkList: bookmarkList,
        currentChapterIndex: book.durChapterIndex,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '加载失败: $e');
      AppLog().put('Toc: 加载异常', error: e);
    }
  }

  /// 刷新目录
  Future<void> refreshToc() async {
    final book = state.book;
    if (book == null) return;

    state = state.copyWith(isLoading: true, error: null);

    try {
      // TODO: 实现目录刷新逻辑（本地书籍重新解析，在线书籍从书源获取）
      // 这里暂时重新从数据库加载
      List<BookChapter> chapterList = await _chapterDao.getChapterList(
        book.bookUrl,
      );

      // 如果之前是倒序，保持倒序状态
      if (_isReversed) {
        chapterList = chapterList.reversed.toList();
      }

      state = state.copyWith(chapterList: chapterList, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '刷新失败: $e');
      AppLog().put('Toc: 刷新目录异常', error: e);
    }
  }

  /// 倒序章节列表
  void reverseToc() {
    _isReversed = !_isReversed;
    final reversedList = state.chapterList.reversed.toList();
    state = state.copyWith(chapterList: reversedList);
  }

  /// 搜索章节
  Future<void> searchChapters(String? key) async {
    final book = state.book;
    if (book == null) return;

    _searchKey = key;
    state = state.copyWith(isLoading: true);

    try {
      List<BookChapter> chapterList;
      if (key == null || key.isEmpty) {
        // 清空搜索，加载所有章节
        chapterList = await _chapterDao.getChapterList(book.bookUrl);
      } else {
        // 搜索章节
        final end = book.simulatedTotalChapterNum() - 1;
        chapterList = await _chapterDao.searchWithRange(
          book.bookUrl,
          key,
          0,
          end,
        );
      }

      // 如果之前是倒序，保持倒序状态
      if (_isReversed) {
        chapterList = chapterList.reversed.toList();
      }

      state = state.copyWith(chapterList: chapterList, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '搜索失败: $e');
      AppLog().put('Toc: 搜索章节异常', error: e);
    }
  }

  /// 搜索书签
  Future<void> searchBookmarks(String? key) async {
    final book = state.book;
    if (book == null) return;

    _searchKey = key;
    state = state.copyWith(isLoading: true);

    try {
      List<Bookmark> bookmarkList;
      if (key == null || key.isEmpty) {
        // 清空搜索，加载所有书签
        bookmarkList = await _bookmarkDao.getByBook(book.name, book.author);
      } else {
        // 搜索书签
        bookmarkList = await _bookmarkDao.search(book.name, book.author, key);
      }

      state = state.copyWith(bookmarkList: bookmarkList, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '搜索失败: $e');
      AppLog().put('Toc: 搜索书签异常', error: e);
    }
  }

  /// 清空搜索
  void clearSearch() {
    _searchKey = null;
    loadBook(state.book?.bookUrl ?? '');
  }

  /// 打开章节并返回结果（对应原项目 setResult + finish）
  void openChapter(int index, int chapterPos) {
    // TODO: 通过回调或路由参数返回结果给调用方
    // 这里只是跳转到指定章节
    state = state.copyWith(currentChapterIndex: index);
  }

  /// 导出书签（对应原项目 saveBookmark / saveBookmarkMd）
  Future<void> exportBookmarks(BuildContext context, bool asMarkdown) async {
    final book = state.book;
    if (book == null || state.bookmarkList.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('没有可导出的书签')));
      return;
    }

    try {
      // TODO: 使用 file_picker 选择保存位置
      // 这里先保存到应用文档目录
      final directory = Directory.systemTemp;
      final fileName = '${book.name}_书签${asMarkdown ? '.md' : '.txt'}';
      final file = File('${directory.path}/$fileName');

      final buffer = StringBuffer();
      if (asMarkdown) {
        buffer.writeln('# ${book.name} - 书签\n');
      }

      for (final bookmark in state.bookmarkList) {
        if (asMarkdown) {
          buffer.writeln('## ${bookmark.chapterName}');
          buffer.writeln('- 章节索引: ${bookmark.chapterIndex + 1}');
          buffer.writeln('- 阅读位置: ${bookmark.chapterPos}');
          buffer.writeln('');
        } else {
          buffer.writeln('章节: ${bookmark.chapterName}');
          buffer.writeln(
            '位置: 第${bookmark.chapterIndex + 1}章 · 第${bookmark.chapterPos}字',
          );
          buffer.writeln('');
        }
      }

      await file.writeAsString(buffer.toString());

      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已导出到: ${file.path}')));
    } catch (e) {
      AppLog().put('Toc: 导出书签失败', error: e);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
    }
  }

  /// 跳转到指定章节
  void jumpToChapter(int index) {
    if (index < 0 || index >= state.chapterList.length) return;

    state = state.copyWith(currentChapterIndex: index);
  }

  /// 添加书签
  Future<void> addBookmark(BookChapter chapter, int pageIndex) async {
    final book = state.book;
    if (book == null) return;

    try {
      final bookmark = Bookmark(
        bookName: book.name,
        bookAuthor: book.author,
        chapterIndex: chapter.index,
        chapterPos: pageIndex,
        chapterName: chapter.title,
      );

      await _bookmarkDao.insert(bookmark);

      // 重新加载书签列表
      final bookmarkList = await _bookmarkDao.getByBook(book.name, book.author);
      state = state.copyWith(bookmarkList: bookmarkList);
    } catch (e) {
      AppLog().put('Toc: 添加书签失败', error: e);
      rethrow;
    }
  }

  /// 删除书签
  Future<void> deleteBookmark(int time) async {
    try {
      // 根据 time 查找书签
      final bookmark = state.bookmarkList.firstWhere((b) => b.time == time);
      await _bookmarkDao.delete(bookmark);

      // 从列表中移除
      state = state.copyWith(
        bookmarkList: state.bookmarkList.where((b) => b.time != time).toList(),
      );
    } catch (e) {
      AppLog().put('Toc: 删除书签失败', error: e);
      rethrow;
    }
  }
}

/// Toc Provider
final tocViewModelProvider = StateNotifierProvider<TocNotifier, TocState>(
  (ref) => TocNotifier(),
);
