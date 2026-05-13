import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/helpers/book/book_help.dart'; // BookHelp
import 'package:legado_flutter/helpers/book/content_processor.dart'; // ContentProcessor
import 'search_result.dart';

/// 全文搜索状态
class SearchContentState {
  final Book? book;
  final List<SearchResult> searchResults;
  final bool isLoading;
  final String? error;
  final int searchResultCounts;
  final String lastQuery;
  final bool replaceEnabled; // 是否启用替换规则（对应原项目 Line 24）

  const SearchContentState({
    this.book,
    this.searchResults = const [],
    this.isLoading = false,
    this.error,
    this.searchResultCounts = 0,
    this.lastQuery = '',
    this.replaceEnabled = false,
  });

  SearchContentState copyWith({
    Book? book,
    List<SearchResult>? searchResults,
    bool? isLoading,
    String? error,
    int? searchResultCounts,
    String? lastQuery,
    bool? replaceEnabled,
  }) {
    return SearchContentState(
      book: book ?? this.book,
      searchResults: searchResults ?? this.searchResults,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      searchResultCounts: searchResultCounts ?? this.searchResultCounts,
      lastQuery: lastQuery ?? this.lastQuery,
      replaceEnabled: replaceEnabled ?? this.replaceEnabled,
    );
  }
}

/// 全文搜索 Notifier（对应原项目 SearchContentViewModel）
class SearchContentNotifier extends StateNotifier<SearchContentState> {
  final _bookDao = appDb.bookDao;
  final _bookChapterDao = appDb.bookChapterDao;

  SearchContentNotifier() : super(const SearchContentState());

  /// 初始化书籍（对应原项目 initBook Line 26-36）
  Future<void> initBook(String bookUrl) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final book = await _bookDao.getByUrl(bookUrl);
      if (book == null) {
        state = state.copyWith(isLoading: false, error: '书籍不存在');
        return;
      }

      state = state.copyWith(book: book, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '初始化失败: $e');
      AppLog().put('SearchContent: 初始化失败', error: e);
    }
  }

  /// 搜索章节内容（对应原项目 searchChapter Line 38-72）
  Future<List<SearchResult>> searchChapter(
    String query,
    BookChapter chapter,
  ) async {
    final book = state.book;
    if (book == null) return [];

    try {
      // 1. 获取章节内容（对应原项目 Line 45: BookHelp.getContent）
      final chapterContent = await BookHelp.getContent(book, chapter);
      if (chapterContent == null || chapterContent.isEmpty) {
        return [];
      }

      // 2. 应用内容处理器（对应原项目 Line 48-50: ContentProcessor.getContent）
      final processor = ContentProcessor.get(book);
      final bookContent = processor.getContent(
        book,
        chapter,
        chapterContent,
        includeTitle: false,
        useReplace: state.replaceEnabled,
      );

      // 3. 将 BookContent 的 contents 列表转换为字符串
      final content = bookContent.contents.join('\n');

      // 4. 搜索关键词在内容中的位置
      final positions = searchPosition(content, query);
      if (positions.isEmpty) {
        return [];
      }

      // 5. 构建搜索结果
      final results = <SearchResult>[];
      for (final queryIndexInChapter in positions) {
        final pair = getResultAndQueryIndex(
          content,
          queryIndexInChapter,
          query,
        );
        final queryIndexInResult = pair.first;
        final resultText = pair.second;

        results.add(
          SearchResult(
            resultCountWithinChapter: positions.length,
            resultText: resultText,
            chapterTitle: chapter.title,
            query: query,
            chapterIndex: chapter.index,
            queryIndexInResult: queryIndexInResult,
            queryIndexInChapter: queryIndexInChapter,
          ),
        );
      }

      return results;
    } catch (e) {
      AppLog().put('SearchContent: 搜索章节失败', error: e);
      return [];
    }
  }

  /// 搜索位置（对应原项目 searchPosition Line 74-83）
  List<int> searchPosition(String content, String pattern) {
    final positions = <int>[];
    var index = content.indexOf(pattern);
    while (index >= 0) {
      positions.add(index);
      index = content.indexOf(pattern, index + pattern.length);
    }
    return positions;
  }

  /// 获取结果和查询索引（对应原项目 getResultAndQueryIndex Line 85-106）
  Pair<int, String> getResultAndQueryIndex(
    String content,
    int queryIndexInContent,
    String query,
  ) {
    // 左右移动20个字符，构建关键词周边文字
    const length = 20;
    var po1 = queryIndexInContent - length;
    var po2 = queryIndexInContent + query.length + length;

    if (po1 < 0) po1 = 0;
    if (po2 > content.length) po2 = content.length;

    final queryIndexInResult = queryIndexInContent - po1;
    final newText = content.substring(po1, po2);

    return Pair(queryIndexInResult, newText);
  }

  /// 执行全文搜索
  Future<void> searchContent(String query) async {
    final book = state.book;
    if (book == null) {
      state = state.copyWith(error: '书籍未初始化');
      return;
    }

    state = state.copyWith(
      isLoading: true,
      error: null,
      lastQuery: query,
      searchResultCounts: 0,
      searchResults: [],
    );

    try {
      // 获取所有章节
      final chapters = await _bookChapterDao.getChapterList(book.bookUrl);

      final allResults = <SearchResult>[];
      var resultCount = 0;

      // 遍历所有章节进行搜索
      for (final chapter in chapters) {
        final chapterResults = await searchChapter(query, chapter);
        allResults.addAll(chapterResults);
        resultCount += chapterResults.length;
      }

      state = state.copyWith(
        isLoading: false,
        searchResults: allResults,
        searchResultCounts: resultCount,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '搜索失败: $e');
      AppLog().put('SearchContent: 全文搜索失败', error: e);
    }
  }
}

/// 辅助类：模拟 Kotlin 的 Pair
class Pair<A, B> {
  final A first;
  final B second;

  const Pair(this.first, this.second);
}

/// Provider
final searchContentViewModelProvider =
    StateNotifierProvider<SearchContentNotifier, SearchContentState>(
      (ref) => SearchContentNotifier(),
    );
