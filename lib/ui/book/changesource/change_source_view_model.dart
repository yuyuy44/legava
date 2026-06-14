import 'dart:async';

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/data/entities/book_source.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/source_config.dart';
import 'package:legado_flutter/helpers/source/source_help.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';
import 'package:legado_flutter/constants/app_log.dart'; // AppLog

/// 换源状态
class ChangeSourceState {
  final Book? book;
  final List<SearchBook> searchResults;
  final bool isLoading;
  final String? error;
  final int searchedCount; // 已搜索书源数
  final int totalSourceCount; // 总书源数
  final String currentSourceName; // 当前搜索的书源名称
  final List<String> groups; // 书源分组列表
  final String selectedGroup; // 当前选中的分组
  final String screenKey; // 筛选关键词（对应原项目 screenKey）

  const ChangeSourceState({
    this.book,
    this.searchResults = const [],
    this.isLoading = false,
    this.error,
    this.searchedCount = 0,
    this.totalSourceCount = 0,
    this.currentSourceName = '',
    this.groups = const [],
    this.selectedGroup = '',
    this.screenKey = '',
  });

  /// 获取进度文本（对应原项目 changeSourceProgress）
  /// 格式："找到X 已搜索Y/总数Z 当前W"（对应原项目 R.string.change_source_progress）
  String get progressText {
    if (totalSourceCount == 0) return '';
    return '找到${searchResults.length} 已搜索$searchedCount/总数$totalSourceCount 当前$currentSourceName';
  }

  ChangeSourceState copyWith({
    Book? book,
    List<SearchBook>? searchResults,
    bool? isLoading,
    String? error,
    int? searchedCount,
    int? totalSourceCount,
    String? currentSourceName,
    List<String>? groups,
    String? selectedGroup,
    String? screenKey,
  }) {
    return ChangeSourceState(
      book: book ?? this.book,
      searchResults: searchResults ?? this.searchResults,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      searchedCount: searchedCount ?? this.searchedCount,
      totalSourceCount: totalSourceCount ?? this.totalSourceCount,
      currentSourceName: currentSourceName ?? this.currentSourceName,
      groups: groups ?? this.groups,
      selectedGroup: selectedGroup ?? this.selectedGroup,
      screenKey: screenKey ?? this.screenKey,
    );
  }
}

/// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）
class ChangeSourceViewModel extends StateNotifier<ChangeSourceState> {
  final bookDao = appDb.bookDao;
  final bookSourceDao = appDb.bookSourceDao;
  final searchBookDao = appDb.searchBookDao;

  /// 是否已停止搜索
  bool _isStopped = false;

  /// 搜索完成回调（对应原项目 searchFinishCallback）
  Function(bool isEmpty)? searchFinishCallback;

  ChangeSourceViewModel() : super(const ChangeSourceState());

  /// 初始化 - 加载当前书籍信息和分组列表
  Future<void> init(String bookUrl) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final book = await bookDao.getBook(bookUrl);
      if (book == null) {
        state = state.copyWith(isLoading: false, error: '未找到书籍');
        return;
      }

      // 加载分组列表（对应原项目 initLiveData 中 flowEnabledGroups）
      final groups = await bookSourceDao.allEnabledGroups();

      state = state.copyWith(
        book: book,
        isLoading: false,
        groups: groups,
        selectedGroup: AppConfig.instance.searchGroup,
      );

      // 开始搜索其他书源
      await searchOtherSources(book);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '初始化失败: $e');
    }
  }

  /// 搜索其他书源（对应原项目 startSearch）
  ///
  /// 改为逐个搜索书源，支持停止/继续（对应原项目 search 方法中的 flow + mapParallel）
  Future<void> searchOtherSources(Book book) async {
    final bookName = book.name;
    final bookAuthor = book.author;

    _isStopped = false;

    state = state.copyWith(
      isLoading: true,
      searchedCount: 0,
      currentSourceName: '',
      error: null,
    );

    try {
      // 1. 获取书源列表（根据分组筛选，对应原项目 startSearch 中 searchGroup 逻辑）
      List<BookSource> sources;
      final searchGroup = state.selectedGroup;

      if (searchGroup.isEmpty) {
        sources = await bookSourceDao.allEnabled;
      } else {
        sources = await bookSourceDao.getEnabledByGroup(searchGroup);
        if (sources.isEmpty) {
          // 分组无书源时回退到全部（对应原项目 startSearch Line 200-206）
          AppConfig.instance.searchGroup = '';
          state = state.copyWith(selectedGroup: '');
          sources = await bookSourceDao.allEnabled;
        }
      }

      // 排除当前书源
      final otherSources = sources
          .where((s) => s.bookSourceUrl != book.origin)
          .toList();

      if (otherSources.isEmpty) {
        state = state.copyWith(isLoading: false, error: '没有其他可用的书源');
        return;
      }

      state = state.copyWith(totalSourceCount: otherSources.length);

      // 2. 逐个搜索书源（对应原项目 search 方法中的 flow + onEachIndexed）
      final searchResults = <SearchBook>[];
      final checkAuthor = AppConfig.instance.changeSourceCheckAuthor;

      for (int i = 0; i < otherSources.length; i++) {
        // 检查是否已停止
        if (_isStopped) {
          state = state.copyWith(
            isLoading: false,
            searchResults: searchResults,
          );
          return;
        }

        final source = otherSources[i];

        // 更新进度（对应原项目 _changeSourceProgress.update）
        state = state.copyWith(
          searchedCount: i,
          currentSourceName: source.bookSourceName,
        );

        try {
          // 搜索单个书源（带超时，对应原项目 withTimeout(60000L)）
          final results = await WebBook.searchBookAwait(
            source,
            bookName,
          ).timeout(const Duration(seconds: 60));

          // 过滤匹配的结果
          for (final searchBook in results) {
            if (checkAuthor && bookAuthor.isNotEmpty) {
              if (_isAuthorMatch(searchBook.author, bookAuthor)) {
                searchResults.add(searchBook);
              }
            } else {
              searchResults.add(searchBook);
            }
          }

          // 实时更新搜索结果（对应原项目 searchCallback.searchSuccess）
          state = state.copyWith(searchResults: List.from(searchResults));
        } catch (e) {
          // 忽略单个书源的错误（对应原项目 catch (_: Throwable)）
        }
      }

      // 搜索完成
      state = state.copyWith(
        isLoading: false,
        searchedCount: otherSources.length,
        currentSourceName: '',
        searchResults: searchResults,
      );

      // 搜索完成回调（对应原项目 searchFinishCallback）
      searchFinishCallback?.call(searchResults.isEmpty);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '搜索失败: $e');
    }
  }

  /// 检查作者是否匹配
  bool _isAuthorMatch(String? searchAuthor, String currentAuthor) {
    if (searchAuthor == null || searchAuthor.isEmpty) return false;
    return searchAuthor.contains(currentAuthor) ||
        currentAuthor.contains(searchAuthor);
  }

  /// 开始或停止搜索（对应原项目 startOrStopSearch）
  void startOrStopSearch() {
    if (state.isLoading) {
      stopSearch();
    } else {
      final book = state.book;
      if (book != null) {
        searchOtherSources(book);
      }
    }
  }

  /// 停止搜索（对应原项目 stopSearch）
  void stopSearch() {
    _isStopped = true;
    state = state.copyWith(isLoading: false);
  }

  /// 切换分组（对应原项目 onMenuItemClick 中 source_group 逻辑）
  Future<void> changeGroup(String group) async {
    state = state.copyWith(selectedGroup: group);
    AppConfig.instance.searchGroup = group;

    // 停止当前搜索并重新搜索
    stopSearch();
    final book = state.book;
    if (book != null) {
      // 清空搜索结果
      state = state.copyWith(searchResults: []);
      await searchOtherSources(book);
    }
  }

  /// 切换到全部分组（对应原项目 "全部分组" 逻辑）
  Future<void> changeToAllGroup() async {
    await changeGroup('');
  }

  /// 禁用书源（对应原项目 disableSource）
  Future<void> disableSource(SearchBook searchBook) async {
    try {
      final source = await bookSourceDao.getBookSource(searchBook.origin);
      if (source != null) {
        source.enabled = false;
        await bookSourceDao.updateBookSource(source);
      }

      // 从搜索结果中移除
      final results = List<SearchBook>.from(state.searchResults);
      results.removeWhere((s) => s.origin == searchBook.origin);
      state = state.copyWith(searchResults: results);
    } catch (e) {
      AppLog().put('ChangeSource: 禁用书源失败 - ${searchBook.origin}', error: e);
    }
  }

  /// 删除书源（对应原项目 del）
  Future<void> deleteSource(SearchBook searchBook) async {
    try {
      await SourceHelp.deleteBookSource(searchBook.origin);

      // 从搜索结果中移除
      final results = List<SearchBook>.from(state.searchResults);
      results.removeWhere((s) => s.origin == searchBook.origin);
      state = state.copyWith(searchResults: results);
    } catch (e) {
      AppLog().put('ChangeSource: 删除书源失败 - ${searchBook.origin}', error: e);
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
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '切换失败: $e');
      rethrow;
    }
  }

  /// 获取目录（对应原项目 getToc）
  Future<Result<Pair<List<BookChapter>, BookSource>>> getToc(Book book) async {
    try {
      final source = await bookSourceDao.getBookSource(book.origin);
      if (source == null) {
        return Result.error(Exception('书源不存在'));
      }

      if (book.tocUrl.isEmpty) {
        await WebBook.getBookInfoAwait(source, book);
      }

      final toc = await WebBook.getChapterListAwait(source, book);
      return Result.success(Pair(toc, source));
    } catch (e) {
      return Result.error(e is Exception ? e : Exception(e.toString()));
    }
  }

  /// 置顶书源（对应原项目 topSource，持久化到数据库 BookSource.customOrder）
  Future<void> topSource(SearchBook searchBook) async {
    try {
      // 获取最小排序值 - 1（对应原项目 appDb.bookSourceDao.minOrder - 1）
      final minOrder = await bookSourceDao.minOrder;
      final newOrder = minOrder - 1;

      // 更新 BookSource 的 customOrder（对应原项目 source.customOrder = newOrder; appDb.bookSourceDao.update(source)）
      await bookSourceDao.upOrder(
        bookSourceUrl: searchBook.origin,
        customOrder: newOrder,
      );

      // 更新 SearchBook 的 originOrder（对应原项目 searchBook.originOrder = newOrder; appDb.searchBookDao.update(searchBook)）
      searchBook.originOrder = newOrder;
      await searchBookDao.updateSearchBook(searchBook: searchBook);

      // 重新排序搜索结果（对应原项目 comparatorBase 中 thenBy { it.originOrder }）
      final results = List<SearchBook>.from(state.searchResults);
      results.remove(searchBook);
      results.insert(0, searchBook);
      state = state.copyWith(searchResults: results);
    } catch (e) {
      AppLog().put('ChangeSource: 置顶失败', error: e);
    }
  }

  /// 置底书源（对应原项目 bottomSource，持久化到数据库 BookSource.customOrder）
  Future<void> bottomSource(SearchBook searchBook) async {
    try {
      // 获取最大排序值 + 1（对应原项目 appDb.bookSourceDao.maxOrder + 1）
      final maxOrder = await bookSourceDao.maxOrder;
      final newOrder = maxOrder + 1;

      // 更新 BookSource 的 customOrder
      await bookSourceDao.upOrder(
        bookSourceUrl: searchBook.origin,
        customOrder: newOrder,
      );

      // 更新 SearchBook 的 originOrder
      searchBook.originOrder = newOrder;
      await searchBookDao.updateSearchBook(searchBook: searchBook);

      // 重新排序搜索结果
      final results = List<SearchBook>.from(state.searchResults);
      results.remove(searchBook);
      results.add(searchBook);
      state = state.copyWith(searchResults: results);
    } catch (e) {
      AppLog().put('ChangeSource: 置底失败', error: e);
    }
  }

  /// 设置书源评分（对应原项目 setBookScore）
  void setBookScore(SearchBook searchBook, int score) {
    SourceConfig.setBookScore(
      searchBook.origin,
      searchBook.name,
      searchBook.author,
      score,
    );
    // 触发 UI 刷新
    state = state.copyWith();
  }

  /// 获取书源评分（对应原项目 getBookScore）
  int getBookScore(SearchBook searchBook) {
    return SourceConfig.getBookScore(
      searchBook.origin,
      searchBook.name,
      searchBook.author,
    );
  }

  /// 筛选搜索结果（对应原项目 screen）
  void screen(String? key) {
    state = state.copyWith(screenKey: key?.trim() ?? '');
    // 从数据库重新加载搜索结果（对应原项目 getDbSearchBooks）
    _loadDbSearchBooks();
  }

  /// 刷新当前源标记（对应原项目 SOURCE_CHANGED 事件处理）
  void refreshCurrentSource() {
    // 触发 UI 刷新（对应原项目 adapter.notifyItemRangeChanged）
    state = state.copyWith();
  }

  /// 从数据库加载搜索结果（对应原项目 getDbSearchBooks）
  Future<void> _loadDbSearchBooks() async {
    try {
      final name = state.book?.name ?? '';
      final author = state.book?.author ?? '';
      final checkAuthor = AppConfig.instance.changeSourceCheckAuthor;
      final searchGroup = state.selectedGroup;

      List<SearchBook> results;
      if (state.screenKey.isEmpty) {
        if (checkAuthor) {
          results = await searchBookDao.changeSourceByGroup(
            name,
            author,
            searchGroup,
          );
        } else {
          results = await searchBookDao.changeSourceByGroup(
            name,
            '',
            searchGroup,
          );
        }
      } else {
        if (checkAuthor) {
          results = await searchBookDao.changeSourceSearch(
            name,
            author,
            state.screenKey,
            searchGroup,
          );
        } else {
          results = await searchBookDao.changeSourceSearch(
            name,
            '',
            state.screenKey,
            searchGroup,
          );
        }
      }

      state = state.copyWith(searchResults: results);
    } catch (e) {
      // 忽略数据库查询错误
    }
  }
}

/// 简单的 Result 类
class Result<T> {
  final T? data;
  final Exception? error;

  Result.success(this.data) : error = null;
  Result.error(this.error) : data = null;

  bool get isSuccess => error == null;
}

/// 简单的 Pair 类
class Pair<A, B> {
  final A first;
  final B second;

  Pair(this.first, this.second);
}

/// ChangeSource Provider
final changeSourceViewModelProvider =
    StateNotifierProvider<ChangeSourceViewModel, ChangeSourceState>(
      (ref) => ChangeSourceViewModel(),
    );
