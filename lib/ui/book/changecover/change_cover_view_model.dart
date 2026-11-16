import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:collection/collection.dart'; // firstOrNull
import 'package:legava/constants/app_const.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/view_models/web_book.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/book_source_dao.dart';
import 'package:legava/data/dao/search_book_dao.dart';

part 'change_cover_view_model.g.dart';

/// 封面更换状态
class ChangeCoverState {
  /// 封面列表（包含默认封面作为第一项，对应原项目 defaultCover + searchBooks）
  final List<SearchBook> searchBooks;
  final bool isSearching;
  final String? error;
  final String bookName;
  final String bookAuthor;

  const ChangeCoverState({
    this.searchBooks = const [],
    this.isSearching = false,
    this.error,
    this.bookName = '',
    this.bookAuthor = '',
  });

  ChangeCoverState copyWith({
    List<SearchBook>? searchBooks,
    bool? isSearching,
    String? error,
    String? bookName,
    String? bookAuthor,
  }) {
    return ChangeCoverState(
      searchBooks: searchBooks ?? this.searchBooks,
      isSearching: isSearching ?? this.isSearching,
      error: error,
      bookName: bookName ?? this.bookName,
      bookAuthor: bookAuthor ?? this.bookAuthor,
    );
  }
}

/// 封面更换 Notifier（对应原项目 ChangeCoverViewModel）
///
/// 原项目关键逻辑:
///   - dataFlow = callbackFlow, 先从 DB 加载 searchBookDao.getEnableHasCover(name, author)
///   - defaultCover = listOf(SearchBook(originName="默认封面", coverUrl="use_default_cover"))
///   - 发送数据: defaultCover + searchBooks.sortedBy { it.originOrder }
///   - searchSuccess 回调: 检查 !contains 后 add + trySend
///   - startSearch: stopSearch -> searchBooks.clear -> upAdapter -> allEnabledPart -> search
///   - search(source): coverUrl 规则检查 -> searchBookAwait(shouldBreak={it>0}).firstOrNull()
///                     -> name/author 匹配 + coverUrl 非空 -> insert + searchSuccess
///   - threadCount = min(AppConfig.threadCount, MAX_THREAD)
@Riverpod()
class ChangeCoverViewModel extends _$ChangeCoverViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  SearchBookDao get _searchBookDao => _appDb.searchBookDao;
  BookSourceDao get _bookSourceDao => _appDb.bookSourceDao;

  /// 当前搜索任务（用于支持取消）
  Completer<void>? _searchCompleter;

  /// 实际搜索结果（不含默认封面，对应原项目 searchBooks: MutableList< SearchBook >）
  final List<SearchBook> _searchBooks = [];

  /// family 参数：书名与作者
  ///
  /// 每本书一份独立实例与 state，换封面时不会残留上一本的封面列表。
  /// autoDispose 使对话框关闭即释放。
  late final String _bookName;
  late final String _bookAuthor;

  @override
  ChangeCoverState build(String bookName, String bookAuthor) {
    _bookName = bookName;
    _bookAuthor = bookAuthor;
    return const ChangeCoverState();
  }

  /// 并发线程数（对应原项目 threadCount = min(AppConfig.threadCount, MAX_THREAD)）
  int get _threadCount =>
      AppConfig.instance.threadCount.clamp(1, AppConst.maxThread);

  /// 默认封面项（对应原项目 defaultCover by lazy）
  SearchBook get _defaultCover => SearchBook(
    originName: AppI18n.t('default_cover'),
    name: state.bookName,
    author: state.bookAuthor,
    coverUrl: 'use_default_cover',
  );

  /// 合并默认封面与搜索结果（对应原项目 defaultCover + searchBooks.sortedBy { it.originOrder }）
  List<SearchBook> _mergeWithDefault() {
    final sorted = List<SearchBook>.from(_searchBooks)
      ..sort((a, b) => a.originOrder.compareTo(b.originOrder));
    return [_defaultCover, ...sorted];
  }

  /// 初始化（对应原项目 initData + dataFlow 初始化块）
  ///
  /// 原项目 dataFlow:
  ///   searchBookDao.getEnableHasCover(name, author) -> searchBooks.addAll(it)
  ///   trySend(defaultCover + searchBooks.toList())
  ///   if (searchBooks.size <= 1) startSearch()
  Future<void> init() async {
    final name = _bookName;
    final author = _bookAuthor;
    // 无需手动重置：改为 family 后本实例就是这本书专属的，
    // build() 返回的已是初始状态。
    state = state.copyWith(bookName: name, bookAuthor: author);

    try {
      // 从数据库获取已有的搜索结果（有封面的）
      final existingResults = await _searchBookDao.getEnableHasCover(
        name,
        author,
      );
      _searchBooks.addAll(existingResults);
      state = state.copyWith(searchBooks: _mergeWithDefault());

      // 对应原项目 if (searchBooks.size <= 1) startSearch()
      // 注意: 原项目 searchBooks 不含 defaultCover，size 检查的是 DB 结果数
      if (_searchBooks.length <= 1) {
        await startSearch();
      }
    } catch (e) {
      state = state.copyWith(error: I18nFmt.initFailedArg(e));
    }
  }

  /// 开始搜索（对应原项目 startSearch）
  ///
  /// 原项目:
  ///   stopSearch()
  ///   searchBooks.clear()
  ///   upAdapter?.invoke()  // 发送 [defaultCover]
  ///   bookSourceParts.clear() + addAll(allEnabledPart)
  ///   initSearchPool()
  ///   search()
  Future<void> startSearch() async {
    if (state.isSearching) return;

    state = state.copyWith(isSearching: true);

    // 对应原项目 searchBooks.clear() + upAdapter()
    _searchBooks.clear();
    state = state.copyWith(searchBooks: _mergeWithDefault());

    try {
      // 获取所有启用的书源（对应原项目 bookSourceDao.allEnabledPart -> getBookSource()）
      final sources = await _bookSourceDao.allEnabled;

      if (sources.isEmpty) {
        state = state.copyWith(
          isSearching: false,
          error: AppI18n.t('no_available_source'),
        );
        return;
      }

      _searchCompleter = Completer<void>();

      try {
        await _parallelSearch(sources);
      } catch (e) {
        if (!e.toString().contains('Cancelled')) {
          rethrow;
        }
      } finally {
        _searchCompleter = null;
        state = state.copyWith(isSearching: false);
      }
    } catch (e) {
      state = state.copyWith(
        isSearching: false,
        error: I18nFmt.searchFailedArg(e),
      );
    }
  }

  /// 停止或开始搜索（对应原项目 startOrStopSearch）
  Future<void> toggleSearch() async {
    if (state.isSearching) {
      await stopSearch();
    } else {
      await startSearch();
    }
  }

  /// 停止搜索（对应原项目 stopSearch）
  Future<void> stopSearch() async {
    if (_searchCompleter != null && !_searchCompleter!.isCompleted) {
      _searchCompleter!.completeError(Exception('Cancelled'));
    }
    state = state.copyWith(isSearching: false);
  }

  /// 并发搜索（对应原项目 flow{}.mapParallelSafe(threadCount){ withTimeout(60000){ search(it) } }）
  Future<void> _parallelSearch(List sources) async {
    final concurrency = _threadCount;
    final futures = <Future<void>>[];

    for (int i = 0; i < sources.length; i++) {
      // 检查是否已取消
      if (_searchCompleter?.isCompleted ?? false) {
        break;
      }

      final source = sources[i];

      // 对应原项目 search(source) 中: source.getSearchRule().coverUrl.isNullOrBlank() return
      final searchRule = source.ruleSearch;
      if (searchRule == null ||
          searchRule.coverUrl == null ||
          searchRule.coverUrl!.isEmpty) {
        continue;
      }

      futures.add(_searchSingleSource(source));

      // 控制并发数
      if (futures.length >= concurrency) {
        await Future.wait(futures.take(concurrency));
        futures.removeRange(0, concurrency);
      }
    }

    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  /// 搜索单个书源（对应原项目 suspend fun search(source: BookSource)）
  ///
  /// 原项目:
  ///   val searchBook = WebBook.searchBookAwait(source, name, shouldBreak = { it > 0 }).firstOrNull() ?: return
  ///   if (searchBook.name == name && searchBook.author == author && !searchBook.coverUrl.isNullOrEmpty()) {
  ///       appDb.searchBookDao.insert(searchBook)
  ///       searchSuccess?.invoke(searchBook)
  ///   }
  Future<void> _searchSingleSource(dynamic source) async {
    try {
      // 检查是否已取消
      if (_searchCompleter?.isCompleted ?? false) {
        throw Exception('Cancelled');
      }

      // 调用 WebBook 搜索（带超时，对应原项目 withTimeout(60000L)）
      final results = await WebBook.searchBookAwait(
        source,
        state.bookName,
        shouldBreak: (size) => size > 0,
      ).timeout(const Duration(seconds: 60));

      // 对应原项目 .firstOrNull() ?: return
      final searchBook = results.firstOrNull;
      if (searchBook == null) return;

      // 对应原项目 name/author 匹配 + coverUrl 非空判断
      if (searchBook.name == state.bookName &&
          searchBook.author == state.bookAuthor &&
          searchBook.coverUrl != null &&
          searchBook.coverUrl!.isNotEmpty) {
        // 对应原项目 appDb.searchBookDao.insert(searchBook)
        await _searchBookDao.insertSearchBook(searchBook: searchBook);

        // 对应原项目 searchSuccess 回调: if (!searchBooks.contains(searchBook)) { add + trySend }
        if (!_searchBooks.contains(searchBook)) {
          _searchBooks.add(searchBook);
          state = state.copyWith(searchBooks: _mergeWithDefault());
        }
      }
    } catch (e) {
      if (e.toString().contains('Cancelled')) {
        rethrow;
      }
      // 对应原项目 mapParallelSafe 吞掉单个书源异常
    }
  }

  /// 获取默认封面项（对应原项目 defaultCover）
  SearchBook getDefaultCover() => _defaultCover;
}
