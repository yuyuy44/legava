import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/data/repository/search_book_repository.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/book/content_processor.dart';
import 'package:legava/helpers/concurrent_rate_limiter.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/source_config.dart';
import 'package:legava/ui/book/changesource/change_source_result_options.dart';
import 'package:legava/ui/book/changesource/change_source_operation_state.dart';
import 'package:legava/helpers/source/source_help.dart';
import 'package:legava/view_models/web_book.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/book_dao.dart';
import 'package:legava/data/dao/book_source_dao.dart';
part 'change_source_view_model.g.dart';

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
    return AppI18n.tFormat('change_source_progress', [
      searchResults.length,
      searchedCount,
      totalSourceCount,
      currentSourceName,
    ]);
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
@Riverpod()
class ChangeSourceViewModel extends _$ChangeSourceViewModel {
  /// family 参数（见 build）
  late final String _bookUrl;

  /// 相对字数过滤无参考值时的警告只弹一次
  /// （对应上游 relativeFilterWarningShown）
  bool _relativeFilterWarningShown = false;

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  // 注：bookDao / bookSourceDao 仍有多处旧调用，留给后续轮次一并迁移，
  // 避免本轮把改动范围扩大到难以验证的程度。
  BookDao get bookDao => _appDb.bookDao;
  BookSourceDao get bookSourceDao => _appDb.bookSourceDao;
  final searchBookDao = SearchBookRepository();

  /// 是否已停止搜索（快速中断标识，供循环内检查）
  bool _isStopped = false;

  /// 换源操作状态机（对应上游 operationState）：generation 隔离旧任务、
  /// 挂起搜索中触发的字数刷新，避免 stale 结果写回与刷新丢失。
  final ChangeSourceOperationState _operationState =
      ChangeSourceOperationState();

  /// 相对过滤的参考字数缓存（对应上游 referenceWordCount）
  ///
  /// 在每次搜索/刷新的准备阶段从本地章节内容算一次，避免每次排序都读磁盘。
  int? _cachedReferenceWordCount;

  /// 搜索完成回调（对应原项目 searchFinishCallback）
  Function(bool isEmpty)? searchFinishCallback;

  /// 目录缓存（对应原项目 tocMap: `ConcurrentHashMap<String, List<BookChapter>>`）
  final Map<String, List<BookChapter>> _tocMap = {};

  /// 书籍缓存（对应原项目 bookMap: `ConcurrentHashMap<String, Book>`）
  ///
  /// 公开访问以供 Dialog 在 changeSource 时优先使用缓存（对应原项目
  /// `viewModel.bookMap[searchBook.primaryStr()] ?: searchBook.toBook()`）
  final Map<String, Book> bookMap = {};

  /// tocMap 中缓存的总章节数（对应原项目 tocMapChapterCount）
  int _tocMapChapterCount = 0;

  /// 章节号正则（对应原项目 chapterNumRegex）
  static final RegExp _chapterNumRegex = RegExp(r'^\[(\d+)]');

  /// 搜索结果列表（对应原项目 searchBooks: Collections.synchronizedList）
  final List<SearchBook> _searchBooks = [];

  @override
  ChangeSourceState build(String bookUrl) {
    _bookUrl = bookUrl;
    // 换源弹窗关闭（provider dispose）时必须停掉后台搜索：
    // 不然 whenComplete 里的 state 更新会在 dispose 之后触发，
    // 抛「Cannot use the Ref of ... after it has been disposed」，
    // 且异常发生在 Future.wait 的完成回调里，表现为关闭后卡死。
    ref.onDispose(() => _isStopped = true);
    return const ChangeSourceState();
  }

  /// provider 是否仍可写 state
  ///
  /// 搜索过程中每个 await 都是异步缺口：弹窗随时可能被关闭（dispose）。
  /// 所有 `state = ` 之前都要过这道闸，缺一处就是上面的崩溃。
  bool get _canUpdateState => ref.mounted && !_isStopped;

  /// 初始化 - 加载当前书籍信息和分组列表
  Future<void> init() async {
    final bookUrl = _bookUrl;

    state = state.copyWith(isLoading: true);

    try {
      final book = await bookDao.getBook(bookUrl);
      if (book == null) {
        if (_canUpdateState) {
          state = state.copyWith(
            isLoading: false,
            error: AppI18n.t('book_not_found'),
          );
        }
        return;
      }

      // 加载分组列表（对应原项目 initLiveData 中 flowEnabledGroups）
      final groups = await bookSourceDao.allEnabledGroups();
      if (!_canUpdateState) return;

      state = state.copyWith(
        book: book,
        isLoading: false,
        groups: groups,
        selectedGroup: AppConfig.instance.searchGroup,
      );

      // 开始搜索其他书源
      await searchOtherSources(book);
    } catch (e) {
      if (_canUpdateState) {
        state = state.copyWith(
          isLoading: false,
          error: I18nFmt.initFailedArg(e.toString()),
        );
      }
    }
  }

  /// 搜索其他书源（对应原项目 startSearch + search）
  ///
  /// 使用并行搜索，并发数由 AppConfig.threadCount 控制（对应原项目 mapParallel(threadCount)）
  Future<void> searchOtherSources(Book book) async {
    final bookName = book.name;
    final bookAuthor = book.author;

    final operation = _operationState.reserveOperation();
    _isStopped = false;

    state = state.copyWith(
      isLoading: true,
      searchedCount: 0,
      currentSourceName: '',
    );

    try {
      // 1. 清空旧数据（对应原项目 startSearch 中 clear 逻辑）
      if (_searchBooks.isNotEmpty) {
        await searchBookDao.remove(searchBookList: _searchBooks);
        _searchBooks.clear();
      }
      _tocMap.clear();
      bookMap.clear();
      _tocMapChapterCount = 0;

      // 2. 获取书源列表（根据分组筛选，对应原项目 startSearch 中 searchGroup 逻辑）
      List<BookSource> sources;
      final searchGroup = state.selectedGroup;

      if (searchGroup.isEmpty) {
        sources = await bookSourceDao.allEnabled;
      } else {
        sources = await bookSourceDao.getEnabledByGroup(searchGroup);
        if (!_canUpdateState) return;
        if (sources.isEmpty) {
          // 分组无书源时回退到全部（对应原项目 startSearch Line 200-206）
          AppConfig.instance.searchGroup = '';
          state = state.copyWith(selectedGroup: '');
          sources = await bookSourceDao.allEnabled;
        }
      }
      if (!_canUpdateState) return;
      // 准备阶段结束后若已被新操作取代，直接放弃（对应上游 runIfCurrent）
      if (!_operationState.runIfCurrent(operation, () {})) return;
      // 相对过滤参考字数在准备阶段算一次（对应上游 getCachedReferenceWordCount）
      await _refreshCachedReferenceWordCount(book);

      // 排除当前书源
      final otherSources = sources
          .where((s) => s.bookSourceUrl != book.origin)
          .toList();

      if (!_canUpdateState) return;
      if (otherSources.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('no_other_source_available'),
        );
        return;
      }

      state = state.copyWith(totalSourceCount: otherSources.length);

      // 启动执行阶段（对应上游 startTaskIfCurrent）
      if (!_operationState.startTaskIfCurrent(operation, () {})) return;

      // 3. 并行搜索书源（对应原项目 flow.mapParallel(threadCount)）
      final threadCount = AppConfig.instance.threadCount;
      final maxConcurrent = threadCount.clamp(1, 64);

      // 已完成的搜索计数
      var completedCount = 0;

      // 使用信号量控制并发数
      final semaphore = _Semaphore(maxConcurrent);

      // 搜索任务列表
      final futures = <Future<void>>[];

      for (int i = 0; i < otherSources.length; i++) {
        if (_isStopped) break;

        final source = otherSources[i];

        // 等待可用槽位
        await semaphore.acquire();
        if (_isStopped) {
          semaphore.release();
          break;
        }

        // 启动搜索任务
        final future = _searchSource(source, bookName, bookAuthor).whenComplete(
          () {
            semaphore.release();
            completedCount++;
            // 更新进度（对应原项目 onEachIndexed）
            if (_canUpdateState) {
              state = state.copyWith(
                searchedCount: completedCount,
                currentSourceName: source.bookSourceName,
              );
            }
          },
        );

        futures.add(future);

        // 让出事件循环：规则/jsLib 的 JS 求值跑在主 isolate（QuickJS FFI
        // 与引擎绑定在创建它的 isolate），几十个源连着调度会把 UI 冻住——
        // 首次换源最明显（jsLib 还没进缓存）。每个任务之间打一帧空气，
        // 把「假死」降级成可感知的卡顿。
        await Future<void>.delayed(Duration.zero);
      }

      // 等待所有搜索任务完成
      await Future.wait(futures);

      if (_canUpdateState) {
        // 应用排序并更新状态
        final sorted = _sortSearchResults(_searchBooks);
        state = state.copyWith(
          isLoading: false,
          searchedCount: otherSources.length,
          currentSourceName: '',
          searchResults: sorted,
        );

        // 搜索完成回调（对应原项目 searchFinishCallback）
        searchFinishCallback?.call(_searchBooks.isEmpty);
      }
    } catch (e) {
      // 弹窗已关闭（dispose）时不能再写 state，只记日志
      if (_canUpdateState) {
        state = state.copyWith(
          isLoading: false,
          error: I18nFmt.searchFailedArg(e.toString()),
        );
      }
      AppLog().put('换源搜索出错\n${e.toString()}', error: e);
    } finally {
      // 任务结束：若有挂起的字数刷新则补跑（对应上游 finishTask → startRefreshList）
      final followUp = _operationState.finishTask(operation) ??
          _operationState.finishPreparation(operation);
      if (followUp != null) {
        unawaited(
          startRefreshList(
            onlyRefreshNoWordCountBook: true,
            operation: followUp,
          ),
        );
      }
    }
  }

  /// 搜索单个书源（对应原项目 search(source: BookSource)）
  Future<void> _searchSource(
    BookSource source,
    String bookName,
    String bookAuthor,
  ) async {
    if (_isStopped) return;

    final checkAuthor = AppConfig.instance.changeSourceCheckAuthor;
    final loadInfo = AppConfig.instance.changeSourceLoadInfo;
    final loadToc = AppConfig.instance.changeSourceLoadToc;
    final loadWordCount = AppConfig.instance.changeSourceLoadWordCount;

    try {
      // 使用 ConcurrentRateLimiter 控制并发速率（对应原项目 WebBook 中的限流逻辑）
      final rateLimiter = ConcurrentRateLimiter(source);
      final concurrentRecord = await rateLimiter.getConcurrentRecord();

      try {
        // 带超时搜索（对应原项目 withTimeout(60000L)）
        final resultBooks = await WebBook.searchBookAwait(
          source,
          bookName,
          filter: (fName, fAuthor) {
            return fName == bookName &&
                (!checkAuthor || fAuthor.contains(bookAuthor));
          },
        ).timeout(const Duration(seconds: 60));

        // 处理搜索结果（对应原项目 search 方法 Line 265-280）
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
      // 忽略单个书源的错误（对应原项目 catch (_: Throwable)）
    }
  }

  /// 搜索成功回调（对应原项目 SourceCallback.searchSuccess）
  void _onSearchSuccess(SearchBook searchBook) {
    searchBook.releaseHtmlData();
    unawaited(searchBookDao.insert(searchBookList: [searchBook]));

    final screenKey = state.screenKey;
    if (screenKey.isEmpty || searchBook.name.contains(screenKey)) {
      _searchBooks.add(searchBook);
      // 实时更新搜索结果（对应原项目 trySend(arrayOf(searchBooks))）
      final sorted = _sortSearchResults(_searchBooks);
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
        // 从详情页里获取最新章节（对应原项目 Line 291-293）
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

      // 缓存目录（对应原项目 tocMap 逻辑，限制总章节数 30000）
      final primaryStr = book.origin + book.bookUrl;
      if (_tocMapChapterCount < 30000) {
        _tocMapChapterCount += chapters.length;
        _tocMap[primaryStr] = chapters;
      }

      // 缓存书籍（对应原项目 bookMap）
      bookMap[primaryStr] = book;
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
  Future<Pair<int, String>> _getWordCountPair(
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
      return Pair(
        len,
        I18nFmt.wordCountChapterArg(chapterIndex + 1,
          title,
          len,),
      );
    } catch (e) {
      return Pair(
        -1,
        AppI18n.tFormat('word_count_chapter_failed_arg', [
          chapterIndex + 1,
          title,
          e.toString(),
        ]),
      );
    }
  }

  // ==================== 排序逻辑（对应原项目 comparatorBase / defaultComparator / wordCountComparator）====================

  /// 排序搜索结果（对应原项目 searchDataFlow.map 中的排序逻辑）
  ///
  /// 与上游 currentResults() 一致：
  /// - 开启「按响应时间排序」→ 响应时间快的在前；
  /// - 否则按字数区间过滤模式选 measuredFirst / 字数比较器；
  /// - 最后统一经 [applyChangeSourceResultOptions] 做字数区间过滤与
  ///   当前书源固定首项（pinned）。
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

      // 相对过滤需要参考字数（当前书）；取不到时过滤会静默退化。
      // 上游 ChangeBookSourceViewModel.warnIfRelativeReferenceUnavailable
      // 会 toast 一次，本端此前无声无息。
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
        pinnedBookUrl: _pinnedBookUrl(),
      );
    } catch (e) {
      AppLog().put('换源排序出错\n${e.toString()}', error: e);
      return books;
    }
  }

  /// 相对过滤的参考字数：当前正在阅读的字数（对应原项目 getReferenceWordCount）
  ///
  /// 取不到（未加载字数）时返回 null，此时相对过滤退化为不过滤。
  int? _referenceWordCount(List<SearchBook> books) {
    // 上游优先用准备阶段从本地章节算出的参考字数；取不到再退回到
    // 「固定首项」的已测字数（本端原有的等价兜底）。
    final cached = _cachedReferenceWordCount;
    if (cached != null && cached > 0) return cached;
    final pinnedUrl = _pinnedBookUrl();
    if (pinnedUrl == null) return null;
    final pinned = books.where((b) => b.bookUrl == pinnedUrl).firstOrNull;
    if (pinned == null || pinned.chapterWordCount <= 0) return null;
    return pinned.chapterWordCount;
  }

  /// 从本地缓存章节内容计算参考字数（对应上游 getCachedReferenceWordCount）
  ///
  /// 仅相对过滤模式需要。取当前阅读章（阅读页进入）或最后一章（详情页进入）
  /// 的本地内容，经替换规则处理后取长度。
  Future<void> _refreshCachedReferenceWordCount(Book? book) async {
    _cachedReferenceWordCount = null;
    if (book == null) return;
    if (AppConfig.instance.changeSourceWordCountFilterMode !=
        ChangeSourceFilterMode.relative.index + 1) {
      return;
    }
    try {
      final chapterIndex = book.durChapterIndex >= 0
          ? book.durChapterIndex
          : book.totalChapterNum - 1;
      if (chapterIndex < 0) return;
      final chapter = await _appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        chapterIndex,
      );
      if (chapter == null) return;
      final content = await BookHelp.getContent(book, chapter);
      if (content == null) return;
      final bookContent = await ContentProcessor.get(book).getContent(
        book,
        chapter,
        content,
        includeTitle: false,
      );
      final processed = bookContent.toString();
      if (processed.isNotEmpty) {
        _cachedReferenceWordCount = processed.length;
      }
    } catch (e) {
      AppLog().put('计算换源参考字数失败', error: e);
    }
  }

  /// 当前书源固定首项的 bookUrl（未开启时返回 null）
  String? _pinnedBookUrl() {
    if (!AppConfig.instance.changeSourcePinCurrentSource) return null;
    final book = state.book;
    if (book == null) return null;
    return book.bookUrl;
  }

  /// 基础比较器（对应原项目 comparatorBase）
  /// 按评分降序 -> 按源评分降序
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
  /// comparatorBase + 按 originOrder 升序
  static int _defaultComparator(SearchBook a, SearchBook b) {
    final base = _comparatorBase(a, b);
    if (base != 0) return base;
    return a.originOrder.compareTo(b.originOrder);
  }

  /// 字数比较器（对应原项目 wordCountComparator）
  /// comparatorBase + 按字数>1000降序 -> 按章节号降序 -> 按字数降序 -> 按 originOrder 升序
  static int _wordCountComparator(SearchBook a, SearchBook b) {
    final base = _comparatorBase(a, b);
    if (base != 0) return base;

    // 按字数>1000降序
    final aOverThousand = a.chapterWordCount > 1000;
    final bOverThousand = b.chapterWordCount > 1000;
    if (aOverThousand != bOverThousand) {
      return aOverThousand ? -1 : 1;
    }

    // 按章节号降序
    final aChapterNum = _getChapterNum(a.chapterWordCountText);
    final bChapterNum = _getChapterNum(b.chapterWordCountText);
    final chapterCompare = bChapterNum.compareTo(aChapterNum);
    if (chapterCompare != 0) return chapterCompare;

    // 按字数降序
    final wordCountCompare = b.chapterWordCount.compareTo(a.chapterWordCount);
    if (wordCountCompare != 0) return wordCountCompare;

    // 按 originOrder 升序
    return a.originOrder.compareTo(b.originOrder);
  }

  /// 获取章节号（对应原项目 getChapterNum）
  static int _getChapterNum(String? wordCountText) {
    if (wordCountText == null) return -1;
    final match = _chapterNumRegex.firstMatch(wordCountText);
    return match?.group(1) != null ? int.tryParse(match!.group(1)!) ?? -1 : -1;
  }

  // ==================== 公共方法 ====================

  /// 开始或停止搜索（对应原项目 startOrStopSearch）
  void startOrStopSearch() {
    if (_operationState.isRunning() || state.isLoading) {
      stopSearch();
    } else {
      final book = state.book;
      if (book != null) {
        unawaited(searchOtherSources(book));
      }
    }
  }

  /// 停止搜索（对应原项目 stopSearch → operationState.cancel）
  void stopSearch() {
    _isStopped = true;
    _operationState.cancel(() {});
    // 弹窗关闭时 provider 已 dispose，这里不能再碰 state
    if (ref.mounted) {
      state = state.copyWith(isLoading: false);
    }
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
      _searchBooks.remove(searchBook);
      final results = List<SearchBook>.from(state.searchResults);
      results.removeWhere((s) => s.origin == searchBook.origin);
      state = state.copyWith(searchResults: results);
    } catch (e) {
      AppLog().put('ChangeSource: 禁用书源失败 - ${searchBook.origin}', error: e);
    }
  }

  /// 删除书源（对应原项目 del）
  ///
  /// 仅删除书源并从搜索结果中移除，不在此处调用 autoChangeSource。
  /// 对齐原项目架构：del 与 autoChangeSource 分离，由 UI 层（对话框）
  /// 在删除当前源后判断是否需要 autoChangeSource 并执行换源回调。
  Future<void> deleteSource(SearchBook searchBook) async {
    try {
      await SourceHelp.deleteBookSource(searchBook.origin);
      await searchBookDao.remove(searchBook: searchBook);
      if (!_canUpdateState) return;

      // 从搜索结果中移除
      _searchBooks.remove(searchBook);
      final results = List<SearchBook>.from(state.searchResults);
      results.removeWhere((s) => s.origin == searchBook.origin);
      state = state.copyWith(searchResults: results);
    } catch (e) {
      AppLog().put('ChangeSource: 删除书源失败 - ${searchBook.origin}', error: e);
    }
  }

  /// 自动换源（对应原项目 autoChangeSource）
  /// 删除当前源后自动寻找同类型源并切换
  Future<Result<Pair<Book, Pair<List<BookChapter>, BookSource>>>?>
  autoChangeSource(int? bookType) async {
    try {
      for (final searchBook in _searchBooks) {
        if (searchBook.type == bookType) {
          final book = searchBook.toBook();
          final result = await getToc(book);
          if (result.isSuccess && result.data != null) {
            return Result.success(Pair(book, result.data!));
          }
        }
      }
      return null;
    } catch (e) {
      AppLog().put('ChangeSource: 自动换源失败', error: e);
      return null;
    }
  }

  /// 切换到指定书源（对应原项目 changeTo）
  Future<void> changeToSource(SearchBook searchBook) async {
    final oldBook = state.book;
    if (oldBook == null) {
      throw Exception('当前书籍为空');
    }

    state = state.copyWith(isLoading: true);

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
        coverUrl: oldBook.coverUrl,
        bookUrl: oldBook.bookUrl,
        intro: '',
        time: DateTime.now().millisecondsSinceEpoch,
        respondTime: 0,
        variable: '{}',
      );
      await searchBookDao.remove(searchBook: oldSearchBook);

      // 5. 更新状态（弹窗关闭后不再写，实际换源已落库）
      if (_canUpdateState) {
        state = state.copyWith(book: newBook, isLoading: false);
      }
    } catch (e) {
      if (_canUpdateState) {
        state = state.copyWith(
          isLoading: false,
          error: I18nFmt.switchFailedArg(e.toString()),
        );
      }
      rethrow;
    }
  }

  /// 获取目录（对应原项目 getToc）
  /// 优先从 tocMap 缓存获取，缓存未命中才网络获取
  Future<Result<Pair<List<BookChapter>, BookSource>>> getToc(Book book) async {
    try {
      // 先从缓存获取（对应原项目 tocMap[book.primaryStr()]）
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
      await searchBookDao.update(searchBook: searchBook);

      // 重新排序搜索结果
      final results = List<SearchBook>.from(state.searchResults);
      _sortSearchResults(results);
      if (_canUpdateState) state = state.copyWith(searchResults: results);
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
      await searchBookDao.update(searchBook: searchBook);

      // 重新排序搜索结果
      final results = List<SearchBook>.from(state.searchResults);
      _sortSearchResults(results);
      if (_canUpdateState) state = state.copyWith(searchResults: results);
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

  /// 筛选搜索结果（对应原项目 screen）
  void screen(String? key) {
    state = state.copyWith(screenKey: key?.trim() ?? '');
    // 从数据库重新加载搜索结果（对应原项目 getDbSearchBooks）
    unawaited(_loadDbSearchBooks());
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

      // 排序后更新（对应原项目 searchDataFlow.map 中的排序）
      final sorted = _sortSearchResults(results);
      state = state.copyWith(searchResults: sorted);
    } catch (e) {
      // 忽略数据库查询错误
    }
  }

  /// 刷新搜索结果（对应原项目 refresh）
  /// 返回 true 表示搜索结果为空需要重新搜索
  bool refresh() {
    unawaited(_loadDbSearchBooks());
    return _searchBooks.isEmpty;
  }

  /// 搜索指定书源（对应原项目 startSearch(origin: String)）
  Future<void> searchByOrigin(String origin) async {
    // 上游 startSearch(origin)：reserveOperation + runIfCurrent(stopCurrentTask)
    final operation = _operationState.reserveOperation();
    _operationState.runIfCurrent(operation, () {
      _isStopped = false;
    });

    try {
      // 移除该源的旧搜索结果
      _searchBooks.removeWhere((s) => s.origin == origin);

      final source = await bookSourceDao.getBookSource(origin);
      if (source == null) return;

      if (!_operationState.runIfCurrent(operation, () {})) return;
      final book = state.book;
      if (book == null) return;

      state = state.copyWith(isLoading: true);
      _operationState.startTaskIfCurrent(operation, () {});

      await _searchSource(source, book.name, book.author);

      final sorted = _sortSearchResults(_searchBooks);
      if (_canUpdateState && _operationState.isCurrent(operation)) {
        state = state.copyWith(isLoading: false, searchResults: sorted);
      }
    } catch (e) {
      if (_canUpdateState) {
        state = state.copyWith(
          isLoading: false,
          error: I18nFmt.searchFailedArg(e.toString()),
        );
      }
    } finally {
      final followUp = _operationState.finishTask(operation) ??
          _operationState.finishPreparation(operation);
      if (followUp != null) {
        unawaited(
          startRefreshList(
            onlyRefreshNoWordCountBook: true,
            operation: followUp,
          ),
        );
      }
    }
  }

  /// 刷新列表（对应原项目 startRefreshList）
  Future<void> startRefreshList({
    bool onlyRefreshNoWordCountBook = false,
    int? operation,
  }) async {
    final op = operation ?? _operationState.reserveOperation();
    _isStopped = false;

    if (!_operationState.runIfCurrent(op, () {})) return;
    await _refreshCachedReferenceWordCount(state.book);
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

    // 更新 UI
    final sorted = _sortSearchResults(_searchBooks);
    state = state.copyWith(searchResults: sorted, isLoading: true);

    // 并行刷新列表（对应原项目 refreshList 中的 mapParallelSafe）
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
    if (_canUpdateState && _operationState.isCurrent(op)) {
      state = state.copyWith(isLoading: false, searchResults: finalSorted);
    }
    final followUp = _operationState.finishTask(op) ??
        _operationState.finishPreparation(op);
    if (followUp != null) {
      unawaited(
        startRefreshList(
          onlyRefreshNoWordCountBook: true,
          operation: followUp,
        ),
      );
    }
  }

  /// 刷新单个搜索结果（对应原项目 refreshList 中的逻辑）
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
      // 忽略刷新错误（对应原项目 mapParallelSafe）
    }
  }

  /// 字数加载开关变更（对应上游 onLoadWordCountChecked → refreshResultMeasurements）
  ///
  /// 搜索进行中触发时通过 reserveMeasurementRefresh 挂起，等搜索结束
  /// 由 finishTask/finishPreparation 补跑，避免刷新丢失。
  Future<void> onLoadWordCountChecked(bool isChecked) async {
    final op = _operationState.reserveMeasurementRefresh(
      enabled: AppConfig.instance.changeSourceLoadWordCount,
      hasResults: _searchBooks.isNotEmpty,
    );
    if (op != null) {
      await startRefreshList(onlyRefreshNoWordCountBook: true, operation: op);
    } else if (isChecked && !_operationState.hasPendingMeasurementRefresh()) {
      // 无待补任务时直接刷新一次（对应上游 upAdapter/直接分支）
      await startRefreshList(onlyRefreshNoWordCountBook: true);
    }
  }
}

/// 简单的信号量实现（用于控制并发数）
class _Semaphore {
  int _available;
  final List<Completer<void>> _waitQueue = [];

  _Semaphore(this._available);

  /// 获取一个槽位，如果无可用槽位则等待
  Future<void> acquire() async {
    if (_available > 0) {
      _available--;
      return;
    }
    final completer = Completer<void>();
    _waitQueue.add(completer);
    await completer.future;
  }

  /// 释放一个槽位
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
