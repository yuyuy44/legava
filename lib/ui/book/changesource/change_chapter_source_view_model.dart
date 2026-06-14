import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/data/entities/search_book.dart';
import 'package:legado_flutter/models/web_book/web_book.dart';
import 'package:legado_flutter/helpers/book/book_help.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/source/source_help.dart';
import 'package:legado_flutter/constants/app_log.dart';

/// 章节换源状态（对应原项目 ChangeChapterSourceViewModel）
class ChangeChapterSourceState {
  final Book? book;
  final List<SearchBook> searchResults;
  final bool isLoading;
  final String? error;
  final int progress;
  final String progressText;
  final int chapterIndex;
  final String chapterTitle;
  final BookChapter? currentChapter;
  final List<String> groups;
  final String selectedGroup;
  final String screenKey;

  const ChangeChapterSourceState({
    this.book,
    this.searchResults = const [],
    this.isLoading = false,
    this.error,
    this.progress = 0,
    this.progressText = '',
    this.chapterIndex = 0,
    this.chapterTitle = '',
    this.currentChapter,
    this.groups = const [],
    this.selectedGroup = '',
    this.screenKey = '',
  });

  /// 获取当前源名称
  String get currentSourceName => book?.originName ?? '';

  /// 获取当前源 URL
  String? get currentSourceUrl => book?.origin;

  ChangeChapterSourceState copyWith({
    Book? book,
    List<SearchBook>? searchResults,
    bool? isLoading,
    String? error,
    int? progress,
    String? progressText,
    int? chapterIndex,
    String? chapterTitle,
    BookChapter? currentChapter,
    List<String>? groups,
    String? selectedGroup,
    String? screenKey,
  }) {
    return ChangeChapterSourceState(
      book: book ?? this.book,
      searchResults: searchResults ?? this.searchResults,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      progress: progress ?? this.progress,
      progressText: progressText ?? this.progressText,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      chapterTitle: chapterTitle ?? this.chapterTitle,
      currentChapter: currentChapter ?? this.currentChapter,
      groups: groups ?? this.groups,
      selectedGroup: selectedGroup ?? this.selectedGroup,
      screenKey: screenKey ?? this.screenKey,
    );
  }
}

/// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel）
class ChangeChapterSourceViewModel
    extends StateNotifier<ChangeChapterSourceState> {
  final bookDao = appDb.bookDao;
  final bookSourceDao = appDb.bookSourceDao;
  final bookChapterDao = appDb.bookChapterDao;
  final searchBookDao = appDb.searchBookDao;

  /// 是否已停止搜索
  bool _isStopped = false;

  /// 搜索完成回调（对应原项目 searchFinishCallback）
  Function(bool isEmpty)? searchFinishCallback;

  ChangeChapterSourceViewModel() : super(const ChangeChapterSourceState());

  /// 初始化章节信息（对应原项目 initData Line 18-26）
  Future<void> initChapter(String bookUrl, int chapterIndex) async {
    try {
      final book = await bookDao.getBook(bookUrl);
      if (book == null) {
        state = state.copyWith(error: '书籍不存在');
        return;
      }

      final chapter = await bookChapterDao.getChapterByIndex(
        bookUrl,
        chapterIndex,
      );

      // 加载分组列表（对应原项目 initLiveData 中 flowEnabledGroups）
      final groups = await bookSourceDao.allEnabledGroups();

      state = state.copyWith(
        book: book,
        chapterIndex: chapterIndex,
        chapterTitle: chapter?.title ?? '',
        currentChapter: chapter,
        groups: groups,
        selectedGroup: AppConfig.instance.searchGroup,
      );

      // 开始搜索
      await _searchOtherSources(book);
    } catch (e) {
      state = state.copyWith(error: '初始化失败: $e');
      AppLog().put('ChangeChapterSource: 初始化失败', error: e);
    }
  }

  /// 内部方法：搜索其他书源
  Future<void> _searchOtherSources(Book book) async {
    _isStopped = false;
    state = state.copyWith(isLoading: true, error: null);

    try {
      // 获取书源列表（根据分组筛选，对应原项目 startSearch 中 searchGroup 逻辑）
      List<dynamic> allSources;
      final searchGroup = state.selectedGroup;

      if (searchGroup.isEmpty) {
        allSources = await bookSourceDao.allEnabled;
      } else {
        allSources = await bookSourceDao.getEnabledByGroup(searchGroup);
        if (allSources.isEmpty) {
          // 分组无书源时回退到全部
          AppConfig.instance.searchGroup = '';
          state = state.copyWith(selectedGroup: '');
          allSources = await bookSourceDao.allEnabled;
        }
      }

      // 排除当前书源
      final otherSources = allSources
          .where((s) => s.bookSourceUrl != book.origin)
          .toList();

      if (otherSources.isEmpty) {
        state = state.copyWith(isLoading: false, error: '没有其他可用的书源');
        return;
      }

      final searchResults = <SearchBook>[];
      var completedCount = 0;
      final checkAuthor = AppConfig.instance.changeSourceCheckAuthor;

      // 逐个搜索书源（对应原项目 flow + mapParallel）
      for (final source in otherSources) {
        // 检查是否已停止
        if (_isStopped) {
          state = state.copyWith(
            isLoading: false,
            searchResults: searchResults,
          );
          return;
        }

        try {
          // 调用 WebBook 搜索
          final results = await WebBook.searchBookAwait(
            source,
            book.name,
            shouldBreak: (size) => size > 0,
          ).timeout(const Duration(seconds: 30));

          // 过滤匹配的结果
          for (final searchBook in results) {
            if (checkAuthor && book.author.isNotEmpty) {
              if (_isAuthorMatch(searchBook.author, book.author)) {
                searchResults.add(searchBook);
              }
            } else {
              searchResults.add(searchBook);
            }
          }

          completedCount++;
          state = state.copyWith(
            progress: completedCount,
            progressText: '找到${searchResults.length} 已搜索$completedCount/${otherSources.length}',
            searchResults: List.from(searchResults),
          );
        } catch (e) {
          AppLog().put('ChangeChapterSource: 搜索书源失败 - ${source.bookSourceName}', error: e);
          completedCount++;
        }
      }

      state = state.copyWith(
        isLoading: false,
        searchResults: searchResults,
        progressText: '搜索完成，找到 ${searchResults.length} 个结果',
      );

      // 搜索完成回调（对应原项目 searchFinishCallback）
      searchFinishCallback?.call(searchResults.isEmpty);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '搜索失败: $e');
      AppLog().put('ChangeChapterSource: 搜索异常', error: e);
    }
  }

  /// 检查作者是否匹配
  bool _isAuthorMatch(String? searchAuthor, String currentAuthor) {
    if (searchAuthor == null || searchAuthor.isEmpty) return false;
    return searchAuthor.contains(currentAuthor) ||
        currentAuthor.contains(searchAuthor);
  }

  /// 重试搜索
  Future<void> retrySearch() async {
    final book = state.book;
    if (book != null) {
      await _searchOtherSources(book);
    }
  }

  /// 开始或停止搜索（对应原项目 startOrStopSearch）
  void startOrStopSearch() {
    if (state.isLoading) {
      stopSearch();
    } else {
      final book = state.book;
      if (book != null) {
        _searchOtherSources(book);
      }
    }
  }

  /// 停止搜索（对应原项目 stopSearch）
  void stopSearch() {
    _isStopped = true;
    state = state.copyWith(isLoading: false);
  }

  /// 刷新搜索（对应原项目 refresh）
  Future<void> refresh() async {
    final book = state.book;
    if (book != null) {
      await _searchOtherSources(book);
    }
  }

  /// 筛选搜索结果（对应原项目 screen）
  void screen(String? key) {
    final trimmedKey = key?.trim() ?? '';
    state = state.copyWith(screenKey: trimmedKey);
  }

  /// 获取筛选后的搜索结果
  List<SearchBook> get filteredResults {
    if (state.screenKey.isEmpty) {
      return state.searchResults;
    }
    return state.searchResults.where((item) {
      final key = state.screenKey.toLowerCase();
      return item.originName.toLowerCase().contains(key) ||
          item.name.toLowerCase().contains(key) ||
          item.author.toLowerCase().contains(key);
    }).toList();
  }

  /// 切换分组（对应原项目 onMenuItemClick 中 source_group 逻辑）
  Future<void> changeGroup(String group) async {
    state = state.copyWith(selectedGroup: group);
    AppConfig.instance.searchGroup = group;

    // 停止当前搜索并重新搜索
    stopSearch();
    final book = state.book;
    if (book != null) {
      state = state.copyWith(searchResults: []);
      await _searchOtherSources(book);
    }
  }

  /// 切换到全部分组（对应原项目 "全部分组" 逻辑）
  Future<void> changeToAllGroup() async {
    await changeGroup('');
  }

  /// 置顶书源（对应原项目 ChangeBookSourceViewModel.topSource）
  void topSource(SearchBook searchBook) {
    final results = List<SearchBook>.from(state.searchResults);
    results.remove(searchBook);
    results.insert(0, searchBook);
    state = state.copyWith(searchResults: results);
  }

  /// 置底书源（对应原项目 ChangeBookSourceViewModel.bottomSource）
  void bottomSource(SearchBook searchBook) {
    final results = List<SearchBook>.from(state.searchResults);
    results.remove(searchBook);
    results.add(searchBook);
    state = state.copyWith(searchResults: results);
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
      AppLog().put('ChangeChapterSource: 禁用书源失败 - ${searchBook.origin}', error: e);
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
      AppLog().put('ChangeChapterSource: 删除书源失败 - ${searchBook.origin}', error: e);
    }
  }

  /// 获取章节内容（对应原项目 getContent Line 28-44）
  Future<String?> getContent(
    Book book,
    BookChapter chapter,
    String? nextChapterUrl,
  ) async {
    try {
      final bookSource = await bookSourceDao.getBookSource(book.origin);
      if (bookSource == null) {
        throw Exception('书源不存在');
      }

      // 调用 WebBook.getContentAwait 获取章节内容
      final content = await WebBook.getContentAwait(
        bookSource,
        book,
        chapter,
        nextChapterUrl: nextChapterUrl,
        needSave: false,
      );

      return content;
    } catch (e) {
      AppLog().put('ChangeChapterSource: 获取章节内容失败', error: e);
      rethrow;
    }
  }

  /// 替换章节内容（对应原项目 replaceContent）
  Future<void> replaceContent(String newContent) async {
    final book = state.book;
    final chapter = state.currentChapter;

    if (book == null || chapter == null) {
      state = state.copyWith(error: '书籍或章节不存在');
      return;
    }

    try {
      // 获取书源
      final bookSource = await bookSourceDao.getBookSource(book.origin);
      if (bookSource == null) {
        throw Exception('书源不存在');
      }

      // 1. 更新 BookChapter 的 url（指向新书源）
      final updatedChapter = chapter.copyWith(
        url: newContent, // 这里 newContent 实际上是新的章节 URL
      );
      await bookChapterDao.updateChapter(updatedChapter);

      // 2. 保存新的章节内容到缓存
      await BookHelp.saveContent(bookSource, book, updatedChapter, newContent);

      state = state.copyWith(isLoading: false, error: null);
    } catch (e) {
      state = state.copyWith(error: '替换内容失败: $e');
      AppLog().put('ChangeChapterSource: 替换内容失败', error: e);
    }
  }
}

/// Provider
final changeChapterSourceProvider =
    StateNotifierProvider<
      ChangeChapterSourceViewModel,
      ChangeChapterSourceState
    >((ref) => ChangeChapterSourceViewModel());
