import 'dart:async';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';
import 'package:collection/collection.dart'; // firstWhereOrNull

/// 封面更换状态
class ChangeCoverState {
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
      error: error ?? this.error,
      bookName: bookName ?? this.bookName,
      bookAuthor: bookAuthor ?? this.bookAuthor,
    );
  }
}

/// 封面更换 Notifier（对应原项目 ChangeCoverViewModel）
class ChangeCoverViewModel extends StateNotifier<ChangeCoverState> {
  final _searchBookDao = appDb.searchBookDao;
  final _bookSourceDao = appDb.bookSourceDao;

  /// 当前搜索任务
  Completer<void>? _searchCompleter;

  ChangeCoverViewModel() : super(const ChangeCoverState());

  /// 初始化 - 设置书籍信息并加载已有封面
  Future<void> init(String name, String author) async {
    state = state.copyWith(bookName: name, bookAuthor: author);

    try {
      // 从数据库获取已有的搜索结果（有封面的）
      final existingResults = await _searchBookDao.getEnableHasCover(
        name,
        author,
      );

      if (existingResults.isNotEmpty) {
        state = state.copyWith(searchBooks: existingResults);
      }

      // 如果结果少于等于1个，开始搜索
      if (existingResults.length <= 1) {
        await startSearch();
      }
    } catch (e) {
      state = state.copyWith(error: '初始化失败: $e');
      AppLog().put('ChangeCover: 初始化异常', error: e);
    }
  }

  /// 开始搜索封面（对应原项目 startSearch）
  Future<void> startSearch() async {
    if (state.isSearching) return;

    state = state.copyWith(isSearching: true, error: null);

    try {
      // 清空之前的搜索结果
      final newResults = <SearchBook>[];
      state = state.copyWith(searchBooks: newResults);

      // 获取所有启用的书源
      final sources = await _bookSourceDao.getAllEnabled();

      if (sources.isEmpty) {
        state = state.copyWith(isSearching: false, error: '没有可用的书源');
        return;
      }

      // 创建 Completer 用于支持取消
      _searchCompleter = Completer<void>();

      try {
        // 并发搜索所有书源
        await _parallelSearch(sources, newResults);
      } catch (e) {
        if (e is Exception && e.toString().contains('Cancelled')) {
          AppLog().put('ChangeCover: 搜索已取消');
        } else {
          rethrow;
        }
      } finally {
        _searchCompleter = null;
        state = state.copyWith(isSearching: false);
      }
    } catch (e) {
      state = state.copyWith(isSearching: false, error: '搜索失败: $e');
      AppLog().put('ChangeCover: 搜索异常', error: e);
    }
  }

  /// 停止或开始搜索（对应原项目 startOrStopSearch）
  Future<void> toggleSearch() async {
    if (state.isSearching) {
      // 取消搜索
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

  /// 并发搜索（对应原项目 mapParallelSafe）
  Future<void> _parallelSearch(
    List sources,
    List<SearchBook> newResults,
  ) async {
    // 限制并发数（默认 3 个并发）
    const concurrency = 3;
    final futures = <Future<void>>[];

    for (int i = 0; i < sources.length; i++) {
      // 检查是否已取消
      if (_searchCompleter?.isCompleted ?? false) {
        break;
      }

      final source = sources[i];

      // 检查书源是否有封面规则
      final searchRule = source.ruleSearch;
      if (searchRule == null ||
          searchRule.coverUrl == null ||
          searchRule.coverUrl!.isEmpty) {
        continue;
      }

      // 添加搜索任务
      final future = _searchSingleSource(source, newResults);
      futures.add(future);

      // 控制并发数
      if (futures.length >= concurrency) {
        await Future.wait(futures.take(concurrency));
        futures.removeRange(0, concurrency);
      }
    }

    // 等待剩余的任务完成
    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  /// 搜索单个书源
  Future<void> _searchSingleSource(
    dynamic source,
    List<SearchBook> newResults,
  ) async {
    try {
      // 检查是否已取消
      if (_searchCompleter?.isCompleted ?? false) {
        throw Exception('Cancelled');
      }

      // 调用 WebBook 搜索（带超时）
      final results = await WebBook.searchBookAwait(
        source,
        state.bookName,
        shouldBreak: (size) => size > 0, // 找到第一个结果就停止
      ).timeout(const Duration(seconds: 60));

      // 过滤出匹配的书名和作者，且有封面的结果
      final matchedResult = results.firstWhereOrNull((r) {
        return r.name == state.bookName &&
            r.author == state.bookAuthor &&
            r.coverUrl != null &&
            r.coverUrl!.isNotEmpty;
      });

      if (matchedResult != null) {
        // 保存到数据库
        await _searchBookDao.insert(matchedResult);

        // 添加到结果列表
        newResults.add(matchedResult);

        // 更新状态（按 originOrder 排序）
        state = state.copyWith(
          searchBooks: List.from(newResults)
            ..sort((a, b) => a.originOrder.compareTo(b.originOrder)),
        );
      }
    } catch (e) {
      if (e.toString().contains('Cancelled')) {
        rethrow; // 重新抛出取消异常
      }
      AppLog().put('ChangeCover: 搜索书源失败 - ${source.bookSourceName}', error: e);
    }
  }

  /// 选择封面（对应原项目 changeTo）
  void selectCover(String coverUrl) {
    // 这里不直接更新书籍，而是通过回调通知父组件
    // 父组件会负责更新书籍的 customCoverUrl
    AppLog().put('ChangeCover: 选择封面 - $coverUrl');
  }

  /// 获取默认封面选项
  SearchBook getDefaultCover() {
    return SearchBook(
      originName: '默认封面',
      name: state.bookName,
      author: state.bookAuthor,
      coverUrl: 'use_default_cover',
    );
  }
}

/// ChangeCover ViewModel Provider
final changeCoverViewModelProvider =
    StateNotifierProvider<ChangeCoverViewModel, ChangeCoverState>(
      (ref) => ChangeCoverViewModel(),
    );
