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

  /// 发现列表短时缓存（同源 + 同分类）
  ///
  /// 有的书源（如番茄漫画）的发现规则要发一条**同步** HTTP（`jv.ajax`），
  /// 而 JS 求值跑在 UI isolate 上，这 1 秒左右界面是冻结的。3 分钟内
  /// 重复进入同一分类直接复用上次结果，避免反复冻结。
  static final Map<String, _ExploreCacheEntry> _exploreCache = {};

  /// 缓存有效期
  static const Duration _exploreCacheTtl = Duration(minutes: 3);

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
    // 因此延迟到下一个 microtask 执行（时序上仍在首帧之前）。
    //
    // 注意：这里是 autoDispose provider，用户快速返回时 microtask 可能
    // 在 dispose 之后才跑，_initBookshelfStream 内部必须先判 ref.mounted。
    unawaited(
      Future.microtask(() {
        if (!ref.mounted) return;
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
    // _bookDao 走 ref.read，provider 已销毁时会抛 UnmountedRefException
    if (!ref.mounted) return;
    unawaited(_bookshelfSubscription?.cancel());
    final Stream<List<b.Book>> stream;
    try {
      stream = _bookDao.flowAll();
    } catch (e) {
      // 数据库尚未初始化（启动早期 / 后台 isolate）时不要让发现页崩掉
      AppLog().put('发现页初始化书架监听失败\n$e', error: e);
      return;
    }
    _bookshelfSubscription = stream.listen(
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
    // 页面在首帧回调执行前就退出时，provider 已销毁，直接放弃
    if (!ref.mounted) return;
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
      // 查询期间页面可能已退出（autoDispose）→ 不能再写 state
      if (!ref.mounted) return;
      if (_bookSource == null) {
        // 对齐上游 initData：书源取不到时同样把错误交给 LoadMoreView
        //（errorLiveData），而不是整页提示
        state = state.copyWith(
          error: AppI18n.t('source_not_exists'),
          loadMoreStatus: LoadMoreStatus.error,
        );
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

    // 命中短时缓存：直接用上次结果，不再发那条会冻住 UI 的同步请求
    final cacheKey = '$sourceUrl|$exploreUrl';
    final cached = _exploreCache[cacheKey];
    if (cached != null &&
        DateTime.now().difference(cached.time) < _exploreCacheTtl) {
      _books.addAll(cached.books);
      state = state.copyWith(
        books: _books.toList(),
        page: cached.page,
        loadMoreStatus: LoadMoreStatus.hasMore,
      );
      return;
    }

    await explore();
  }

  /// 执行发现搜索（对应原项目 explore Line 69-84）
  Future<void> explore() async {
    if (!ref.mounted) return;
    final sourceUrl = state.sourceUrl;
    final exploreUrl = state.exploreUrl;
    final bookSource = _bookSource;

    if (sourceUrl == null || exploreUrl == null || bookSource == null) {
      state = state.copyWith(
        error: AppI18n.t('source_or_explore_url_empty'),
        loadMoreStatus: LoadMoreStatus.error,
      );
      return;
    }

    // 重新请求时页脚回到加载态（对应上游 scrollToBottom/重试里的
    // loadMoreView.hasMore() → startLoad），否则重试期间仍显示上一次的错误文案
    state = state.copyWith(
      isLoading: true,
      loadMoreStatus: LoadMoreStatus.loading,
    );

    try {
      // 调用 WebBook.exploreBookAwait（对应原项目 Line 73）
      // 对应原项目 `.timeout(if (BuildConfig.DEBUG) 0L else 30000L)`：
      // Android debug 有 logcat，不设超时便于调试书源。
      //
      // 但桌面端 debug 就是实际使用形态：站点响应慢或连接被卡住时，
      // 没有超时就是**无限转圈**（实测 58小说网 m.xbfdc.net 偶发一直不返回）。
      // 按平台差异给 debug 一个更长的兜底（120s），不再是无限等待；
      // release 仍是 30s，与上游一致。
      const int timeoutSeconds = kDebugMode ? 120 : 30;
      Future<List<SearchBook>> exploreFuture = WebBook.exploreBookAwait(
        bookSource,
        exploreUrl,
        page: state.page,
      );
      exploreFuture = exploreFuture.timeout(
        const Duration(seconds: timeoutSeconds),
      );
      final searchBooks = await exploreFuture;

      // 请求期间页面可能已退出（用户返回 / 切换分类导致旧实例 dispose）：
      // 此时 state 与 ref 都不可再访问，直接丢弃本次结果。
      if (!ref.mounted) return;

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

      // 写回短时缓存（同源 + 同分类）
      final key = '${state.sourceUrl}|${state.exploreUrl}';
      _exploreCache[key] = _ExploreCacheEntry(
        books: List<SearchBook>.of(_books),
        page: state.page,
        time: DateTime.now(),
      );
    } on TimeoutException {
      // 超时不打印堆栈（堆栈对用户无意义），给一句明确的「加载超时」
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: AppI18n.t('load_over_time'),
        loadMoreStatus: LoadMoreStatus.error,
      );
    } catch (e, stackTrace) {
      // 对齐原项目 ExploreShowViewModel.kt Line 80-83:
      //   onError { it.printOnDebug(); errorLiveData.postValue(it.stackTraceStr) }
      // 原项目 onError 使用 `printOnDebug()` (DEBUG 模式下输出)，**不**调用 `AppLog.put`
      // Flutter 端通过 debugPrint 仅在 DEBUG 模式下输出，对齐原项目行为
      if (kDebugMode) {
        debugPrint('发现页加载失败 书源:${_bookSource?.bookSourceName}\n$stackTrace');
      }
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        // 对应原项目 errorLiveData.postValue(it.stackTraceStr)：
        // 弹窗正文是完整错误（消息 + 堆栈），不是仅消息一行
        error: '$e\n$stackTrace',
        loadMoreStatus: LoadMoreStatus.error,
      );
    }
  }

  /// 加载更多（对应原项目 explore 再次调用）
  Future<void> loadMore() async {
    if (!ref.mounted) return;
    if (state.isLoading) return;
    if (state.loadMoreStatus == LoadMoreStatus.noMore) return;

    state = state.copyWith(loadMoreStatus: LoadMoreStatus.loading);
    await explore();
  }

  /// 检查书籍是否在书架中（对应原项目 isInBookShelf）
  ///
  /// 读 `state` 同样要求 provider 存活：列表项在页面退出动画期间仍可能
  /// 被 build 一次，此时直接返回 false 而不是抛 UnmountedRefException。
  bool isInBookshelf(SearchBook book) {
    if (!ref.mounted) return false;
    final name = book.name;
    final author = book.author;
    final bookUrl = book.bookUrl;

    final key = author.isNotEmpty ? '$name-$author' : name;

    return state.bookshelf.contains(key) || state.bookshelf.contains(bookUrl);
  }

  /// 已加载的书籍列表（对应原项目 getLoadedBooks）
  List<SearchBook> getLoadedBooks() =>
      ref.mounted ? List<SearchBook>.of(state.books) : const <SearchBook>[];

  /// 把已加载的发现结果批量加入书架
  /// （对应原项目 ExploreShowViewModel.addLoadedBooksToShelf）
  ///
  /// 纯逻辑在 `SearchBookShelfHelp.addLoadedBooksToShelf`（带 [ShelfStore]
  /// 抽象，可单测），这里只提供 AppDb 实现的 Store。
  Future<shelf_help.AddToShelfResult> addLoadedBooksToShelf(
    List<SearchBook> books,
  ) {
    // _bookDao 走 ref.read：provider 已销毁时不能访问，
    // 直接返回「全部跳过」而不是抛 UnmountedRefException。
    if (!ref.mounted) {
      return Future.value(
        shelf_help.AddToShelfResult(total: books.length, added: 0),
      );
    }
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

/// 发现列表缓存条目
class _ExploreCacheEntry {
  const _ExploreCacheEntry({
    required this.books,
    required this.page,
    required this.time,
  });

  final List<SearchBook> books;
  final int page;
  final DateTime time;
}
