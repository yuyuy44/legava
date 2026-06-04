import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';
import 'package:legado_flutter/helpers/book/book_help.dart';

/// 章节换源状态（对应原项目 ChangeChapterSourceViewModel）
class ChangeChapterSourceState {
  final Book? book;
  final List<SearchBook> searchResults;
  final bool isLoading;
  final String? error;
  final int progress;
  final String progressText;
  final int chapterIndex;
  final String chapterTitle;
  final BookChapter? currentChapter;

  const ChangeChapterSourceState({
    this.book,
    this.searchResults = const [],
    this.isLoading = false,
    this.error,
    this.progress = 0,
    this.progressText = '',
    this.chapterIndex = 0,
    this.chapterTitle = '',
    this.currentChapter,
  });

  ChangeChapterSourceState copyWith({
    Book? book,
    List<SearchBook>? searchResults,
    bool? isLoading,
    String? error,
    int? progress,
    String? progressText,
    int? chapterIndex,
    String? chapterTitle,
    BookChapter? currentChapter,
  }) {
    return ChangeChapterSourceState(
      book: book ?? this.book,
      searchResults: searchResults ?? this.searchResults,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      progress: progress ?? this.progress,
      progressText: progressText ?? this.progressText,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      chapterTitle: chapterTitle ?? this.chapterTitle,
      currentChapter: currentChapter ?? this.currentChapter,
    );
  }
}

/// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel）
class ChangeChapterSourceViewModel
    extends StateNotifier<ChangeChapterSourceState> {
  final bookDao = appDb.bookDao;
  final bookSourceDao = appDb.bookSourceDao;
  final bookChapterDao = appDb.bookChapterDao;

  ChangeChapterSourceViewModel() : super(const ChangeChapterSourceState());

  /// 初始化章节信息（对应原项目 initData Line 18-26）
  Future<void> initChapter(String bookUrl, int chapterIndex) async {
    try {
      final book = await bookDao.getBook(bookUrl);
      if (book == null) {
        state = state.copyWith(error: '书籍不存在');
        return;
      }

      final chapter = await bookChapterDao.getChapterByIndex(
        bookUrl,
        chapterIndex,
      );

      state = state.copyWith(
        book: book,
        chapterIndex: chapterIndex,
        chapterTitle: chapter?.title ?? '',
        currentChapter: chapter,
      );

      // 开始搜索
      await _searchOtherSources(book);
    } catch (e) {
      state = state.copyWith(error: '初始化失败: $e');
      print('ChangeChapterSource: 初始化失败');
    }
  }

  /// 内部方法：搜索其他书源
  Future<void> _searchOtherSources(Book book) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // 获取所有启用的书源（排除当前书源）
      final allSources = await bookSourceDao.allEnabled;
      final otherSources = allSources
          .where((s) => s.bookSourceUrl != book.origin)
          .toList();

      if (otherSources.isEmpty) {
        state = state.copyWith(isLoading: false, error: '没有其他可用的书源');
        return;
      }

      final searchResults = <SearchBook>[];
      var completedCount = 0;

      // 并发搜索所有书源
      for (final source in otherSources) {
        try {
          // 调用 WebBook 搜索
          final results = await WebBook.searchBookAwait(
            source,
            book.name,
            shouldBreak: (size) => size > 0,
          ).timeout(const Duration(seconds: 30));

          // 过滤出匹配的作者
          final matchedResults = results.where((r) {
            return r.author.contains(book.author);
          }).toList();

          searchResults.addAll(matchedResults);

          completedCount++;
          state = state.copyWith(
            progress: completedCount,
            progressText: '$completedCount/${otherSources.length}',
            searchResults: List.from(searchResults),
          );
        } catch (e) {
          print('ChangeChapterSource: 搜索书源失败 - ${source.bookSourceName} - $e');
          completedCount++;
        }
      }

      state = state.copyWith(
        isLoading: false,
        searchResults: searchResults,
        progressText: '搜索完成，找到 ${searchResults.length} 个结果',
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '搜索失败: $e');
      print('ChangeChapterSource: 搜索异常');
    }
  }

  /// 重试搜索
  Future<void> retrySearch() async {
    final book = state.book;
    if (book != null) {
      await _searchOtherSources(book);
    }
  }

  /// 置顶书源（对应原项目 ChangeBookSourceViewModel.topSource）
  void topSource(SearchBook searchBook) {
    final results = List<SearchBook>.from(state.searchResults);
    results.remove(searchBook);
    results.insert(0, searchBook);
    state = state.copyWith(searchResults: results);
  }

  /// 置底书源（对应原项目 ChangeBookSourceViewModel.bottomSource）
  void bottomSource(SearchBook searchBook) {
    final results = List<SearchBook>.from(state.searchResults);
    results.remove(searchBook);
    results.add(searchBook);
    state = state.copyWith(searchResults: results);
  }

  /// 获取章节内容（对应原项目 getContent Line 28-44）
  Future<String?> getContent(
    Book book,
    BookChapter chapter,
    String? nextChapterUrl,
  ) async {
    try {
      final bookSource = await bookSourceDao.getBookSource(book.origin);
      if (bookSource == null) {
        throw Exception('书源不存在');
      }

      // 调用 WebBook.getContentAwait 获取章节内容
      final content = await WebBook.getContentAwait(
        bookSource,
        book,
        chapter,
        nextChapterUrl: nextChapterUrl,
        needSave: false,
      );

      return content;
    } catch (e) {
      print('ChangeChapterSource: 获取章节内容失败');
      rethrow;
    }
  }

  /// 替换章节内容（对应原项目 replaceContent）
  Future<void> replaceContent(String newContent) async {
    final book = state.book;
    final chapter = state.currentChapter;

    if (book == null || chapter == null) {
      state = state.copyWith(error: '书籍或章节不存在');
      return;
    }

    try {
      // 获取书源
      final bookSource = await bookSourceDao.getBookSource(book.origin);
      if (bookSource == null) {
        throw Exception('书源不存在');
      }

      // 1. 更新 BookChapter 的 url（指向新书源）
      final updatedChapter = chapter.copyWith(
        url: newContent, // 这里 newContent 实际上是新的章节 URL
      );
      await bookChapterDao.updateChapter(updatedChapter);

      // 2. 保存新的章节内容到缓存
      await BookHelp.saveContent(bookSource, book, updatedChapter, newContent);

      state = state.copyWith(isLoading: false, error: null);

      print('ChangeChapterSource: 章节内容替换成功');
    } catch (e) {
      state = state.copyWith(error: '替换内容失败: $e');
      print('ChangeChapterSource: 替换内容失败');
    }
  }
}

/// Provider
final changeChapterSourceProvider =
    StateNotifierProvider<
      ChangeChapterSourceViewModel,
      ChangeChapterSourceState
    >((ref) => ChangeChapterSourceViewModel());
