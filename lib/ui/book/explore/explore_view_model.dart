import 'dart:async';
import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart' as b;
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/helpers/book/search_book_shelf_help.dart'
    as shelf_help; // addLoadedBooksToShelf, ShelfStore
import 'package:legava/view_models/web_book.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/dao/book_source_dao.dart';
import 'package:legava/data/dao/search_book_dao.dart';
part 'explore_view_model.g.dart';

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

  /// 书架数据更新版本号（对应原项目 upAdapterLiveData）
  ///
  /// 当书架数据变化时递增，UI 可据此进行局部刷新（仅更新 isInBookshelf 标记），
  /// 而非重建整个列表。对应原项目 ExploreShowViewModel.upAdapterLiveData.postValue("isInBookshelf")
  final int bookshelfVersion;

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
    this.bookshelfVersion = 0,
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
    int? bookshelfVersion,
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
      bookshelfVersion: bookshelfVersion ?? this.bookshelfVersion,
    );
  }
}

/// 发现页 Notifier（对应原项目 ExploreShowViewModel）
///
/// 改为 family：以 (sourceUrl, exploreUrl) 为 key，不同书源或不同发现分类
/// 各自持有独立实例。原先单实例会缓存 `_bookSource`，切到另一个书源的
/// 发现分类时若不重新获取，就会**用 A 书源去请求 B 的 exploreUrl**；
/// 改为 family 后该缓存随实例隔离，天然不会跨条目复用。
/// autoDispose 使页面关闭即释放。
@Riverpod()
class ExploreViewModel extends _$ExploreViewModel {
  /// family 参数：书源地址与发现分类地址
  late final String _sourceUrl;
  late final String _exploreUrl;

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookDao get _bookDao => _appDb.bookDao;
  SearchBookDao get _searchBookDao => _appDb.searchBookDao;
  BookSourceDao get _bookSourceDao => _appDb.bookSourceDao;

  /// 当前书源
  dynamic _bookSource;

  /// 使用 LinkedHashSet 去重（对应原项目 `linkedSetOf<SearchBook>`）
  final LinkedHashSet<SearchBook> _books = LinkedHashSet<SearchBook>();

  /// 书架数据流订阅（对应原项目 init 中的 flowAll 收集）
  StreamSubscription<List<dynamic>>? _bookshelfSubscription;

  @override
  ExploreState build(String sourceUrl, String exploreUrl) {
    _sourceUrl = sourceUrl;
    _exploreUrl = exploreUrl;
    // 初始化逻辑原本在构造函数里；Notifier 在 build() 期间不允许读写 state，
    // 因此延迟到下一个 microtask 执行（时序上仍在首帧之前）
    unawaited(
      Future.microtask(() {
        _initBookshelfStream();
      }),
    );

    ref.onDispose(() {
      unawaited(_bookshelfSubscription?.cancel());
    });
    return const ExploreState();
  }

  /// 使用 Stream 监听书架数据变化（对应原项目 init 中的 flowAll + mapLatest + collect）
  ///
  /// 对齐原项目 ExploreShowViewModel.kt Line 35-56:
  /// ```kotlin
  /// execute {
  ///     appDb.bookDao.flowAll().mapLatest { ... }.catch {
  ///         AppLog.put("发现列表界面获取书籍数据失败\n${it.localizedMessage}", it)
  ///     }.collect { ... }
  /// }.onError {
  ///     AppLog.put("加载书架数据失败", it)
  /// }
  /// ```
  void _initBookshelfStream() {
    unawaited(_bookshelfSubscription?.cancel());
    _bookshelfSubscription = _bookDao.flowAll().listen(
      (books) {
        if (!ref.mounted) return;
        // 构建书架标识集合（书名-作者、书名、bookUrl），对应原项目 Line 37-45
        // 过滤掉不在书架上的书籍（对应原项目 books.filterNot { it.isNotShelf }）
        final bookshelf = <String>{};
        for (final book in books) {
          if (!book.isNotShelf) {
            if (book.author.isNotEmpty) {
              bookshelf.add('${book.name}-${book.author}');
            }
            bookshelf.add(book.name);
            bookshelf.add(book.bookUrl);
          }
        }
        // 对应原项目 upAdapterLiveData.postValue("isInBookshelf")
        // 通过递增 bookshelfVersion 通知 UI 局部刷新 isInBookshelf 标记
        state = state.copyWith(
          bookshelf: bookshelf,
          bookshelfVersion: state.bookshelfVersion + 1,
        );
      },
      onError: (e) {
        // 对应原项目 Line 46-47: .catch { AppLog.put("发现列表界面获取书籍数据失败\n${it.localizedMessage}", it) }
        if (!ref.mounted) return;
        AppLog().put('发现列表界面获取书籍数据失败\n${e.toString()}', error: e);
      },
    );
  }

  /// 初始化 - 设置书源和发现 URL（对应原项目 initData Line 58-67）
  Future<void> init(String exploreName) async {
    final sourceUrl = _sourceUrl;
    final exploreUrl = _exploreUrl;
    // 获取书源
    //
    // 不能只判 `_bookSource == null`：本 Notifier 是 keepAlive，
    // 缓存的书源不会随页面切换失效。先看 A 书源的发现页、再看 B 书源的，
    // 若沿用缓存就会**用 A 书源去请求 B 的 exploreUrl**，结果完全错误。
    // 故 sourceUrl 变化时必须重新获取。
    if (_bookSource == null || _bookSource!.bookSourceUrl != sourceUrl) {
      _bookSource = await _bookSourceDao.getBookSource(sourceUrl);
      if (_bookSource == null) {
        state = state.copyWith(error: AppI18n.t('source_not_exists'));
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
      isLoading: false,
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
      state = state.copyWith(error: AppI18n.t('source_or_explore_url_empty'));
      return;
    }

    state = state.copyWith(isLoading: true);

    try {
      // 调用 WebBook.exploreBookAwait（对应原项目 Line 73）
      // 条件超时（对应原项目 Line 74: .timeout(if (BuildConfig.DEBUG) 0L else 30000L)）
      // debug 模式不超时，release 模式 30 秒超时
      Future<List<SearchBook>> exploreFuture = WebBook.exploreBookAwait(
        bookSource,
        exploreUrl,
        page: state.page,
      );
      if (!kDebugMode) {
        exploreFuture = exploreFuture.timeout(const Duration(seconds: 30));
      }
      final searchBooks = await exploreFuture;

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
    } catch (e, stackTrace) {
      // 对齐原项目 ExploreShowViewModel.kt Line 80-83:
      //   onError { it.printOnDebug(); errorLiveData.postValue(it.stackTraceStr) }
      // 原项目 onError 使用 `printOnDebug()` (DEBUG 模式下输出)，**不**调用 `AppLog.put`
      // Flutter 端通过 debugPrint 仅在 DEBUG 模式下输出，对齐原项目行为
      if (kDebugMode) {
        debugPrint('发现页加载失败 书源:${_bookSource?.bookSourceName}\n$stackTrace');
      }
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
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

  /// 已加载的书籍列表（对应原项目 getLoadedBooks）
  List<SearchBook> getLoadedBooks() => List<SearchBook>.of(state.books);

  /// 把已加载的发现结果批量加入书架
  /// （对应原项目 ExploreShowViewModel.addLoadedBooksToShelf）
  ///
  /// 纯逻辑在 `SearchBookShelfHelp.addLoadedBooksToShelf`（带 [ShelfStore]
  /// 抽象，可单测），这里只提供 AppDb 实现的 Store。
  Future<shelf_help.AddToShelfResult> addLoadedBooksToShelf(
    List<SearchBook> books,
  ) {
    // 成员方法与顶层函数同名，成员会遮蔽顶层；用前缀显式走顶层函数
    // （对应原项目 SearchBookShelfHelp.addLoadedBooksToShelf）
    return shelf_help.addLoadedBooksToShelf(books, _AppShelfStore(_bookDao));
  }
}

/// AppDb 版 [shelf_help.ShelfStore]（对应原项目 SearchBookShelfHelp.AppStore）
class _AppShelfStore implements shelf_help.ShelfStore {
  const _AppShelfStore(this._dao);

  final BookDao _dao;

  @override
  Future<int> get minOrder => _dao.minOrder;

  @override
  Future<b.Book?> getBookByNameAuthor(String name, String author) =>
      _dao.getBookByNameAuthor(name, author);

  @override
  Future<b.Book?> getBookByUrl(String bookUrl) => _dao.getBook(bookUrl);

  @override
  Future<void> update(b.Book book) => _dao.updateBook(book: book);

  @override
  Future<bool> insertIgnore(b.Book book) async {
    // legava 的 BookDao 没有 insertIgnore。调用方（纯逻辑）已按
    // (书名,作者) 与 bookUrl 查过重，走到这里说明库里没有；
    // 用 insertBook（insertOrReplace）等价落库。
    await _dao.insertBook(book: book);
    return true;
  }
}
