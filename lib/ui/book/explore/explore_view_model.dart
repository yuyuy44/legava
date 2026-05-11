import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';

/// 发现页状态
class ExploreState {
  final List<SearchBook> books;
  final bool isLoading;
  final String? error;
  final String? sourceUrl;
  final String? exploreUrl;
  final String? exploreName;
  final int page;
  final Set<String> bookshelf; // 书架中的书籍标识集合

  const ExploreState({
    this.books = const [],
    this.isLoading = false,
    this.error,
    this.sourceUrl,
    this.exploreUrl,
    this.exploreName,
    this.page = 1,
    this.bookshelf = const {},
  });

  ExploreState copyWith({
    List<SearchBook>? books,
    bool? isLoading,
    String? error,
    String? sourceUrl,
    String? exploreUrl,
    String? exploreName,
    int? page,
    Set<String>? bookshelf,
  }) {
    return ExploreState(
      books: books ?? this.books,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      exploreUrl: exploreUrl ?? this.exploreUrl,
      exploreName: exploreName ?? this.exploreName,
      page: page ?? this.page,
      bookshelf: bookshelf ?? this.bookshelf,
    );
  }
}

/// 发现页 Notifier（对应原项目 ExploreShowViewModel）
class ExploreViewModel extends StateNotifier<ExploreState> {
  final _bookDao = appDb.bookDao;
  final _searchBookDao = appDb.searchBookDao;
  final _bookSourceDao = appDb.bookSourceDao;

  /// 当前书源
  dynamic _bookSource;

  ExploreViewModel() : super(const ExploreState()) {
    _loadBookshelf();
  }

  /// 加载书架数据（对应原项目 init 中的 flowAll 收集）
  Future<void> _loadBookshelf() async {
    try {
      final books = await _bookDao.getAll();

      // 构建书架标识集合（书名-作者、书名、bookUrl）
      final bookshelf = <String>{};
      for (final book in books) {
        if (book.author.isNotEmpty) {
          bookshelf.add('${book.name}-${book.author}');
        }
        bookshelf.add(book.name);
        bookshelf.add(book.bookUrl);
      }

      state = state.copyWith(bookshelf: bookshelf);
    } catch (e) {
      AppLog().put('Explore: 加载书架数据失败', error: e);
    }
  }

  /// 初始化 - 设置书源和发现 URL（对应原项目 initData Line 58-67）
  Future<void> init(
    String sourceUrl,
    String exploreUrl,
    String exploreName,
  ) async {
    // 获取书源
    if (_bookSource == null) {
      _bookSource = await _bookSourceDao.getBookSource(sourceUrl);
      if (_bookSource == null) {
        state = state.copyWith(error: '书源不存在');
        return;
      }
    }

    state = state.copyWith(
      sourceUrl: sourceUrl,
      exploreUrl: exploreUrl,
      exploreName: exploreName,
      page: 1,
      books: [],
    );

    await explore();
  }

  /// 执行发现搜索（对应原项目 explore Line 69-84）
  Future<void> explore() async {
    final sourceUrl = state.sourceUrl;
    final exploreUrl = state.exploreUrl;
    final bookSource = _bookSource;

    if (sourceUrl == null || exploreUrl == null || bookSource == null) {
      state = state.copyWith(error: '书源或发现 URL 为空');
      return;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      // 调用 WebBook.exploreBookAwait（对应原项目 Line 73）
      final searchBooks = await WebBook.exploreBookAwait(
        bookSource,
        exploreUrl,
        page: state.page,
      ).timeout(const Duration(seconds: 30)); // 超时保护（对应原项目 Line 74）

      // 添加到结果列表（使用 linkedSetOf 保持顺序，这里用 List 模拟）
      final updatedBooks = List<SearchBook>.from(state.books);
      for (final book in searchBooks) {
        // 避免重复添加（基于 bookUrl）
        if (!updatedBooks.any((b) => b.bookUrl == book.bookUrl)) {
          updatedBooks.add(book);
        }
      }

      // 更新状态（对应原项目 Line 76-77）
      state = state.copyWith(isLoading: false, books: updatedBooks);

      // 保存到数据库（对应原项目 Line 78）
      await _searchBookDao.insertAll(searchBooks);

      // 页码递增（对应原项目 Line 79）
      state = state.copyWith(page: state.page + 1);

      AppLog().put('Explore: 发现搜索成功，找到 ${searchBooks.length} 个结果');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '发现搜索失败: $e');
      AppLog().put('Explore: 发现搜索异常', error: e);
    }
  }

  /// 加载更多（增加页码并重新搜索）
  Future<void> loadMore() async {
    if (state.isLoading) return;

    state = state.copyWith(page: state.page + 1);
    await explore();
  }

  /// 检查书籍是否在书架中（对应原项目 isInBookShelf）
  bool isInBookshelf(SearchBook book) {
    final name = book.name;
    final author = book.author;
    final bookUrl = book.bookUrl;

    final key = author.isNotEmpty ? '$name-$author' : name;

    return state.bookshelf.contains(key) || state.bookshelf.contains(bookUrl);
  }
}

/// Explore ViewModel Provider
final exploreViewModelProvider =
    StateNotifierProvider<ExploreViewModel, ExploreState>(
      (ref) => ExploreViewModel(),
    );
