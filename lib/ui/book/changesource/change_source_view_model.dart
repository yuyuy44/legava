import 'dart:async';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';

/// 换源状态
class ChangeSourceState {
  final Book? book;
  final List<SearchBook> searchResults;
  final bool isLoading;
  final String? error;
  final int progress; // 搜索进度（已搜索/总数）
  final String progressText; // 进度文本

  const ChangeSourceState({
    this.book,
    this.searchResults = const [],
    this.isLoading = false,
    this.error,
    this.progress = 0,
    this.progressText = '',
  });

  ChangeSourceState copyWith({
    Book? book,
    List<SearchBook>? searchResults,
    bool? isLoading,
    String? error,
    int? progress,
    String? progressText,
  }) {
    return ChangeSourceState(
      book: book ?? this.book,
      searchResults: searchResults ?? this.searchResults,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      progress: progress ?? this.progress,
      progressText: progressText ?? this.progressText,
    );
  }
}

/// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）
class ChangeSourceViewModel extends StateNotifier<ChangeSourceState> {
  final bookDao = appDb.bookDao;
  final bookSourceDao = appDb.bookSourceDao;
  final searchBookDao = appDb.searchBookDao;

  /// 当前搜索任务
  Completer<void>? _searchCompleter;

  ChangeSourceViewModel() : super(const ChangeSourceState());

  /// 初始化 - 加载当前书籍信息
  Future<void> init(String bookUrl) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final book = await bookDao.getBook(bookUrl);
      if (book == null) {
        state = state.copyWith(isLoading: false, error: '未找到书籍');
        print('ChangeSource: 未找到书籍 - bookUrl: $bookUrl');
        return;
      }

      state = state.copyWith(book: book, isLoading: false);

      // 开始搜索其他书源
      await searchOtherSources(book);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '初始化失败: $e');
      print('ChangeSource: 初始化异常');
    }
  }

  /// 搜索其他书源（对应原项目 startSearch）
  Future<void> searchOtherSources(Book book) async {
    final bookName = book.name;
    final bookAuthor = book.author;

    state = state.copyWith(
      isLoading: true,
      progress: 0,
      progressText: '正在搜索...',
    );

    try {
      // 1. 获取所有启用的书源（排除当前书源）
      final allSources = await bookSourceDao.allEnabled;
      final otherSources = allSources
          .where((s) => s.bookSourceUrl != book.origin)
          .toList();

      if (otherSources.isEmpty) {
        state = state.copyWith(isLoading: false, error: '没有其他可用的书源');
        return;
      }

      state = state.copyWith(progressText: '共 ${otherSources.length} 个书源');

      // 2. 创建 Completer 用于支持取消
      _searchCompleter = Completer<void>();

      try {
        // 3. 并发搜索所有书源
        await _parallelSearch(otherSources, bookName, bookAuthor);
      } catch (e) {
        if (e is Exception && e.toString().contains('Cancelled')) {
          print('ChangeSource: 搜索已取消');
          state = state.copyWith(isLoading: false, progressText: '已取消');
        } else {
          rethrow;
        }
      } finally {
        _searchCompleter = null;
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '搜索失败: $e');
      print('ChangeSource: 搜索异常');
    }
  }

  /// 切换到指定书源（对应原项目 changeTo）
  Future<void> changeToSource(SearchBook searchBook) async {
    final oldBook = state.book;
    if (oldBook == null) {
      throw Exception('当前书籍为空');
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      // 1. 创建新的 Book 对象（基于 SearchBook）
      final newBook = searchBook.toBook();

      // 2. 迁移旧书籍的数据（阅读进度、书签等）
      newBook.durChapterIndex = oldBook.durChapterIndex;
      newBook.durChapterPos = oldBook.durChapterPos;
      newBook.durChapterTitle = oldBook.durChapterTitle;
      newBook.group = oldBook.group;
      newBook.customCoverUrl = oldBook.customCoverUrl;

      // 迁移 variableMap
      oldBook.variableMap.forEach((key, value) {
        newBook.putVariable(key, value);
      });

      // 3. 保存新书籍到数据库
      await bookDao.insertBook(book: newBook);

      // 4. 删除旧的 SearchBook 记录（根据 bookUrl）
      final oldSearchBook = SearchBook(
        name: oldBook.name,
        author: oldBook.author,
        kind: '',
        wordCount: '',
        latestChapterTitle: '',
        origin: oldBook.origin,
        originName: '',
        coverUrl: oldBook.coverUrl,
        bookUrl: oldBook.bookUrl,
        intro: '',
        tocUrl: '',
        time: DateTime.now().millisecondsSinceEpoch,
        respondTime: 0,
        variable: '{}',
      );
      await searchBookDao.deleteSearchBook(searchBook: oldSearchBook);

      // 5. 更新状态
      state = state.copyWith(book: newBook, isLoading: false);

      print('ChangeSource: 成功切换到书源 - ${searchBook.origin}');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '切换失败: $e');
      print('ChangeSource: 切换书源异常');
      rethrow;
    }
  }

  /// 取消搜索
  Future<void> cancelSearch() async {
    if (_searchCompleter != null && !_searchCompleter!.isCompleted) {
      _searchCompleter!.completeError(Exception('Cancelled'));
    }
    state = state.copyWith(isLoading: false, progressText: '已取消');
  }

  /// 并发搜索（类似 changecover 模块的实现）
  Future<void> _parallelSearch(
    List sources,
    String bookName,
    String bookAuthor,
  ) async {
    // 限制并发数（默认 3 个并发）
    const concurrency = 3;
    final futures = <Future<void>>[];
    final searchResults = <SearchBook>[];

    for (int i = 0; i < sources.length; i++) {
      // 检查是否已取消
      if (_searchCompleter?.isCompleted ?? false) {
        break;
      }

      final source = sources[i];

      // 添加搜索任务
      final future = _searchSingleSource(
        source,
        bookName,
        bookAuthor,
        searchResults,
        sources.length,
      );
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

    // 更新最终状态
    state = state.copyWith(
      isLoading: false,
      searchResults: searchResults,
      progressText: '搜索完成，找到 ${searchResults.length} 个结果',
    );
  }

  /// 搜索单个书源
  Future<void> _searchSingleSource(
    dynamic source,
    String bookName,
    String bookAuthor,
    List<SearchBook> searchResults,
    int totalSources,
  ) async {
    try {
      // 检查是否已取消
      if (_searchCompleter?.isCompleted ?? false) {
        throw Exception('Cancelled');
      }

      // 调用 WebBook 搜索（带超时）
      final results = await WebBook.searchBookAwait(
        source,
        bookName,
        shouldBreak: (size) => size > 0, // 找到第一个结果就停止
      ).timeout(const Duration(seconds: 60));

      // 过滤出匹配的作者
      final matchedResults = results.where((r) {
        return r.author.contains(bookAuthor);
      }).toList();

      searchResults.addAll(matchedResults);

      // 更新进度
      state = state.copyWith(
        progress: searchResults.length,
        progressText: '${searchResults.length}/$totalSources',
        searchResults: List.from(searchResults),
      );
    } catch (e) {
      if (e.toString().contains('Cancelled')) {
        rethrow; // 重新抛出取消异常
      }
      print('ChangeSource: 搜索书源失败 - ${source.bookSourceName}');
    }
  }

  /// 重新搜索
  Future<void> retrySearch() async {
    final book = state.book;
    if (book == null) return;

    await searchOtherSources(book);
  }

  /// 置顶书源（对应原项目 ChangeBookSourceViewModel.topSource Line 495-506）
  void topSource(SearchBook searchBook) {
    final results = List<SearchBook>.from(state.searchResults);
    results.remove(searchBook);
    results.insert(0, searchBook);
    state = state.copyWith(searchResults: results);
  }

  /// 置底书源（对应原项目 ChangeBookSourceViewModel.bottomSource Line 508-519）
  void bottomSource(SearchBook searchBook) {
    final results = List<SearchBook>.from(state.searchResults);
    results.remove(searchBook);
    results.add(searchBook);
    state = state.copyWith(searchResults: results);
  }
}

/// ChangeSource Provider
final changeSourceViewModelProvider =
    StateNotifierProvider<ChangeSourceViewModel, ChangeSourceState>(
      (ref) => ChangeSourceViewModel(),
    );
