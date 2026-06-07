import 'dart:async';
import 'dart:collection';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';

/// 加载更多状态（对应原项目 LoadMoreView 状态）
enum LoadMoreStatus { loading, noMore, error, hasMore }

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
  final LoadMoreStatus loadMoreStatus;

  const ExploreState({
    this.books = const [],
    this.isLoading = false,
    this.error,
    this.sourceUrl,
    this.exploreUrl,
    this.exploreName,
    this.page = 1,
    this.bookshelf = const {},
    this.loadMoreStatus = LoadMoreStatus.hasMore,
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
    LoadMoreStatus? loadMoreStatus,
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
      loadMoreStatus: loadMoreStatus ?? this.loadMoreStatus,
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

  /// 使用 LinkedHashSet 去重（对应原项目 `linkedSetOf<SearchBook>`）
  final LinkedHashSet<SearchBook> _books = LinkedHashSet<SearchBook>();

  /// 书架数据流订阅（对应原项目 init 中的 flowAll 收集）
  StreamSubscription<List<dynamic>>? _bookshelfSubscription;

  ExploreViewModel() : super(const ExploreState()) {
    _initBookshelfStream();
  }

  /// 使用 Stream 监听书架数据变化（对应原项目 init 中的 flowAll + mapLatest + collect）
  void _initBookshelfStream() {
    _bookshelfSubscription?.cancel();
    _bookshelfSubscription = _bookDao.flowAll().listen((books) {
      if (!mounted) return;
      // 构建书架标识集合（书名-作者、书名、bookUrl），对应原项目 Line 37-45
      final bookshelf = <String>{};
      for (final book in books) {
        if (book.author.isNotEmpty) {
          bookshelf.add('${book.name}-${book.author}');
        }
        bookshelf.add(book.name);
        bookshelf.add(book.bookUrl);
      }
      state = state.copyWith(bookshelf: bookshelf);
    });
  }

  @override
  void dispose() {
    _bookshelfSubscription?.cancel();
    super.dispose();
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

    _books.clear();

    state = state.copyWith(
      sourceUrl: sourceUrl,
      exploreUrl: exploreUrl,
      exploreName: exploreName,
      page: 1,
      books: [],
      loadMoreStatus: LoadMoreStatus.hasMore,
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

      // 使用 LinkedHashSet 去重（对应原项目 books.addAll(searchBooks)）
      _books.addAll(searchBooks);

      // 更新状态（对应原项目 Line 76-77）
      state = state.copyWith(
        isLoading: false,
        books: _books.toList(),
        // 成功后递增 page（对应原项目 Line 79: page++）
        page: state.page + 1,
        loadMoreStatus: searchBooks.isEmpty
            ? LoadMoreStatus.noMore
            : LoadMoreStatus.hasMore,
      );

      // 保存到数据库（对应原项目 Line 78）
      await _searchBookDao.insertSearchBook(searchBookList: searchBooks);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        loadMoreStatus: LoadMoreStatus.error,
      );
    }
  }

  /// 加载更多（对应原项目 explore 再次调用）
  Future<void> loadMore() async {
    if (state.isLoading) return;
    if (state.loadMoreStatus == LoadMoreStatus.noMore) return;

    state = state.copyWith(loadMoreStatus: LoadMoreStatus.loading);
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
