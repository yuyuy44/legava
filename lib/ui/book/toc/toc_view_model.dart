import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/data/entities/bookmark.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/constants/event_bus.dart' as event_bus;
import 'package:legado_flutter/models/local_book/local_book.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';
import 'package:legado_flutter/utils/event_bus_extensions.dart';
import 'package:file_selector/file_selector.dart';
import 'dart:io';
import 'dart:convert';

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

  bool _isReversed = false; // 是否倒序

  TocNotifier() : super(const TocState());

  /// 加载书籍和章节列表
  Future<void> loadBook(String bookUrl) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // 1. 加载书籍信息
      final book = await _bookDao.getBook(bookUrl);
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
      AppLog().put('Toc: 加载异常', error: e, toast: true);
    }
  }

  /// 刷新目录（对应原项目 upBookTocRule Line 38-53）
  Future<void> refreshToc() async {
    final book = state.book;
    if (book == null) return;

    state = state.copyWith(isLoading: true, error: null);

    try {
      List<BookChapter> newChapterList;

      if (book.isLocal) {
        // 本地书籍：重新解析文件获取章节列表（对应原项目 Line 41）
        AppLog().put('Toc: 刷新本地书籍目录 - ${book.name}');
        newChapterList = await LocalBookUtils.getChapterList(book);
      } else {
        // 在线书籍：从书源获取章节列表（对应原项目 BookInfoViewModel Line 233-260）
        AppLog().put('Toc: 刷新在线书籍目录 - ${book.name}');

        // 获取书源
        final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
        if (bookSource == null) {
          throw Exception('未找到书源');
        }

        // 调用 WebBook.getChapterListAwait 获取新章节列表
        newChapterList = await WebBook.getChapterListAwait(
          bookSource,
          book,
          runPreJs: false, // 目录页刷新不执行 preUpdateJs
        );

        // 更新书籍信息（书源可能会修改 bookUrl）
        await appDb.bookDao.updateBook(book: book);
      }

      // 删除旧的章节数据（对应原项目 Line 42 / BookInfoViewModel Line 250）
      await _chapterDao.deleteByBook(book.bookUrl);

      // 插入新的章节数据（对应原项目 Line 43 / BookInfoViewModel Line 251）
      await _chapterDao.insertChapter(chaptersList: newChapterList);

      // 通知 ReadBook 章节列表已更新（对应原项目 ReadBook.onChapterListUpdated(book) Line 45）
      // 通过 EventBus 发送通知，阅读页监听此事件后刷新章节列表
      eventBus.emit(event_bus.EventBus.upBookShelf, book.bookUrl);

      // 如果之前是倒序，保持倒序状态
      if (_isReversed) {
        newChapterList = newChapterList.reversed.toList();
      }

      // 更新状态
      state = state.copyWith(chapterList: newChapterList, isLoading: false);

      AppLog().put('Toc: 目录刷新成功 - ${newChapterList.length} 章');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '刷新失败: $e');
      AppLog().put('Toc: 刷新目录异常', error: e, toast: true);
    }
  }

  /// 倒序章节列表
  void reverseToc() {
    _isReversed = !_isReversed;
    final reversedList = state.chapterList.reversed.toList();
    // 倒序后重新计算当前章节索引（对应原项目 reverseToc 后 setResult 传递 durChapterIndex）
    int? newCurrentIndex = state.currentChapterIndex;
    if (newCurrentIndex != null && reversedList.isNotEmpty) {
      // 在反转后的列表中找到当前章节
      final originalIndex = newCurrentIndex;
      if (originalIndex < state.chapterList.length) {
        final currentChapter = state.chapterList[originalIndex];
        // 在反转列表中查找该章节的新索引
        for (int i = 0; i < reversedList.length; i++) {
          if (reversedList[i].bookUrl == currentChapter.bookUrl &&
              reversedList[i].title == currentChapter.title) {
            newCurrentIndex = i;
            break;
          }
        }
      }
    }
    state = state.copyWith(
      chapterList: reversedList,
      currentChapterIndex: newCurrentIndex,
    );
  }

  /// 更新书籍和目录规则（对应原项目 TocActivity.upBookAndToc Line 180-192）
  Future<void> upBookAndToc(Book book) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // 更新书籍信息
      await _bookDao.updateBook(book: book);

      // 刷新目录
      await refreshToc();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '更新目录失败: $e');
      AppLog().put('Toc: 更新目录异常', error: e, toast: true);
    }
  }

  /// 刷新章节列表显示（对应原项目 chapterListCallBack?.upChapterList）
  /// 用于切换"使用替换规则"或"加载字数"后刷新显示
  void refreshChapterDisplay() {
    // 触发 UI 重建（对应原项目 chapterListCallBack?.clearDisplayTitle() + upChapterList()）
    final currentList = List<BookChapter>.from(state.chapterList);
    state = state.copyWith(chapterList: currentList);
  }

  /// 搜索章节
  Future<void> searchChapters(String? key) async {
    final book = state.book;
    if (book == null) return;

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
      AppLog().put('Toc: 搜索章节异常', error: e, toast: true);
    }
  }

  /// 搜索书签
  Future<void> searchBookmarks(String? key) async {
    final book = state.book;
    if (book == null) return;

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
      AppLog().put('Toc: 搜索书签异常', error: e, toast: true);
    }
  }

  /// 更新书签列表（供 BookmarkFragment 使用）
  void updateBookmarkList(List<Bookmark> bookmarks) {
    state = state.copyWith(bookmarkList: bookmarks);
  }

  /// 更新章节列表（供 ChapterListFragment 使用）
  void updateChapterList(List<BookChapter> chapters) {
    state = state.copyWith(chapterList: chapters);
  }

  /// 清空搜索
  void clearSearch() {
    loadBook(state.book?.bookUrl ?? '');
  }

  /// 导出书签（对应原项目 saveBookmark / saveBookmarkMd Line 83-123）
  Future<void> exportBookmarks(BuildContext context, bool asMarkdown) async {
    final book = state.book;
    if (book == null || state.bookmarkList.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('没有可导出的书签')));
      return;
    }

    try {
      // 使用 file_selector 选择保存位置（对应原项目 treeUri）
      final fileName =
          'bookmark-${book.name} ${book.author}${asMarkdown ? '.md' : '.json'}';

      // 显示保存对话框
      final outputLocation = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: [
          XTypeGroup(
            label: asMarkdown ? 'Markdown' : 'JSON',
            extensions: [asMarkdown ? 'md' : 'json'],
          ),
        ],
      );

      if (outputLocation == null) {
        // 用户取消了选择
        return;
      }

      // 生成导出内容
      String content;
      if (asMarkdown) {
        // Markdown 格式（对应原项目 saveBookmarkMd Line 101-123）
        final buffer = StringBuffer();
        buffer.writeln('## ${book.name} ${book.author}\n');

        for (final bookmark in state.bookmarkList) {
          buffer.writeln('#### ${bookmark.chapterName}\n');
          buffer.writeln('###### 原文\n ${bookmark.bookText}\n');
          buffer.writeln('###### 摘要\n ${bookmark.content}\n');
        }

        content = buffer.toString();
      } else {
        // JSON 格式（对应原项目 saveBookmark Line 83-99）
        // 将书签列表转换为 JSON
        final bookmarksJson = state.bookmarkList
            .map((bookmark) => bookmark.toJson())
            .toList();

        content = JsonEncoder.withIndent('  ').convert({
          'bookName': book.name,
          'bookAuthor': book.author,
          'bookmarks': bookmarksJson,
        });
      }

      // 写入文件（使用 File API）
      final file = File(outputLocation.path);
      await file.writeAsString(content);

      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('导出成功')));

      AppLog().put('Toc: 导出书签成功 - $fileName');
    } catch (e) {
      AppLog().put('Toc: 导出书签失败', error: e, toast: true);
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

      await _bookmarkDao.insertBookmark(bookmark: bookmark);

      // 重新加载书签列表
      final bookmarkList = await _bookmarkDao.getByBook(book.name, book.author);
      state = state.copyWith(bookmarkList: bookmarkList);
    } catch (e) {
      AppLog().put('Toc: 添加书签失败', error: e, toast: true);
      rethrow;
    }
  }

  /// 删除书签
  Future<void> deleteBookmark(int time) async {
    try {
      // 根据 time 查找书签
      final bookmark = state.bookmarkList.firstWhere((b) => b.time == time);
      await _bookmarkDao.deleteBookmark(bookmark: bookmark);

      // 从列表中移除
      state = state.copyWith(
        bookmarkList: state.bookmarkList.where((b) => b.time != time).toList(),
      );
    } catch (e) {
      AppLog().put('Toc: 删除书签失败', error: e, toast: true);
      rethrow;
    }
  }
}

/// Toc Provider
final tocViewModelProvider = StateNotifierProvider<TocNotifier, TocState>(
  (ref) => TocNotifier(),
);
