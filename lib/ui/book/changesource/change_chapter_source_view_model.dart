import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/book/content_processor.dart';
import 'package:legava/helpers/concurrent_rate_limiter.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/source_config.dart';
import 'package:legava/helpers/source/source_help.dart';
import 'package:legava/view_models/web_book.dart';
import 'package:legava/ui/book/changesource/chapter_source_automation.dart';
import 'package:legava/ui/book/changesource/change_source_result_options.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/book_chapter_dao.dart';
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/dao/book_source_dao.dart';
import 'package:legava/data/dao/search_book_dao.dart';
part 'change_chapter_source_view_model.g.dart';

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

  /// TOC 面板相关状态
  final bool tocVisible;
  final List<BookChapter> tocList;
  final int durChapterIndex;
  final bool loadingToc;
  final SearchBook? selectedSearchBook;

  /// 批量换源自动化状态（对应上游 automationState）
  final ChapterSourceAutomationState automation;

  /// TOC 面板多选的目标章节索引（对应上游 targetPositions）
  final Set<int> selectedTocIndexes;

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
    this.tocVisible = false,
    this.tocList = const [],
    this.durChapterIndex = 0,
    this.loadingToc = false,
    this.selectedSearchBook,
    this.automation = const ChapterAutomationIdle(),
    this.selectedTocIndexes = const {},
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
    bool? tocVisible,
    List<BookChapter>? tocList,
    int? durChapterIndex,
    bool? loadingToc,
    SearchBook? selectedSearchBook,
    ChapterSourceAutomationState? automation,
    Set<int>? selectedTocIndexes,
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
      tocVisible: tocVisible ?? this.tocVisible,
      tocList: tocList ?? this.tocList,
      durChapterIndex: durChapterIndex ?? this.durChapterIndex,
      loadingToc: loadingToc ?? this.loadingToc,
      selectedSearchBook: selectedSearchBook ?? this.selectedSearchBook,
      automation: automation ?? this.automation,
      selectedTocIndexes: selectedTocIndexes ?? this.selectedTocIndexes,
    );
  }
}

/// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel，继承自 ChangeBookSourceViewModel）
@Riverpod()
class ChangeChapterSourceViewModel extends _$ChangeChapterSourceViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookDao get bookDao => _appDb.bookDao;
  BookSourceDao get bookSourceDao => _appDb.bookSourceDao;
  BookChapterDao get bookChapterDao => _appDb.bookChapterDao;
  SearchBookDao get searchBookDao => _appDb.searchBookDao;
  // filteredResults 缓存：避免 build() 中每次重建都重新过滤（搜索结果追加时高频触发）
  List<SearchBook>? _filteredCacheValue;
  List<SearchBook>? _filteredCacheRef;
  String _filteredCacheKey = '\x00';

  /// 是否已停止搜索
  bool _isStopped = false;

  /// 搜索完成回调（对应原项目 searchFinishCallback）
  Function(bool isEmpty)? searchFinishCallback;

  /// 目录缓存（对应原项目 tocMap: `ConcurrentHashMap<String, List<BookChapter>>`）
  final Map<String, List<BookChapter>> _tocMap = {};

  /// 书籍缓存（对应原项目 bookMap: `ConcurrentHashMap<String, Book>`）
  final Map<String, Book> _bookMap = {};

  /// tocMap 中缓存的总章节数（对应原项目 tocMapChapterCount）
  int _tocMapChapterCount = 0;

  /// 章节号正则（对应原项目 chapterNumRegex）
  static final RegExp _chapterNumRegex = RegExp(r'^\[(\d+)]');

  /// 搜索结果列表（对应原项目 searchBooks: Collections.synchronizedList）
  final List<SearchBook> _searchBooks = [];

  /// family 参数：书籍地址与章节序号
  ///
  /// 每章一份独立实例与 state，换一章换源不会残留上一章的搜索结果、
  /// 目录与选中项。autoDispose 使对话框关闭即释放。
  late final String _bookUrl;
  late final int _chapterIndex;

  @override
  ChangeChapterSourceState build(String bookUrl, int chapterIndex) {
    _bookUrl = bookUrl;
    _chapterIndex = chapterIndex;
    return const ChangeChapterSourceState();
  }

  /// 初始化章节信息（对应原项目 initData Line 18-26）
  Future<void> initChapter() async {
    final bookUrl = _bookUrl;
    final chapterIndex = _chapterIndex;
    // 无需手动重置：改为 family 后本实例就是这一章专属的，
    // build() 返回的已是初始状态。
    try {
      final book = await bookDao.getBook(bookUrl);
      if (book == null) {
        if (!ref.mounted) return;
        state = state.copyWith(error: AppI18n.t('book_not_exist'));
        return;
      }

      final chapter = await bookChapterDao.getChapterByIndex(
        bookUrl,
        chapterIndex,
      );

      // 加载分组列表（对应原项目 initLiveData 中 flowEnabledGroups）
      final groups = await bookSourceDao.allEnabledGroups();

      if (!ref.mounted) return;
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
      if (!ref.mounted) return;
      state = state.copyWith(error: I18nFmt.initFailedArg(e));
      AppLog().put('ChangeChapterSource: 初始化失败', error: e);
    }
  }

  /// 内部方法：并行搜索其他书源（对应原项目 startSearch + search）
  Future<void> _searchOtherSources(Book book) async {
    _isStopped = false;
    state = state.copyWith(isLoading: true);

    try {
      // 清空旧数据
      if (_searchBooks.isNotEmpty) {
        await searchBookDao.deleteSearchBook(searchBookList: _searchBooks);
        _searchBooks.clear();
      }
      _tocMap.clear();
      _bookMap.clear();
      _tocMapChapterCount = 0;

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
          if (!ref.mounted) return;
          state = state.copyWith(selectedGroup: '');
          allSources = await bookSourceDao.allEnabled;
        }
      }

      // 排除当前书源
      final otherSources = allSources
          .where((s) => s.bookSourceUrl != book.origin)
          .toList();

      if (otherSources.isEmpty) {
        if (!ref.mounted) return;
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('no_other_source_available'),
        );
        return;
      }

      final totalSources = otherSources.length;
      var completedCount = 0;
      final checkAuthor = AppConfig.instance.changeSourceCheckAuthor;

      // 并行搜索书源（对应原项目 flow.mapParallel(threadCount)）
      final threadCount = AppConfig.instance.threadCount;
      final maxConcurrent = threadCount.clamp(1, 64);
      final semaphore = _Semaphore(maxConcurrent);
      final futures = <Future<void>>[];

      for (final source in otherSources) {
        if (_isStopped) break;

        await semaphore.acquire();
        if (_isStopped) {
          semaphore.release();
          break;
        }

        final bookSource = source as BookSource;
        final future =
            _searchSource(
              bookSource,
              book.name,
              book.author,
              checkAuthor,
            ).whenComplete(() {
              semaphore.release();
              completedCount++;
              if (!_isStopped) {
                if (!ref.mounted) return;
                state = state.copyWith(
                  progress: completedCount,
                  progressText: AppI18n.tFormat(
                    'search_progress_found_searched_arg',
                    [_searchBooks.length, completedCount, totalSources],
                  ),
                );
              }
            });

        futures.add(future);
      }

      await Future.wait(futures);

      if (!_isStopped) {
        // 应用排序并更新状态
        final sorted = _sortSearchResults(_searchBooks);
        if (!ref.mounted) return;
        state = state.copyWith(
          isLoading: false,
          searchResults: sorted,
          progressText: I18nFmt.searchCompleteFoundCountArg(
            _searchBooks.length,
          ),
        );

        // 搜索完成回调（对应原项目 searchFinishCallback）
        searchFinishCallback?.call(_searchBooks.isEmpty);
      }
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.searchFailedArg(e),
      );
      AppLog().put('ChangeChapterSource: 搜索异常', error: e);
    }
  }

  /// 搜索单个书源（对应原项目 search(source: BookSource)）
  Future<void> _searchSource(
    BookSource source,
    String bookName,
    String bookAuthor,
    bool checkAuthor,
  ) async {
    if (_isStopped) return;

    final loadInfo = AppConfig.instance.changeSourceLoadInfo;
    final loadToc = AppConfig.instance.changeSourceLoadToc;
    final loadWordCount = AppConfig.instance.changeSourceLoadWordCount;

    try {
      // 使用 ConcurrentRateLimiter 控制并发速率
      final rateLimiter = ConcurrentRateLimiter(source);
      final concurrentRecord = await rateLimiter.getConcurrentRecord();

      try {
        // 带超时搜索（对应原项目 withTimeout(60000L)）
        final resultBooks = await WebBook.searchBookAwait(
          source,
          bookName,
          filter: (fName, fAuthor, fKind) {
            return fName == bookName &&
                (!checkAuthor || fAuthor.contains(bookAuthor));
          },
        ).timeout(const Duration(seconds: 60));

        // 处理搜索结果
        for (final searchBook in resultBooks) {
          if (_isStopped) return;

          if (loadInfo || loadToc || loadWordCount) {
            await _loadBookInfo(source, searchBook.toBook());
          } else {
            _onSearchSuccess(searchBook);
          }
        }
      } finally {
        rateLimiter.fetchEnd(concurrentRecord);
      }
    } catch (e) {
      // 忽略单个书源的错误
    }
  }

  /// 搜索成功回调（对应原项目 SourceCallback.searchSuccess）
  void _onSearchSuccess(SearchBook searchBook) {
    searchBook.releaseHtmlData();
    unawaited(searchBookDao.insertSearchBook(searchBookList: [searchBook]));

    final screenKey = state.screenKey;
    if (screenKey.isEmpty || searchBook.name.contains(screenKey)) {
      _searchBooks.add(searchBook);
      // 实时更新搜索结果
      final sorted = _sortSearchResults(_searchBooks);
      if (!ref.mounted) return;
      state = state.copyWith(searchResults: sorted);
    }
  }

  /// 加载书籍详情（对应原项目 loadBookInfo）
  Future<void> _loadBookInfo(BookSource source, Book book) async {
    if (_isStopped) return;

    try {
      if (book.tocUrl.isEmpty) {
        await WebBook.getBookInfoAwait(source, book);
      }

      final loadToc = AppConfig.instance.changeSourceLoadToc;
      final loadWordCount = AppConfig.instance.changeSourceLoadWordCount;

      if (loadToc || loadWordCount) {
        await _loadBookToc(source, book);
      } else {
        final searchBook = book.toSearchBook();
        _onSearchSuccess(searchBook);
      }
    } catch (e) {
      // 忽略加载详情的错误
    }
  }

  /// 加载书籍目录（对应原项目 loadBookToc）
  Future<void> _loadBookToc(BookSource source, Book book) async {
    if (_isStopped) return;

    try {
      final chapters = await WebBook.getChapterListAwait(source, book);

      // 缓存目录
      final primaryStr = book.origin + book.bookUrl;
      if (_tocMapChapterCount < 30000) {
        _tocMapChapterCount += chapters.length;
        _tocMap[primaryStr] = chapters;
      }

      // 缓存书籍
      _bookMap[primaryStr] = book;
      book.releaseHtmlData();

      final loadWordCount = AppConfig.instance.changeSourceLoadWordCount;

      if (loadWordCount) {
        await _loadBookWordCount(source, book, chapters);
      } else {
        final searchBook = book.toSearchBook();
        _onSearchSuccess(searchBook);
      }
    } catch (e) {
      // 忽略加载目录的错误
    }
  }

  /// 加载书籍字数（对应原项目 loadBookWordCount）
  Future<void> _loadBookWordCount(
    BookSource source,
    Book book,
    List<BookChapter> chapters,
  ) async {
    if (_isStopped) return;

    try {
      final oldBook = state.book;
      final chapterIndex = oldBook != null
          ? BookHelp.getDurChapter(oldBook, chapters)
          : chapters.length - 1;

      final safeIndex = chapterIndex.clamp(0, chapters.length - 1);
      final bookChapter = chapters[safeIndex];
      var title = bookChapter.title.trim();
      if (title.length > 20) {
        title = '${title.substring(0, 20)}…';
      }

      final startTime = DateTime.now().millisecondsSinceEpoch;
      final pair = await _getWordCountPair(
        source,
        book,
        bookChapter,
        chapters,
        safeIndex,
        title,
        oldBook,
      );
      final endTime = DateTime.now().millisecondsSinceEpoch;

      final searchBook = book.toSearchBook().copyWith(
        chapterWordCountText: pair.second,
        chapterWordCount: pair.first,
        respondTime: endTime - startTime,
      );
      _onSearchSuccess(searchBook);
    } catch (e) {
      // 忽略加载字数的错误
    }
  }

  /// 获取字数信息对（对应原项目 loadBookWordCount 中的核心逻辑）
  Future<_IntStringPair> _getWordCountPair(
    BookSource source,
    Book book,
    BookChapter bookChapter,
    List<BookChapter> chapters,
    int chapterIndex,
    String title,
    Book? oldBook,
  ) async {
    try {
      final nextChapterUrl = chapters.asMap().containsKey(chapterIndex + 1)
          ? chapters[chapterIndex + 1].url
          : null;

      var content = await WebBook.getContentAwait(
        source,
        book,
        bookChapter,
        nextChapterUrl: nextChapterUrl,
        needSave: false,
      );

      // 使用 ContentProcessor 处理内容（对应原项目 contentProcessor.getContent）
      if (oldBook != null) {
        final contentProcessor = await ContentProcessor.getAsync(oldBook);
        final processedContent = await contentProcessor.getContent(
          oldBook,
          bookChapter,
          content,
          includeTitle: false,
        );
        content = processedContent.textList.join('\n');
      }

      final len = content.length;
      return _IntStringPair(
        len,
        I18nFmt.wordCountChapterArg(chapterIndex + 1, title, len),
      );
    } catch (e) {
      return _IntStringPair(
        -1,
        AppI18n.tFormat('word_count_chapter_failed_arg', [
          chapterIndex + 1,
          title,
          e.toString(),
        ]),
      );
    }
  }

  // ==================== 排序逻辑（继承自 ChangeBookSourceViewModel）====================

  /// 排序搜索结果（对应上游 ChangeChapterSourceViewModel 继承 currentResults）
  ///
  /// 分段换源固定当前源首项，并复用全书换源的响应时间排序、字数过滤逻辑。
  List<SearchBook> _sortSearchResults(List<SearchBook> books) {
    try {
      final config = AppConfig.instance;
      final filterMode = config.changeSourceLoadWordCount
          ? ChangeSourceFilterMode.fromValue(
              config.changeSourceWordCountFilterMode,
            )
          : ChangeSourceFilterMode.off;
      final comparator = config.changeSourceSortRespondTime
          ? responseTimeComparator(_defaultComparator)
          : filterMode != ChangeSourceFilterMode.off
          ? measuredFirstComparator(_wordCountComparator)
          : config.changeSourceLoadWordCount
          ? _wordCountComparator
          : _defaultComparator;
      if (filterMode == ChangeSourceFilterMode.relative &&
          !_relativeFilterWarningShown &&
          _referenceWordCount(books) == null) {
        _relativeFilterWarningShown = true;
        AppLog().put(
          AppI18n.t('change_source_relative_word_count_unavailable'),
          toast: true,
        );
      }
      return applyChangeSourceResultOptions(
        books: books,
        filterMode: filterMode,
        minimum: config.changeSourceWordCountFilterMin,
        maximum: config.changeSourceWordCountFilterMax,
        referenceWordCount: _referenceWordCount(books),
        comparator: comparator,
        // 上游 ChangeChapterSourceViewModel.pinCurrentSource = true
        pinnedBookUrl: state.book?.bookUrl,
      );
    } catch (e) {
      AppLog().put('换源排序出错\n${e.toString()}', error: e);
      return books;
    }
  }

  bool _relativeFilterWarningShown = false;

  int? _referenceWordCount(List<SearchBook> books) {
    final pinnedUrl = state.book?.bookUrl;
    if (pinnedUrl == null) return null;
    final pinned = books.where((b) => b.bookUrl == pinnedUrl).firstOrNull;
    if (pinned == null || pinned.chapterWordCount <= 0) return null;
    return pinned.chapterWordCount;
  }

  /// 基础比较器（对应原项目 comparatorBase）
  static int _comparatorBase(SearchBook a, SearchBook b) {
    final scoreA = SourceConfig.getBookScore(a.origin, a.name, a.author);
    final scoreB = SourceConfig.getBookScore(b.origin, b.name, b.author);
    final scoreCompare = scoreB.compareTo(scoreA);
    if (scoreCompare != 0) return scoreCompare;

    final sourceScoreA = SourceConfig.getSourceScore(a.origin);
    final sourceScoreB = SourceConfig.getSourceScore(b.origin);
    return sourceScoreB.compareTo(sourceScoreA);
  }

  /// 默认比较器（对应原项目 defaultComparator）
  static int _defaultComparator(SearchBook a, SearchBook b) {
    final base = _comparatorBase(a, b);
    if (base != 0) return base;
    return a.originOrder.compareTo(b.originOrder);
  }

  /// 字数比较器（对应原项目 wordCountComparator）
  static int _wordCountComparator(SearchBook a, SearchBook b) {
    final base = _comparatorBase(a, b);
    if (base != 0) return base;

    final aOverThousand = a.chapterWordCount > 1000;
    final bOverThousand = b.chapterWordCount > 1000;
    if (aOverThousand != bOverThousand) {
      return aOverThousand ? -1 : 1;
    }

    final aChapterNum = _getChapterNum(a.chapterWordCountText);
    final bChapterNum = _getChapterNum(b.chapterWordCountText);
    final chapterCompare = bChapterNum.compareTo(aChapterNum);
    if (chapterCompare != 0) return chapterCompare;

    final wordCountCompare = b.chapterWordCount.compareTo(a.chapterWordCount);
    if (wordCountCompare != 0) return wordCountCompare;

    return a.originOrder.compareTo(b.originOrder);
  }

  /// 获取章节号（对应原项目 getChapterNum）
  static int _getChapterNum(String? wordCountText) {
    if (wordCountText == null) return -1;
    final match = _chapterNumRegex.firstMatch(wordCountText);
    return match?.group(1) != null ? int.tryParse(match!.group(1)!) ?? -1 : -1;
  }

  // ==================== 公共方法 ====================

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
        unawaited(_searchOtherSources(book));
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
    // 缓存命中：searchResults 引用未变 + screenKey 未变 → 直接返回缓存
    if (identical(_filteredCacheRef, state.searchResults) &&
        _filteredCacheKey == state.screenKey &&
        _filteredCacheValue != null) {
      return _filteredCacheValue!;
    }
    // 提取到 where 外部，避免每个 item 都重算 toLowerCase
    final key = state.screenKey.toLowerCase();
    final result = state.searchResults.where((item) {
      return item.originName.toLowerCase().contains(key) ||
          item.name.toLowerCase().contains(key) ||
          item.author.toLowerCase().contains(key);
    }).toList();
    _filteredCacheRef = state.searchResults;
    _filteredCacheKey = state.screenKey;
    _filteredCacheValue = result;
    return result;
  }

  /// 切换分组（对应原项目 onMenuItemClick 中 source_group 逻辑）
  Future<void> changeGroup(String group) async {
    state = state.copyWith(selectedGroup: group);
    AppConfig.instance.searchGroup = group;

    // 停止当前搜索并重新搜索
    stopSearch();
    final book = state.book;
    if (book != null) {
      if (!ref.mounted) return;
      state = state.copyWith(searchResults: []);
      await _searchOtherSources(book);
    }
  }

  /// 切换到全部分组（对应原项目 "全部分组" 逻辑）
  Future<void> changeToAllGroup() async {
    await changeGroup('');
  }

  /// 置顶书源（对应原项目 ChangeBookSourceViewModel.topSource）
  Future<void> topSource(SearchBook searchBook) async {
    try {
      final minOrder = await bookSourceDao.minOrder;
      final newOrder = minOrder - 1;

      await bookSourceDao.upOrder(
        bookSourceUrl: searchBook.origin,
        customOrder: newOrder,
      );

      searchBook.originOrder = newOrder;
      await searchBookDao.updateSearchBook(searchBook: searchBook);

      final results = _sortSearchResults(
        List<SearchBook>.from(state.searchResults),
      );
      if (!ref.mounted) return;
      state = state.copyWith(searchResults: results);
    } catch (e) {
      AppLog().put('ChangeChapterSource: 置顶失败', error: e);
    }
  }

  /// 置底书源（对应原项目 ChangeBookSourceViewModel.bottomSource）
  Future<void> bottomSource(SearchBook searchBook) async {
    try {
      final maxOrder = await bookSourceDao.maxOrder;
      final newOrder = maxOrder + 1;

      await bookSourceDao.upOrder(
        bookSourceUrl: searchBook.origin,
        customOrder: newOrder,
      );

      searchBook.originOrder = newOrder;
      await searchBookDao.updateSearchBook(searchBook: searchBook);

      final results = _sortSearchResults(
        List<SearchBook>.from(state.searchResults),
      );
      if (!ref.mounted) return;
      state = state.copyWith(searchResults: results);
    } catch (e) {
      AppLog().put('ChangeChapterSource: 置底失败', error: e);
    }
  }

  /// 禁用书源（对应原项目 disableSource）
  Future<void> disableSource(SearchBook searchBook) async {
    try {
      final source = await bookSourceDao.getBookSource(searchBook.origin);
      if (source != null) {
        source.enabled = false;
        await bookSourceDao.updateBookSource(source);
      }

      _searchBooks.remove(searchBook);
      final results = List<SearchBook>.from(state.searchResults);
      results.removeWhere((s) => s.origin == searchBook.origin);
      if (!ref.mounted) return;
      state = state.copyWith(searchResults: results);
    } catch (e) {
      AppLog().put(
        'ChangeChapterSource: 禁用书源失败 - ${searchBook.origin}',
        error: e,
      );
    }
  }

  /// 删除书源（对应原项目 del）
  Future<void> deleteSource(SearchBook searchBook) async {
    try {
      await SourceHelp.deleteBookSource(searchBook.origin);
      await searchBookDao.deleteSearchBook(searchBook: searchBook);

      _searchBooks.remove(searchBook);
      final results = List<SearchBook>.from(state.searchResults);
      results.removeWhere((s) => s.origin == searchBook.origin);
      if (!ref.mounted) return;
      state = state.copyWith(searchResults: results);
      // 对齐原项目架构：del 不在此处调用 autoChangeSource，
      // 由 UI 层（ChangeChapterSourceDialog）在删除当前源后判断并执行换源回调。
    } catch (e) {
      AppLog().put(
        'ChangeChapterSource: 删除书源失败 - ${searchBook.origin}',
        error: e,
      );
    }
  }

  /// 自动换源（对应原项目 autoChangeSource）
  /// 删除当前源后自动寻找同类型源并切换
  /// 返回 (book, toc, source) 三元组，或 null 表示无可用源
  Future<AutoChangeSourceResult?> autoChangeSource(int? bookType) async {
    try {
      for (final searchBook in _searchBooks) {
        if (searchBook.type == bookType) {
          final book = searchBook.toBook();
          final result = await getToc(book);
          if (result.isSuccess && result.data != null) {
            return AutoChangeSourceResult(
              book,
              result.data!.first,
              result.data!.second,
            );
          }
        }
      }
      return null;
    } catch (e) {
      AppLog().put('ChangeChapterSource: 自动换源失败', error: e);
      return null;
    }
  }

  /// 获取目录（对应原项目 getToc）
  /// 优先从 tocMap 缓存获取，缓存未命中才网络获取
  Future<Result<Pair<List<BookChapter>, BookSource>>> getToc(Book book) async {
    try {
      // 先从缓存获取
      final primaryStr = book.origin + book.bookUrl;
      final cachedToc = _tocMap[primaryStr];
      if (cachedToc != null) {
        final source = await bookSourceDao.getBookSource(book.origin);
        if (source != null) {
          return Result.success(Pair(cachedToc, source));
        }
      }

      // 缓存未命中，网络获取
      final source = await bookSourceDao.getBookSource(book.origin);
      if (source == null) {
        return Result.error(Exception('书源不存在'));
      }

      if (book.tocUrl.isEmpty) {
        await WebBook.getBookInfoAwait(source, book);
      }

      final toc = await WebBook.getChapterListAwait(source, book);

      // 缓存获取到的目录
      if (_tocMapChapterCount < 30000) {
        _tocMapChapterCount += toc.length;
        _tocMap[primaryStr] = toc;
      }

      return Result.success(Pair(toc, source));
    } catch (e) {
      return Result.error(e is Exception ? e : Exception(e.toString()));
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

  /// 打开 TOC 面板（对应原项目 openToc）
  ///
  /// 点击源时调用，加载该源的章节列表并显示在 TOC 面板中
  Future<void> openToc(SearchBook searchBook) async {
    // 设置选中源并显示 TOC 面板
    state = state.copyWith(
      selectedSearchBook: searchBook,
      tocVisible: true,
      tocList: [],
      loadingToc: true,
    );

    try {
      final book = searchBook.toBook();
      final result = await getToc(book);
      if (!result.isSuccess || result.data == null) {
        // 获取目录出错，隐藏 TOC 面板（对应原项目 binding.clToc.gone()）
        if (!ref.mounted) return;
        state = state.copyWith(tocVisible: false, loadingToc: false);
        AppLog().put('单章换源获取目录出错', error: result.error, toast: true);
        return;
      }

      final toc = result.data!.first;

      // 使用 BookHelp.getDurChapterByParams 定位当前章节
      // 对应原项目 BookHelp.getDurChapter(viewModel.chapterIndex, viewModel.chapterTitle, toc)
      final durIndex = BookHelp.getDurChapterByParams(
        state.chapterIndex,
        state.chapterTitle,
        toc,
        state.book?.totalChapterNum ?? 0,
      );

      if (!ref.mounted) return;
      state = state.copyWith(
        tocList: toc,
        durChapterIndex: durIndex,
        loadingToc: false,
      );
    } catch (e) {
      // 获取目录出错，隐藏 TOC 面板（对应原项目 binding.clToc.gone()）
      if (!ref.mounted) return;
      state = state.copyWith(tocVisible: false, loadingToc: false);
      AppLog().put('单章换源获取目录出错\n$e', error: e, toast: true);
    }
  }

  /// 隐藏 TOC 面板（对应原项目 binding.clToc.gone()）
  void hideToc() {
    state = state.copyWith(tocVisible: false);
  }

  /// 点击 TOC 面板中的章节（对应原项目 clickChapter）
  ///
  /// 获取该章节内容并替换
  Future<String?> clickChapter(
    BookChapter bookChapter,
    String? nextChapterUrl,
  ) async {
    final searchBook = state.selectedSearchBook;
    if (searchBook == null) return null;

    state = state.copyWith(loadingToc: true);

    try {
      final book = searchBook.toBook();
      final content = await getContent(book, bookChapter, nextChapterUrl);
      if (!ref.mounted) return null;
      state = state.copyWith(loadingToc: false);
      return content;
    } catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(loadingToc: false, tocVisible: false);
      rethrow;
    }
  }

  /// 替换章节内容（对应原项目 replaceContent）
  /// 保存新内容到缓存，通知阅读器刷新
  Future<void> replaceContent(String newContent) async {
    final book = state.book;
    final chapter = state.currentChapter;

    if (book == null || chapter == null) {
      if (!ref.mounted) return;
      state = state.copyWith(error: AppI18n.t('book_or_chapter_not_exist'));
      return;
    }

    try {
      // 获取书源
      final bookSource = await bookSourceDao.getBookSource(book.origin);
      if (bookSource == null) {
        throw Exception('书源不存在');
      }

      // 保存新的章节内容到缓存（对应原项目 BookHelp.saveContent）
      await BookHelp.saveContent(bookSource, book, chapter, newContent);

      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(error: I18nFmt.replaceContentFailedArg(e));
      AppLog().put('ChangeChapterSource: 替换内容失败', error: e);
    }
  }

  // ==================== 批量换源自动化（对应上游 ChapterSourceAutomation）====================

  /// 切换 TOC 面板中目标章节的多选状态
  void toggleTocSelection(int index) {
    final selected = Set<int>.from(state.selectedTocIndexes);
    if (!selected.add(index)) {
      selected.remove(index);
    }
    state = state.copyWith(selectedTocIndexes: selected);
  }

  /// 开始批量缓存选中章节（对应上游 startBatchCaching）
  ///
  /// 并发抓取多个目标章节，按目标顺序合并正文后保存到当前章缓存；
  /// 任一步失败则进入 Paused，可由用户重试或跳过。
  Future<void> startBatchCache() async {
    final searchBook = state.selectedSearchBook;
    final currentBook = state.book;
    final currentChapter = state.currentChapter;
    final targets = state.selectedTocIndexes.toList()..sort();
    if (searchBook == null ||
        currentBook == null ||
        currentChapter == null ||
        targets.isEmpty) {
      return;
    }

    final sessionId = DateTime.now().millisecondsSinceEpoch;
    state = state.copyWith(
      automation: ChapterAutomationCaching(
        sessionId: sessionId,
        chapterIndex: currentChapter.index,
        position: 0,
        total: targets.length,
        targetPositions: targets,
      ),
    );

    try {
      final toc = state.tocList;
      final targetBook = searchBook.toBook();
      // Future.wait 保持输入顺序，无需额外重排
      final contents = await Future.wait<String>(
        targets.map<Future<String>>((pos) async {
          if (pos < 0 || pos >= toc.length) return '';
          final chapter = toc[pos];
          final nextUrl = toc[pos + 1 < toc.length ? pos + 1 : pos].url;
          try {
            return await getContent(targetBook, chapter, nextUrl) ?? '';
          } catch (_) {
            return '';
          }
        }),
      );

      for (var i = 0; i < contents.length; i++) {
        if (contents[i].isEmpty) {
          if (!ref.mounted) return;
          state = state.copyWith(
            automation: ChapterAutomationPaused(
              sessionId: sessionId,
              chapterIndex: currentChapter.index,
              position: i,
              total: targets.length,
              reason: ChapterSourceAutomationPause.contentError,
              targetPositions: targets,
            ),
          );
          return;
        }
      }

      await replaceContent(mergeChapterSourceContents(contents));
      if (!ref.mounted) return;
      state = state.copyWith(
        automation: ChapterAutomationFinished(total: targets.length),
        selectedTocIndexes: const {},
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        automation: ChapterAutomationPaused(
          sessionId: sessionId,
          chapterIndex: currentChapter.index,
          position: 0,
          total: targets.length,
          reason: ChapterSourceAutomationPause.contentError,
          targetPositions: targets,
          message: e.toString(),
        ),
      );
    }
  }

  /// 暂停后重试当前批次（对应上游 cacheAutomationSelection）
  Future<void> retryAutomation() async {
    final automation = state.automation;
    if (automation is! ChapterAutomationPaused) return;
    state = state.copyWith(
      selectedTocIndexes: automation.targetPositions.toSet(),
    );
    await startBatchCache();
  }

  /// 暂停后跳过失败项继续（对应上游 skipAutomationChapter）
  Future<void> skipAutomation() async {
    final automation = state.automation;
    if (automation is! ChapterAutomationPaused) return;
    final remaining = automation.targetPositions
        .where((pos) => pos != automation.position)
        .toList();
    if (remaining.isEmpty) {
      if (!ref.mounted) return;
      state = state.copyWith(
        automation: ChapterAutomationFinished(total: automation.total),
        selectedTocIndexes: const {},
      );
      return;
    }
    state = state.copyWith(
      automation: ChapterAutomationReady(
        sessionId: automation.sessionId,
        chapterIndex: automation.chapterIndex,
        position: automation.position + 1,
        total: automation.total,
      ),
      selectedTocIndexes: remaining.toSet(),
    );
    await startBatchCache();
  }

  /// 设置书源评分（对应原项目 setBookScore）
  void setBookScore(SearchBook searchBook, int score) {
    SourceConfig.setBookScore(
      searchBook.origin,
      searchBook.name,
      searchBook.author,
      score,
    );
    // 重新排序搜索结果
    final results = List<SearchBook>.from(state.searchResults);
    _sortSearchResults(results);
    state = state.copyWith(searchResults: results);
  }

  /// 获取书源评分（对应原项目 getBookScore）
  int getBookScore(SearchBook searchBook) {
    return SourceConfig.getBookScore(
      searchBook.origin,
      searchBook.name,
      searchBook.author,
    );
  }

  /// 搜索指定书源（对应原项目 startSearch(origin: String)）
  Future<void> searchByOrigin(String origin) async {
    _isStopped = false;

    try {
      stopSearch();

      _searchBooks.removeWhere((s) => s.origin == origin);

      final source = await bookSourceDao.getBookSource(origin);
      if (source == null) return;

      final book = state.book;
      if (book == null) return;

      if (!ref.mounted) return;
      state = state.copyWith(isLoading: true);

      final checkAuthor = AppConfig.instance.changeSourceCheckAuthor;
      await _searchSource(source, book.name, book.author, checkAuthor);

      final sorted = _sortSearchResults(_searchBooks);
      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false, searchResults: sorted);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.searchFailedArg(e),
      );
    }
  }

  /// 刷新列表（对应原项目 startRefreshList）
  Future<void> startRefreshList({
    bool onlyRefreshNoWordCountBook = false,
  }) async {
    _isStopped = false;

    final searchBookList = <SearchBook>[];
    if (onlyRefreshNoWordCountBook) {
      searchBookList.addAll(
        _searchBooks.where((s) => s.chapterWordCountText == null),
      );
      _searchBooks.removeWhere((s) => s.chapterWordCountText == null);
    } else {
      searchBookList.addAll(_searchBooks);
      _searchBooks.clear();
    }

    final sorted = _sortSearchResults(_searchBooks);
    state = state.copyWith(searchResults: sorted, isLoading: true);

    // 并行刷新列表
    final threadCount = AppConfig.instance.threadCount;
    final maxConcurrent = threadCount.clamp(1, 64);
    final semaphore = _Semaphore(maxConcurrent);
    final futures = <Future<void>>[];

    for (final searchBook in searchBookList) {
      if (_isStopped) break;

      await semaphore.acquire();
      if (_isStopped) {
        semaphore.release();
        break;
      }

      final future = _refreshSearchBook(searchBook).whenComplete(() {
        semaphore.release();
      });
      futures.add(future);
    }

    await Future.wait(futures);

    final finalSorted = _sortSearchResults(_searchBooks);
    state = state.copyWith(isLoading: false, searchResults: finalSorted);
  }

  /// 刷新单个搜索结果
  Future<void> _refreshSearchBook(SearchBook searchBook) async {
    if (_isStopped) return;

    try {
      final source = await bookSourceDao.getBookSource(searchBook.origin);
      if (source == null) return;

      await _loadBookInfo(
        source,
        searchBook.toBook(),
      ).timeout(const Duration(seconds: 60));
    } catch (e) {
      // 忽略刷新错误
    }
  }

  /// 字数加载开关变更（对应原项目 onLoadWordCountChecked）
  Future<void> onLoadWordCountChecked(bool isChecked) async {
    if (isChecked) {
      await startRefreshList(onlyRefreshNoWordCountBook: true);
    }
  }
}

/// 简单的信号量实现（用于控制并发数）
class _Semaphore {
  int _available;
  final List<Completer<void>> _waitQueue = [];

  _Semaphore(this._available);

  Future<void> acquire() async {
    if (_available > 0) {
      _available--;
      return;
    }
    final completer = Completer<void>();
    _waitQueue.add(completer);
    await completer.future;
  }

  void release() {
    if (_waitQueue.isNotEmpty) {
      final completer = _waitQueue.removeAt(0);
      completer.complete();
    } else {
      _available++;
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

/// 字数信息对
class _IntStringPair {
  final int first;
  final String second;
  _IntStringPair(this.first, this.second);
}

/// 自动换源结果
class AutoChangeSourceResult {
  final Book book;
  final List<BookChapter> toc;
  final BookSource source;
  AutoChangeSourceResult(this.book, this.toc, this.source);
}
