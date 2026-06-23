/// 搜索模型 - 对应原 Android 项目的 model/webBook/SearchModel.kt
///
/// 负责多书源并发搜索、结果管理等功能
library;

import 'dart:async';
import 'package:flutter_riverpod/legacy.dart';
import '../../data/entities/book_source_part.dart';
import '../../data/entities/search_book.dart';
import '../../data/app_database.dart'; // appDb
import '../../exceptions/no_stack_trace_exception.dart'; // NoStackTraceException
import '../../helpers/config/app_config.dart'; // AppConfig
import '../debug.dart'; // Debug
import 'web_book.dart'; // WebBook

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
class SearchModelNotifier extends StateNotifier<SearchModelState> {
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

  /// 搜索完成回调（对应原项目 SearchModel.CallBack.onSearchFinish）
  Function(bool isEmpty, bool hasMore)? onSearchFinish;

  /// 搜索成功回调（对应原项目 SearchModel.CallBack.onSearchSuccess）
  /// 每次有新书源搜索结果时调用
  Function(List<SearchBook>)? onSearchSuccess;

  /// 搜索开始回调（对应原项目 SearchModel.CallBack.onSearchStart）
  Function()? onSearchStart;

  /// 搜索取消回调（对应原项目 SearchModel.CallBack.onSearchCancel）
  Function(Exception?)? onSearchCancel;

  SearchModelNotifier() : super(const SearchModelState());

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
        onSearchCancel?.call(NoStackTraceException('启用书源为空'));
        return;
      }
    }

    // 开始搜索（对应原项目 Line 74）
    await _startSearch(keyword, sources, precision);
  }

  /// 开始搜索（对应原项目 Line 77-114）
  /// 支持从指定索引开始搜索（用于暂停/恢复）
  Future<void> _startSearch(
    String keyword,
    List<BookSourcePart> sources,
    bool precision, {
    int startIndex = 0,
  }) async {
    // 创建搜索任务完成器（对应原项目 searchJob = scope.launch）
    _searchCompleter = Completer<void>();

    try {
      var hasMore = false;

      // 通知搜索开始（对应原项目 onSearchStart）
      onSearchStart?.call();
      state = state.copyWith(status: SearchStatus.searching);

      // 获取线程池大小（对应原项目 Line 36, 50）
      final threadCount = AppConfig.instance.threadCount;
      final maxThreads = threadCount.clamp(1, 16); // 限制最大16线程

      // 从 startIndex 开始分批（对应原项目 for (bs in bookSourceParts)）
      final remainingSources = sources.sublist(startIndex);

      // 并发搜索（对应原项目 Line 80-113）
      // 使用 Future.wait 实现并发，分批处理以控制并发数
      final batches = <List<BookSourcePart>>[];
      for (var i = 0; i < remainingSources.length; i += maxThreads) {
        batches.add(
          remainingSources.sublist(
            i,
            i + maxThreads > remainingSources.length
                ? remainingSources.length
                : i + maxThreads,
          ),
        );
      }

      for (var batchIndex = 0; batchIndex < batches.length; batchIndex++) {
        // 检查是否已取消（对应原项目 coroutineContext.ensureActive()）
        if (_isCancelled) return;

        // 检查工作状态（对应原项目 workingState.first { it }）
        if (!_isWorking) {
          // 暂停：记录当前索引位置，等待恢复
          // 等待 _isWorking 变为 true
          while (!_isWorking) {
            await Future.delayed(const Duration(milliseconds: 100));
            // 如果搜索已取消或关键词已变更，退出
            if (_isCancelled || _currentKeyword.isEmpty) return;
          }
        }

        final batch = batches[batchIndex];
        // 并发执行当前批次的搜索任务
        final futures = batch.map((sourcePart) async {
          // 检查取消状态（对应原项目 ensureActive）
          if (_isCancelled) {
            return <SearchBook>[];
          }
          // 检查工作状态
          if (!_isWorking) {
            return <SearchBook>[];
          }

          try {
            // 获取完整的 BookSource（对应原项目 Line 83）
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

            // 释放 HTML 数据（对应原项目 Line 101）
            for (final book in books) {
              book.releaseHtmlData();
            }

            // 插入数据库（对应原项目 Line 104）
            if (books.isNotEmpty) {
              await appDb.searchBookDao.insertSearchBook(searchBookList: books);
            }

            // 合并结果（对应原项目 Line 105）
            await _mergeItems(books, precision);

            // 更新进度（对应原项目 Line 107）
            state = state.copyWith(
              searchedSourceCount: state.searchedSourceCount + 1,
            );

            // 每完成一个书源搜索，立即通知UI更新（对应原项目 onSearchSuccess）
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
        }).toList();

        // 等待当前批次完成
        final results = await Future.wait(futures);

        // 检查取消状态（对应原项目 currentCoroutineContext().ensureActive()）
        if (_isCancelled) return;

        // 检查是否有更多结果（对应原项目 Line 103）
        hasMore = hasMore || results.any((books) => books.isNotEmpty);
      }

      // 检查取消状态（对应原项目 ensureActive）
      if (_isCancelled) return;

      // 搜索完成（对应原项目 Line 109 onSearchFinish）
      state = state.copyWith(
        status: SearchStatus.completed,
        hasMore: hasMore,
      );
      onSearchFinish?.call(state.results.isEmpty, hasMore);
    } catch (e) {
      // 搜索错误（对应原项目 Line 111）
      Debug.log(msg: '书源搜索出错\n$e');
      state = state.copyWith(
        status: SearchStatus.error,
        error: '搜索失败: $e',
        hasMore: false,
      );
    } finally {
      // 完成搜索任务（对应原项目 searchJob 完成）
      if (_searchCompleter != null && !_searchCompleter!.isCompleted) {
        _searchCompleter!.complete();
      }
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

/// SearchModel Provider
final searchModelProvider =
    StateNotifierProvider<SearchModelNotifier, SearchModelState>((ref) {
      return SearchModelNotifier();
    });
