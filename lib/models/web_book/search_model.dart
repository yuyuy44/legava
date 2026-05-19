/// 搜索模型 - 对应原 Android 项目的 model/webBook/SearchModel.kt
///
/// 负责多书源并发搜索、结果管理等功能
library;

import 'package:flutter_riverpod/legacy.dart';
import '../../data/entities/book_source_part.dart';
import '../../data/entities/search_book.dart';
import '../../data/app_database.dart'; // appDb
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
      error: error,
    );
  }

  /// 获取搜索进度百分比
  double get progressPercent {
    if (totalSourceCount == 0) return 0.0;
    return searchedSourceCount / totalSourceCount * 100;
  }

  /// 是否有更多结果
  bool get hasMore =>
      status == SearchStatus.searching ||
      (status == SearchStatus.completed && results.isNotEmpty);
}

/// 搜索模型Notifier
class SearchModelNotifier extends StateNotifier<SearchModelState> {
  /// 当前搜索ID（用于区分不同的搜索会话）
  int _searchId = 0;

  /// 是否正在工作（对应原项目 workingState）
  bool _isWorking = true;

  /// 搜索成功回调（对应原项目 SearchModel.CallBack.onSearchSuccess）
  /// 每次有新书源搜索结果时调用
  Function(List<SearchBook>)? onSearchSuccess;

  /// 注意：原项目使用 Kotlin Coroutines Job 管理任务生命周期
  /// Flutter 中通过 _isWorking 标志实现等效的中断功能
  /// 不需要显式的任务列表和 cancel 方法

  SearchModelNotifier() : super(const SearchModelState());

  /// 开始搜索（对应原项目 Line 53-75）
  Future<void> search(
    String keyword,
    List<BookSourcePart> sources, {
    int page = 1,
    bool precision = false, // 精确搜索模式
  }) async {
    final searchId = DateTime.now().millisecondsSinceEpoch;

    // 如果是新的搜索会话（对应原项目 Line 54-70）
    if (searchId != _searchId) {
      if (keyword.isEmpty) {
        return;
      }

      // 关闭之前的搜索（对应原项目 Line 59-61）
      if (_searchId != 0) {
        close();
      }

      _searchId = searchId;

      state = state.copyWith(
        keyword: keyword,
        page: 1,
        results: [],
        status: SearchStatus.searching,
        searchedSourceCount: 0,
        totalSourceCount: sources.length,
        error: null,
      );

      // 重置工作状态
      _isWorking = true;
    } else {
      // 加载更多（下一页）（对应原项目 Line 72）
      state = state.copyWith(page: state.page + 1);
    }

    // 开始搜索（对应原项目 Line 74）
    await _startSearch(keyword, sources, precision);
  }

  /// 开始搜索（对应原项目 Line 77-114）
  Future<void> _startSearch(
    String keyword,
    List<BookSourcePart> sources,
    bool precision,
  ) async {
    try {
      var hasMore = false;

      // 获取线程池大小（对应原项目 Line 36, 50）
      final threadCount = AppConfig.instance.threadCount;
      final maxThreads = threadCount.clamp(1, 16); // 限制最大16线程

      // 并发搜索（对应原项目 Line 80-113）
      // 使用 Future.wait 实现并发，分批处理以控制并发数
      final batches = <List<BookSourcePart>>[];
      for (var i = 0; i < sources.length; i += maxThreads) {
        batches.add(
          sources.sublist(
            i,
            i + maxThreads > sources.length ? sources.length : i + maxThreads,
          ),
        );
      }

      for (final batch in batches) {
        // 检查工作状态（对应原项目 Line 86）
        if (!_isWorking) {
          break;
        }

        // 并发执行当前批次的搜索任务
        final futures = batch.map((sourcePart) async {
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

            // 调用 WebBook.searchBookAwait（对应原项目 Line 92-97）
            final books = await WebBook.searchBookAwait(
              bookSource,
              keyword,
              page: state.page,
              filter: (name, author) {
                return !precision ||
                    name.contains(keyword) ||
                    author.contains(keyword);
              },
              shouldBreak: (size) => !_isWorking, // 支持中断
            );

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

            return books;
          } catch (e) {
            Debug.log(msg: '书源搜索出错\n$e');
            return <SearchBook>[];
          }
        }).toList();

        // 等待当前批次完成
        final results = await Future.wait(futures);

        // 检查是否有更多结果（对应原项目 Line 103）
        hasMore = hasMore || results.any((books) => books.isNotEmpty);
      }

      // 搜索完成（对应原项目 Line 109）
      state = state.copyWith(status: SearchStatus.completed);
    } catch (e) {
      // 搜索错误（对应原项目 Line 111）
      Debug.log(msg: '书源搜索出错\n$e');
      state = state.copyWith(status: SearchStatus.error, error: '搜索失败: $e');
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
      if (nBook.name == searchKey || nBook.author == searchKey) {
        // 完全匹配（对应原项目 Line 134-145）
        var hasSame = false;
        for (final pBook in equalData) {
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

    // 排序和合并（对应原项目 Line 173-179）
    // 按来源数量降序排序
    equalData.sort((a, b) => b.origins.length.compareTo(a.origins.length));
    containsData.sort((a, b) => b.origins.length.compareTo(a.origins.length));

    // 合并结果（对应原项目 Line 174-177）
    final mergedResults = <SearchBook>[...equalData];
    mergedResults.addAll(containsData); // containsData 已排序
    if (!precision) {
      mergedResults.addAll(otherData);
    }

    // 更新状态（对应原项目 Line 179）
    state = state.copyWith(results: mergedResults);

    // 调用搜索成功回调（对应原项目 SearchModel.CallBack.onSearchSuccess Line 89-91）
    onSearchSuccess?.call(mergedResults);
  }

  /// 加载更多（下一页）
  Future<void> loadMore(List<BookSourcePart> sources) async {
    if (state.status != SearchStatus.completed) return;

    state = state.copyWith(isLoadingMore: true);

    await search(state.keyword, sources, page: state.page + 1);

    state = state.copyWith(isLoadingMore: false);
  }

  /// 取消搜索
  void cancel() {
    state = state.copyWith(status: SearchStatus.cancelled);
  }

  /// 暂停搜索（对应原项目 Line 183-185）
  void pause() {
    _isWorking = false;
  }

  /// 恢复搜索（对应原项目 Line 187-189）
  void resume() {
    _isWorking = true;
  }

  /// 清除搜索结果
  void clear() {
    state = const SearchModelState();
  }

  /// 关闭搜索模型（对应原项目 Line 196-201）
  void close() {
    // 注意：Dart Future 不支持直接 cancel
    // 通过 _isWorking 标志实现等效的中断功能
    // 原项目：searchJob?.cancel()

    // 重置搜索ID（对应原项目 Line 200）
    _searchId = 0;
    _isWorking = true;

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
