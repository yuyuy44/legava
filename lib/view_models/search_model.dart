/// 搜索模型 - 对应原 Android 项目的 model/webBook/SearchModel.kt
///
/// 负责多书源并发搜索、结果管理等功能
library;

import 'dart:async';
import '../../data/entities/book_source_part.dart';
import '../../data/entities/search_book.dart';
import '../../data/app_database.dart'; // appDb
import '../../exceptions/no_stack_trace_exception.dart'; // NoStackTraceException
import '../../helpers/config/app_config.dart'; // AppConfig
import '../../utils/app_i18n.dart'; // AppI18n
import '../debug.dart'; // Debug
import 'web_book.dart'; // WebBook
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'search_model.g.dart';

/// 搜索状态
enum SearchStatus {
  idle, // 空闲
  searching, // 搜索中
  completed, // 完成
  cancelled, // 已取消
  error, // 错误
}

/// 搜索状态
class SearchModelState {
  /// 搜索关键词
  final String keyword;

  /// 当前页码
  final int page;

  /// 搜索结果列表
  final List<SearchBook> results;

  /// 搜索状态
  final SearchStatus status;

  /// 已搜索的书源数
  final int searchedSourceCount;

  /// 总书源数
  final int totalSourceCount;

  /// 是否正在加载更多
  final bool isLoadingMore;

  /// 是否有更多结果（对应原项目 SearchViewModel.hasMore）
  final bool hasMore;

  /// 错误信息
  final String? error;

  const SearchModelState({
    this.keyword = '',
    this.page = 1,
    this.results = const [],
    this.status = SearchStatus.idle,
    this.searchedSourceCount = 0,
    this.totalSourceCount = 0,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  SearchModelState copyWith({
    String? keyword,
    int? page,
    List<SearchBook>? results,
    SearchStatus? status,
    int? searchedSourceCount,
    int? totalSourceCount,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
  }) {
    return SearchModelState(
      keyword: keyword ?? this.keyword,
      page: page ?? this.page,
      results: results ?? this.results,
      status: status ?? this.status,
      searchedSourceCount: searchedSourceCount ?? this.searchedSourceCount,
      totalSourceCount: totalSourceCount ?? this.totalSourceCount,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: error,
    );
  }

  /// 获取搜索进度百分比
  double get progressPercent {
    if (totalSourceCount == 0) return 0.0;
    return searchedSourceCount / totalSourceCount * 100;
  }
}

/// 搜索模型Notifier
@Riverpod(keepAlive: true)
class SearchModelNotifier extends _$SearchModelNotifier {
  /// 当前搜索关键词（用于区分新的搜索和翻页，对应原项目 SearchViewModel 的 keyword 判断逻辑）
  String _currentKeyword = '';

  /// 是否正在工作（对应原项目 workingState）
  /// true: 正常搜索中 / false: 暂停状态
  bool _isWorking = true;

  /// 是否为手动停止（对应原项目 SearchActivity.isManualStopSearch）
  bool _isManualStop = false;

  /// 是否已取消搜索（对应原项目协程 Job.cancel() 的取消状态）
  /// 用于在搜索循环中及时退出，模拟原项目 coroutineContext.ensureActive()
  bool _isCancelled = false;

  /// 搜索任务完成器（用于实现精确的取消控制）
  /// 对应原项目 searchJob: Job?
  Completer<void>? _searchCompleter;

  /// 当前搜索的并发控制器（信号量）
  /// 对应原项目 searchPool: ExecutorCoroutineDispatcher
  /// 用于：
  /// 1. 控制并发数（min(threadCount, MAX_THREAD)）
  /// 2. 取消搜索时唤醒所有等待中的任务
  _Semaphore? _semaphore;

  /// 搜索完成回调（对应原项目 SearchModel.CallBack.onSearchFinish）
  Function(bool isEmpty, bool hasMore)? onSearchFinish;

  /// 搜索成功回调（对应原项目 SearchModel.CallBack.onSearchSuccess）
  /// 每次有新书源搜索结果时调用
  Function(List<SearchBook>)? onSearchSuccess;

  /// 搜索开始回调（对应原项目 SearchModel.CallBack.onSearchStart）
  Function()? onSearchStart;

  /// 搜索取消回调（对应原项目 SearchModel.CallBack.onSearchCancel）
  Function(Exception?)? onSearchCancel;

  @override

  SearchModelState build() => const SearchModelState();

  /// 是否为手动停止搜索
  bool get isManualStop => _isManualStop;

  /// 开始搜索（对应原项目 Line 53-75）
  Future<void> search(
    String keyword,
    List<BookSourcePart> sources, {
    int page = 1,
    bool precision = false, // 精确搜索模式
  }) async {
    // 判断是新搜索还是翻页（对应原项目 SearchViewModel 通过 keyword 是否相同判断）
    // 如果 keyword 与当前搜索关键词相同，则为翻页；否则为新搜索
    if (keyword == _currentKeyword && _currentKeyword.isNotEmpty) {
      // 加载更多（下一页）（对应原项目 Line 72）
      state = state.copyWith(page: state.page + 1);
    } else {
      // 新的搜索会话（对应原项目 Line 54-70）
      if (keyword.isEmpty) {
        return;
      }

      // 关闭之前的搜索（对应原项目 Line 59-61）
      if (_currentKeyword.isNotEmpty) {
        close();
      }

      _currentKeyword = keyword;

      state = state.copyWith(
        keyword: keyword,
        page: 1,
        results: [],
        status: SearchStatus.searching,
        searchedSourceCount: 0,
        totalSourceCount: sources.length,
        hasMore: true,
        error: null,
      );

      // 重置工作状态和手动停止标记
      _isWorking = true;
      _isManualStop = false;
      // 重置取消标志（对应原项目新搜索任务创建）
      _isCancelled = false;

      // 检查书源是否为空（对应原项目 Line 64-67）
      if (sources.isEmpty) {
        onSearchCancel?.call(NoStackTraceException(AppI18n.t('no_enabled_source')));
        return;
      }
    }

    // 开始搜索（对应原项目 Line 74）
    await _startSearch(keyword, sources, precision);
  }

  /// 开始搜索（对应原项目 SearchModel.kt Line 77-114）
  ///
  /// 并发模型说明：
  /// - 原项目使用 Flow + `mapParallelSafe(threadCount)` 实现流式并发
  ///   每完成一个任务立即触发下一个，吞吐量高
  /// - Flutter 使用 `_Semaphore` + `Future.wait` 实现等效的流式并发
  ///   所有任务一次性提交，由信号量控制并发数
  ///   暂停时阻塞 `acquire` 后的代码（对应原项目 `workingState.first { it }`）
  Future<void> _startSearch(
    String keyword,
    List<BookSourcePart> sources,
    bool precision,
  ) async {
    // 创建搜索任务完成器（对应原项目 searchJob = scope.launch）
    _searchCompleter = Completer<void>();

    try {
      var hasMore = false;

      // 通知搜索开始（对应原项目 onStart { callBack.onSearchStart() }）
      onSearchStart?.call();
      state = state.copyWith(status: SearchStatus.searching);

      // 获取线程池大小（对应原项目 Line 36, 50: min(threadCount, MAX_THREAD)）
      final threadCount = AppConfig.instance.threadCount;
      final maxThreads = threadCount.clamp(1, 16);

      // 创建并发控制器（对应原项目 Executors.newFixedThreadPool）
      // 每次搜索创建新的实例，避免上一次搜索的 abort 状态影响
      _semaphore = _Semaphore(maxThreads);

      // 流式并发：所有任务一次性提交，由信号量控制并发数
      // 对应原项目 flow{}.mapParallelSafe(threadCount){}.onEach{}.collect()
      final futures = sources.map((sourcePart) async {
        // 获取信号量（控制并发数，对应原项目 fixed thread pool 槽位）
        // 返回 false 表示被 abort（搜索已取消），应立即退出
        final acquired = await _semaphore!.acquire();
        if (!acquired || _isCancelled) return <SearchBook>[];
        try {
          // 暂停时阻塞（对应原项目 workingState.first { it }）
          // 暂停期间不获取新书源，与原项目行为一致
          while (!_isWorking) {
            if (_isCancelled) return <SearchBook>[];
            await Future.delayed(const Duration(milliseconds: 100));
          }
          // 检查取消状态（对应原项目 coroutineContext.ensureActive()）
          if (_isCancelled) return <SearchBook>[];

          // 执行单个书源的搜索（对应原项目 mapParallelSafe 块）
          return await _searchOneSource(sourcePart, keyword, precision);
        } finally {
          // 释放信号量，让下一个任务进入
          _semaphore!.release();
        }
      }).toList();

      // 等待所有任务完成（对应原项目 .collect()）
      final results = await Future.wait(futures);

      // 检查取消状态（对应原项目 ensureActive）
      if (_isCancelled) return;

      // 检查是否有更多结果（对应原项目 Line 103: hasMore = hasMore || items.isNotEmpty）
      hasMore = results.any((books) => books.isNotEmpty);

      // 搜索完成（对应原项目 onCompletion { if (it == null) callBack.onSearchFinish(...) }）
      state = state.copyWith(
        status: SearchStatus.completed,
        hasMore: hasMore,
      );
      onSearchFinish?.call(state.results.isEmpty, hasMore);
    } catch (e) {
      // 搜索错误（对应原项目 .catch { AppLog.put("书源搜索出错\n${it.localizedMessage}", it) }）
      Debug.log(msg: '书源搜索出错\n$e');
      state = state.copyWith(
        status: SearchStatus.error,
        error: AppI18n.tFormat('search_failed_arg', [e]),
        hasMore: false,
      );
    } finally {
      // 完成搜索任务（对应原项目 searchJob 完成）
      if (_searchCompleter != null && !_searchCompleter!.isCompleted) {
        _searchCompleter!.complete();
      }
    }
  }

  /// 搜索单个书源（对应原项目 mapParallelSafe 块内的代码，Line 90-107）
  ///
  /// 提取为独立方法以便：
  /// 1. 复用代码，简化 _startSearch
  /// 2. 清晰地对应原项目 flow.mapParallelSafe { withTimeout(30000L) { WebBook.searchBookAwait(...) } }
  Future<List<SearchBook>> _searchOneSource(
    BookSourcePart sourcePart,
    String keyword,
    bool precision,
  ) async {
    try {
      // 获取完整的 BookSource（对应原项目 Line 83: bs.getBookSource()?.let { emit(it) }）
      final bookSource = await appDb.bookSourceDao.getBookSource(
        sourcePart.bookSourceUrl,
      );
      if (bookSource == null) {
        return <SearchBook>[];
      }

      // 调用 WebBook.searchBookAwait（对应原项目 Line 91-98）
      // 添加 30 秒超时控制（对应原项目 withTimeout(30000L)）
      final books = await WebBook.searchBookAwait(
        bookSource,
        keyword,
        page: state.page,
        filter: (name, author) {
          return !precision ||
              name.contains(keyword) ||
              author.contains(keyword);
        },
        shouldBreak: (size) => !_isWorking || _isCancelled, // 支持中断
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          Debug.log(msg: '书源 ${bookSource.bookSourceName} 搜索超时');
          return <SearchBook>[];
        },
      );

      // 检查取消状态（对应原项目 ensureActive）
      if (_isCancelled) return <SearchBook>[];

      // 释放 HTML 数据（对应原项目 Line 101: book.releaseHtmlData()）
      for (final book in books) {
        book.releaseHtmlData();
      }

      // 插入数据库（对应原项目 Line 104: appDb.searchBookDao.insert(*items.toTypedArray())）
      if (books.isNotEmpty) {
        await appDb.searchBookDao.insertSearchBook(searchBookList: books);
      }

      // 合并结果（对应原项目 Line 105: mergeItems(items, precision)）
      await _mergeItems(books, precision);

      // 更新进度
      state = state.copyWith(
        searchedSourceCount: state.searchedSourceCount + 1,
      );

      // 每完成一个书源搜索，立即通知UI更新（对应原项目 onEach { ... callBack.onSearchSuccess(searchBooks) }）
      onSearchSuccess?.call(state.results);

      return books;
    } on TimeoutException {
      Debug.log(msg: '书源搜索超时');
      // 即使超时也更新进度
      state = state.copyWith(
        searchedSourceCount: state.searchedSourceCount + 1,
      );
      return <SearchBook>[];
    } catch (e) {
      Debug.log(msg: '书源搜索出错\n$e');
      // 即使出错也更新进度
      state = state.copyWith(
        searchedSourceCount: state.searchedSourceCount + 1,
      );
      return <SearchBook>[];
    }
  }

  /// 合并搜索结果（对应原项目 Line 116-181）
  Future<void> _mergeItems(List<SearchBook> newData, bool precision) async {
    if (newData.isEmpty) return;

    final searchKey = state.keyword;
    final copyData = List<SearchBook>.from(state.results);

    // 分类现有数据（对应原项目 Line 119-131）
    final equalData = <SearchBook>[]; // 完全匹配
    final containsData = <SearchBook>[]; // 部分匹配
    final otherData = <SearchBook>[]; // 其他

    for (final book in copyData) {
      // 检查取消状态（对应原项目 coroutineContext.ensureActive()）
      if (_isCancelled) return;
      if (book.name == searchKey || book.author == searchKey) {
        equalData.add(book);
      } else if (book.name.contains(searchKey) ||
          book.author.contains(searchKey)) {
        containsData.add(book);
      } else {
        otherData.add(book);
      }
    }

    // 处理新数据（对应原项目 Line 132-171）
    for (final nBook in newData) {
      // 检查取消状态（对应原项目 coroutineContext.ensureActive()）
      if (_isCancelled) return;
      if (nBook.name == searchKey || nBook.author == searchKey) {
        // 完全匹配（对应原项目 Line 134-145）
        var hasSame = false;
        for (final pBook in equalData) {
          // 检查取消状态（对应原项目 coroutineContext.ensureActive()）
          if (_isCancelled) return;
          if (pBook.name == nBook.name && pBook.author == nBook.author) {
            // 添加来源（对应原项目 Line 139）
            pBook.addOrigin(nBook.origin);
            hasSame = true;
          }
        }
        if (!hasSame) {
          equalData.add(nBook);
        }
      } else if (nBook.name.contains(searchKey) ||
          nBook.author.contains(searchKey)) {
        // 部分匹配（对应原项目 Line 146-157）
        var hasSame = false;
        for (final pBook in containsData) {
          // 检查取消状态（对应原项目 coroutineContext.ensureActive()）
          if (_isCancelled) return;
          if (pBook.name == nBook.name && pBook.author == nBook.author) {
            // 添加来源（对应原项目 Line 151）
            pBook.addOrigin(nBook.origin);
            hasSame = true;
          }
        }
        if (!hasSame) {
          containsData.add(nBook);
        }
      } else if (!precision) {
        // 非精确模式下的其他匹配（对应原项目 Line 158-170）
        var hasSame = false;
        for (final pBook in otherData) {
          // 检查取消状态（对应原项目 coroutineContext.ensureActive()）
          if (_isCancelled) return;
          if (pBook.name == nBook.name && pBook.author == nBook.author) {
            // 添加来源（对应原项目 Line 163）
            pBook.addOrigin(nBook.origin);
            hasSame = true;
          }
        }
        if (!hasSame) {
          otherData.add(nBook);
        }
      }
    }

    // 检查取消状态（对应原项目 coroutineContext.ensureActive()）
    if (_isCancelled) return;

    // 排序和合并（对应原项目 Line 173-179）
    // 按来源数量降序排序
    equalData.sort((a, b) => b.origins.length.compareTo(a.origins.length));
    containsData.sort((a, b) => b.origins.length.compareTo(a.origins.length));

    // 检查取消状态（对应原项目 coroutineContext.ensureActive()）
    if (_isCancelled) return;

    // 合并结果（对应原项目 Line 174-177）
    final mergedResults = <SearchBook>[...equalData];
    mergedResults.addAll(containsData); // containsData 已排序
    if (!precision) {
      mergedResults.addAll(otherData);
    }

    // 更新状态（对应原项目 Line 179）
    state = state.copyWith(results: mergedResults);
  }

  /// 加载更多（下一页）
  Future<void> loadMore(List<BookSourcePart> sources) async {
    if (state.status != SearchStatus.completed) return;
    if (state.keyword.isEmpty) return;

    state = state.copyWith(isLoadingMore: true);

    // 传入当前关键词，search() 中会判断 keyword == _currentKeyword 走翻页逻辑
    await search(state.keyword, sources);

    state = state.copyWith(isLoadingMore: false);
  }

  /// 取消搜索（对应原项目 SearchModel.cancelSearch Line 191-194）
  /// 设置取消标志并通知回调
  void cancel({Exception? exception}) {
    // 设置取消标志（对应原项目 searchJob?.cancel() 立即中断协程）
    _isCancelled = true;
    _isManualStop = true;
    _isWorking = false;

    // 中止信号量，唤醒所有等待中的任务
    // 对应原项目协程 Job.cancel() 立即中断所有协程，包括等待中的协程
    // 这让等待信号量的任务立即被唤醒，检查 _isCancelled 后退出
    _semaphore?.abort();

    // 完成搜索任务（解除可能的等待阻塞）
    if (_searchCompleter != null && !_searchCompleter!.isCompleted) {
      _searchCompleter!.complete();
    }

    state = state.copyWith(status: SearchStatus.cancelled);

    // 通知取消（对应原项目 callBack.onSearchCancel(exception)）
    onSearchCancel?.call(exception);
  }

  /// 暂停搜索（对应原项目 Line 183-185）
  /// 设置 workingState 为 false，搜索循环会暂停等待
  void pause() {
    _isManualStop = true;
    _isWorking = false;
  }

  /// 恢复搜索（对应原项目 Line 187-189）
  /// 设置 workingState 为 true，搜索循环会从暂停位置继续
  void resume() {
    _isManualStop = false;
    _isWorking = true;
  }

  /// 清除搜索结果
  void clear() {
    state = const SearchModelState();
  }

  /// 关闭搜索模型（对应原项目 Line 196-201）
  void close() {
    // 设置取消标志（对应原项目 searchJob?.cancel()）
    _isCancelled = true;

    // 中止信号量，唤醒所有等待中的任务
    // 对应原项目 searchPool?.close()
    _semaphore?.abort();

    // 完成搜索任务（解除可能的等待阻塞）
    if (_searchCompleter != null && !_searchCompleter!.isCompleted) {
      _searchCompleter!.complete();
    }

    // 重置搜索关键词（对应原项目 Line 200）
    _currentKeyword = '';
    _isWorking = true;
    _isManualStop = false;

    // 清除状态
    clear();
  }

  /// 添加单个搜索结果
  void addResult(SearchBook book) {
    // 检查是否已存在
    if (!state.results.any((b) => b.bookUrl == book.bookUrl)) {
      state = state.copyWith(results: [...state.results, book]);
    }
  }

  /// 移除搜索结果
  void removeResult(String bookUrl) {
    state = state.copyWith(
      results: state.results.where((b) => b.bookUrl != bookUrl).toList(),
    );
  }
}



/// 异步信号量（控制并发数）
///
/// 对应原项目 Java `ExecutorService` 的固定线程池语义：
/// - 限制同时执行的任务数量（`maxConcurrency`）
/// - 任务完成后释放槽位，让等待中的任务进入
///
/// 与原项目 `mapParallelSafe(threadCount)` 的对应关系：
/// - `acquire()` 对应获取线程池槽位
/// - `release()` 对应释放线程池槽位
/// - `abort()` 对应 `searchPool?.close()` + `searchJob?.cancel()`
///   唤醒所有等待中的任务并让它们立即退出
///
/// 使用示例：
/// ```dart
/// final sem = _Semaphore(3);
/// await Future.wait(tasks.map((t) async {
///   final acquired = await sem.acquire();
///   if (!acquired) return; // 被中止
///   try {
///     await doWork(t);
///   } finally {
///     sem.release();
///   }
/// }));
/// ```
class _Semaphore {
  /// 最大并发数
  final int maxConcurrency;

  /// 当前已占用的槽位数
  int _current = 0;

  /// 等待中的任务队列（FIFO）
  final List<Completer<bool>> _waiters = [];

  /// 是否已中止
  /// 中止后所有新的 acquire 都会立即返回 false
  bool _aborted = false;

  _Semaphore(this.maxConcurrency);

  /// 获取一个许可
  ///
  /// 返回值：
  /// - `true`：成功获得许可，调用者必须在完成后调用 `release()`
  /// - `false`：信号量已被中止，调用者应立即退出，不要调用 `release()`
  Future<bool> acquire() async {
    // 已中止，直接返回 false
    if (_aborted) return false;

    // 有空闲槽位，直接获取
    if (_current < maxConcurrency) {
      _current++;
      return true;
    }

    // 无空闲槽位，加入等待队列
    final completer = Completer<bool>();
    _waiters.add(completer);
    return await completer.future;
  }

  /// 释放一个许可
  ///
  /// 如果有等待者，唤醒第一个并移交槽位（`_current` 不变）；
  /// 否则减少 `_current`。
  void release() {
    if (_aborted) return; // 已中止，不需要释放

    if (_waiters.isNotEmpty) {
      // 唤醒下一个等待者，移交槽位（_current 不变）
      final waiter = _waiters.removeAt(0);
      waiter.complete(true);
    } else {
      // 没有等待者，释放槽位
      _current--;
    }
  }

  /// 中止信号量
  ///
  /// 唤醒所有等待中的任务并让它们立即退出（`acquire()` 返回 `false`）。
  /// 中止后新的 `acquire()` 也会立即返回 `false`。
  ///
  /// 对应原项目：
  /// - `searchPool?.close()`：关闭线程池，不再接受新任务
  /// - `searchJob?.cancel()`：取消协程，中断等待中的协程
  void abort() {
    _aborted = true;

    // 唤醒所有等待者，让它们检查 _isCancelled 后退出
    final waiters = List<Completer<bool>>.from(_waiters);
    _waiters.clear();
    for (final waiter in waiters) {
      waiter.complete(false); // 返回 false 表示被中止
    }
  }
}
