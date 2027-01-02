import 'package:legava/generated/i18n_keys.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/chinese_utils.dart'; // ChineseUtils

import 'content_search_anchor.dart';
import 'content_search_scope.dart';
import 'search_result.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/book_chapter_dao.dart';
import 'package:legava/data/dao/book_dao.dart';
part 'search_content_view_model.g.dart';

/// 全文搜索状态
class SearchContentState {
  final Book? book;
  final List<SearchResult> searchResults;
  final bool isLoading;
  final String? error;
  final int searchResultCounts;
  final String lastQuery;
  final bool replaceEnabled; // 是否启用替换规则（对应原项目 Line 24）
  final bool regexEnabled; // 是否按正则匹配
  final ContentSearchScope scope; // 搜索范围（全书/向下/向上）
  final int totalChapters; // 总章节数
  final int searchedChapters; // 已搜索章节数
  final bool searchCancelled; // 搜索是否被取消

  /// 缓存章节文件名集合（对应原项目 viewModel.cacheChapterNames）
  ///
  /// 用于判断哪些章节已缓存内容，避免搜索未缓存章节
  final Set<String> cacheChapterNames;

  /// 当前阅读章节索引（对应原项目 SearchContentActivity.durChapterIndex）
  ///
  /// 用于在搜索结果列表中高亮当前章节
  final int durChapterIndex;

  /// 打开搜索页时的阅读位置锚点（对应上游 searchAnchorKey）。
  ///
  /// 「向下 / 向上」搜索用它裁剪章内命中；跳转时用它精确定位。
  /// 全书搜索不需要锚点，保持 null。
  final ContentSearchAnchor? anchor;

  const SearchContentState({
    this.book,
    this.searchResults = const [],
    this.isLoading = false,
    this.error,
    this.searchResultCounts = 0,
    this.lastQuery = '',
    this.replaceEnabled = false,
    this.regexEnabled = false,
    this.scope = ContentSearchScope.all,
    this.totalChapters = 0,
    this.searchedChapters = 0,
    this.searchCancelled = false,
    this.cacheChapterNames = const {},
    this.durChapterIndex = 0,
    this.anchor,
  });

  SearchContentState copyWith({
    Book? book,
    List<SearchResult>? searchResults,
    bool? isLoading,
    String? error,
    int? searchResultCounts,
    String? lastQuery,
    bool? replaceEnabled,
    bool? regexEnabled,
    ContentSearchScope? scope,
    int? totalChapters,
    int? searchedChapters,
    bool? searchCancelled,
    Set<String>? cacheChapterNames,
    int? durChapterIndex,
    ContentSearchAnchor? anchor,
  }) {
    return SearchContentState(
      book: book ?? this.book,
      searchResults: searchResults ?? this.searchResults,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      searchResultCounts: searchResultCounts ?? this.searchResultCounts,
      lastQuery: lastQuery ?? this.lastQuery,
      replaceEnabled: replaceEnabled ?? this.replaceEnabled,
      regexEnabled: regexEnabled ?? this.regexEnabled,
      scope: scope ?? this.scope,
      totalChapters: totalChapters ?? this.totalChapters,
      searchedChapters: searchedChapters ?? this.searchedChapters,
      searchCancelled: searchCancelled ?? this.searchCancelled,
      cacheChapterNames: cacheChapterNames ?? this.cacheChapterNames,
      durChapterIndex: durChapterIndex ?? this.durChapterIndex,
      anchor: anchor ?? this.anchor,
    );
  }
}

/// 全文搜索 Notifier（对应原项目 SearchContentViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书搜索不会残留上一本的结果与进度。autoDispose 使页面关闭即释放
///（全文搜索的命中结果可能很大）。
@Riverpod()
class SearchContentNotifier extends _$SearchContentNotifier {
  /// family 参数：被搜索的书籍地址
  late final String _bookUrl;

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookDao get _bookDao => _appDb.bookDao;
  BookChapterDao get _bookChapterDao => _appDb.bookChapterDao;

  /// 搜索取消标志位
  bool _cancelSearch = false;

  @override
  SearchContentState build(String bookUrl) {
    _bookUrl = bookUrl;
    return const SearchContentState();
  }

  /// 初始化书籍（对应原项目 initBook Line 26-36 + initCacheFileNames）
  ///
  /// [anchor] 由阅读器在打开搜索页时捕获，仅方向性搜索使用。
  Future<void> initBook({ContentSearchAnchor? anchor}) async {
    final bookUrl = _bookUrl;
    state = state.copyWith(isLoading: true);

    try {
      final book = await _bookDao.getBook(bookUrl);
      if (book == null) {
        if (!ref.mounted) return;
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('book_not_exist'),
        );
        return;
      }

      // 获取缓存章节文件名（对应原项目 initCacheFileNames: viewModel.cacheChapterNames.addAll(BookHelp.getChapterFiles(book))）
      final cacheNames = await BookHelp.getChapterFiles(book);

      if (!ref.mounted) return;
      state = state.copyWith(
        book: book,
        isLoading: false,
        cacheChapterNames: cacheNames,
        // 对应原项目 durChapterIndex = it.durChapterIndex
        durChapterIndex: book.durChapterIndex,
        anchor: anchor,
        // 记住上次的搜索选项（对应上游 contentSearchScope/Replace/Regex）
        replaceEnabled: AppConfig.instance.contentSearchReplace,
        regexEnabled: AppConfig.instance.contentSearchRegex,
        scope: ContentSearchScope.fromValue(
          AppConfig.instance.contentSearchScope,
        ),
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.initFailedArg(e.toString()),
      );
      AppLog().put('SearchContent: 初始化失败', error: e);
    }
  }

  /// 添加缓存章节文件名（对应原项目 SAVE_CONTENT 事件中 viewModel.cacheChapterNames.add(chapter.getFileName())）
  ///
  /// 当章节内容保存后调用，更新缓存状态
  void addCacheFileName(String fileName) {
    final updatedNames = Set<String>.from(state.cacheChapterNames);
    updatedNames.add(fileName);
    state = state.copyWith(cacheChapterNames: updatedNames);
  }

  /// 切换替换规则开关（对应原项目 menu_enable_replace）
  ///
  /// 同时写入偏好：上游把这几项搜索选项都做成「记住上次选择」。
  void toggleReplaceEnabled() {
    final enabled = !state.replaceEnabled;
    state = state.copyWith(replaceEnabled: enabled);
    AppConfig.instance.contentSearchReplace = enabled;
  }

  /// 切换正则匹配
  void toggleRegexEnabled() {
    final enabled = !state.regexEnabled;
    state = state.copyWith(regexEnabled: enabled);
    AppConfig.instance.contentSearchRegex = enabled;
  }

  /// 切换搜索范围（全书 / 向下 / 向上）
  void setScope(ContentSearchScope scope) {
    state = state.copyWith(scope: scope);
    AppConfig.instance.contentSearchScope = scope.value;
  }

  /// 取消搜索
  void cancelSearch() {
    _cancelSearch = true;
  }

  /// 搜索章节内容（对应原项目 searchChapter Line 38-72）
  Future<List<SearchResult>> searchChapter(
    String query,
    BookChapter chapter,
  ) async {
    final book = state.book;
    if (book == null) return [];

    try {
      // 1. 获取章节内容（对应原项目 Line 45: BookHelp.getContent）
      final chapterContent = await BookHelp.getContent(book, chapter);
      if (chapterContent == null || chapterContent.isEmpty) {
        return [];
      }

      // 繁简转换章节标题（对应原项目 Line 46-50: chapter.title = when (AppConfig.chineseConverterType) { ... }）
      final chineseConverterType = AppConfig.instance.chineseConverterType;
      if (chineseConverterType == 1) {
        chapter.title = await ChineseUtils.t2sConvert(chapter.title);
      } else if (chineseConverterType == 2) {
        chapter.title = await ChineseUtils.s2tConvert(chapter.title);
      }

      // 2. 应用内容处理器（对应原项目 Line 48-50: ContentProcessor.getContent）
      //
      // includeTitle 必须为 true：排版把标题排成了行，搜索坐标要与阅读器
      // 坐标同一坐标系，否则跳转永远偏移一个标题长度（对应上游默认值）。
      final processor = await ContentProcessor.getAsync(book);
      final bookContent = await processor.getContent(
        book,
        chapter,
        chapterContent,
        includeTitle: true,
        useReplace: state.replaceEnabled,
      );

      var content = bookContent.toString();
      var titleLength = bookContent.titleLength;

      // 3. 方向性搜索：按排版方式重建「标题行 + 正文」的搜索文本，
      //    并解析当前阅读位置在本章的偏移（对应上游 ContentSearchText）。
      ContentSearchText? searchText;
      int? anchorPosition;
      if (state.scope != ContentSearchScope.all) {
        final rebuilt = buildDirectionalSearchText(
          content: content,
          titleLength: titleLength,
          displayTitle: bookContent.displayTitle ?? chapter.title,
          isVolume: chapter.isVolume,
        );
        content = rebuilt.text;
        titleLength = rebuilt.titleLength;
        searchText = ContentSearchText(chapter.index, content, titleLength);

        final anchor = state.anchor;
        if (anchor != null && anchor.chapterIndex == chapter.index) {
          anchorPosition = searchText.resolve(anchor);
          // 替换净化或标题设置变了导致定位不可靠：明确报错，不猜位置
          if (anchorPosition == null) {
            throw const ContentSearchAnchorException();
          }
        }
      }

      // 4. 搜索关键词在内容中的位置
      final matches = searchMatches(content, query);
      if (matches.isEmpty) {
        return [];
      }

      // 5. 构建搜索结果
      final results = <SearchResult>[];
      for (var index = 0; index < matches.length; index++) {
        final (start, hitLength) = matches[index];
        final pair = getResultAndQueryIndex(
          content,
          start,
          query,
          matchLength: hitLength,
        );
        final queryIndexInResult = pair.first;
        final resultText = pair.second;

        results.add(
          SearchResult(
            // 章内序号（对应上游 index）：正则/同名重复命中要靠它重新定位
            resultCountWithinChapter: index,
            resultText: resultText,
            chapterTitle: chapter.title,
            query: query,
            chapterIndex: chapter.index,
            queryIndexInResult: queryIndexInResult,
            queryIndexInChapter: start,
            matchLength: hitLength,
            isRegex: state.regexEnabled,
            contentAnchor: searchText?.anchor(start),
          ),
        );
      }

      // 6. 按阅读位置裁剪章内命中（向上/向下）
      return selectContentSearchResults(
        results,
        state.scope,
        anchorPosition: anchorPosition,
      );
    } on ContentSearchAnchorException {
      rethrow;
    } catch (e) {
      AppLog().put('SearchContent: 搜索章节失败', error: e);
      return [];
    }
  }

  /// 搜索命中位置（起点 + 命中长度）
  ///
  /// 正则模式下命中长度与输入不一定相同（如 `第\d+章`），后续截取上下文
  /// 必须用命中长度而不是关键词长度，否则高亮与定位都会偏。
  List<(int, int)> searchMatches(String content, String pattern) =>
      searchContentMatches(content, pattern, regex: state.regexEnabled);

  /// 纯函数版本（便于单测）
  static List<(int, int)> searchContentMatches(
    String content,
    String pattern, {
    required bool regex,
  }) {
    if (pattern.isEmpty) return const [];
    if (regex) {
      return RegExp(pattern)
          .allMatches(content)
          .where((m) => m.end > m.start)
          .map((m) => (m.start, m.end - m.start))
          .toList();
    }
    final matches = <(int, int)>[];
    var index = content.indexOf(pattern);
    while (index >= 0) {
      matches.add((index, pattern.length));
      index = content.indexOf(pattern, index + pattern.length);
    }
    return matches;
  }

  /// 搜索位置（对应原项目 searchPosition Line 74-83）
  List<int> searchPosition(String content, String pattern) =>
      searchMatches(content, pattern).map((m) => m.$1).toList();

  /// 获取结果和查询索引（对应原项目 getResultAndQueryIndex Line 85-106）
  ///
  /// [matchLength] 是命中文本的长度（正则模式下可能与关键词长度不同）。
  Pair<int, String> getResultAndQueryIndex(
    String content,
    int queryIndexInContent,
    String query, {
    int? matchLength,
  }) {
    // 左右移动20个字符，构建关键词周边文字
    const length = 20;
    final hitLength = matchLength ?? query.length;
    var po1 = queryIndexInContent - length;
    var po2 = queryIndexInContent + hitLength + length;

    if (po1 < 0) po1 = 0;
    if (po2 > content.length) po2 = content.length;

    final queryIndexInResult = queryIndexInContent - po1;
    final newText = content.substring(po1, po2);

    return Pair(queryIndexInResult, newText);
  }

  /// 按搜索范围挑章节并决定顺序
  ///
  /// 逻辑见 [applyContentSearchScope]；这里只把当前章节索引与 scope 传进去。
  List<BookChapter> _applyScope(List<BookChapter> chapters) =>
      applyContentSearchScope(
        chapters,
        state.scope,
        state.durChapterIndex,
        (chapter) => chapter.index,
      );

  /// 执行全文搜索（增量更新 + 缓存过滤 + 可取消）
  Future<void> searchContent(String query) async {
    final book = state.book;
    if (book == null) {
      if (!ref.mounted) return;
      state = state.copyWith(error: AppI18n.t('book_not_initialized'));
      return;
    }

    // 正则模式先校验表达式，否则每个章节都会抛 FormatException 被吞掉，
    // 用户只看到「没有结果」，不知道是写错了
    if (state.regexEnabled) {
      try {
        RegExp(query);
      } on FormatException catch (e) {
        if (!ref.mounted) return;
        state = state.copyWith(
          isLoading: false,
          error: I18nFmt.searchFailedArg(e.message),
        );
        return;
      }
    }

    // 重置取消标志
    _cancelSearch = false;

    state = state.copyWith(
      isLoading: true,
      lastQuery: query,
      searchResultCounts: 0,
      searchResults: [],
      searchedChapters: 0,
      totalChapters: 0,
      searchCancelled: false,
    );

    try {
      // 获取所有章节
      final chapters = await _bookChapterDao.getChapterList(book.bookUrl);

      // 过滤已缓存章节（仅搜索已缓存章节，避免搜索全部章节极慢）
      final cachedChapters = <BookChapter>[];
      for (final chapter in chapters) {
        if (_cancelSearch) {
          if (!ref.mounted) return;
          state = state.copyWith(isLoading: false, searchCancelled: true);
          return;
        }
        final hasContent = await BookHelp.hasContent(book, chapter);
        if (hasContent) {
          cachedChapters.add(chapter);
        }
      }

      // 按范围裁剪并决定搜索顺序（全书 / 向下 / 向上）
      final scopedChapters = _applyScope(cachedChapters);

      if (!ref.mounted) return;
      state = state.copyWith(totalChapters: scopedChapters.length);

      final allResults = <SearchResult>[];
      var resultCount = 0;

      // 遍历已缓存章节进行搜索（增量更新UI）
      for (var i = 0; i < scopedChapters.length; i++) {
        // 检查取消标志
        if (_cancelSearch) {
          if (!ref.mounted) return;
          state = state.copyWith(isLoading: false, searchCancelled: true);
          return;
        }

        final chapter = scopedChapters[i];
        final chapterResults = await searchChapter(query, chapter);
        allResults.addAll(chapterResults);
        resultCount += chapterResults.length;

        // 增量更新：每搜索完一个章节就更新UI
        if (!ref.mounted) return;
        state = state.copyWith(
          searchResults: List.from(allResults),
          searchResultCounts: resultCount,
          searchedChapters: i + 1,
        );
      }

      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false);
    } on ContentSearchAnchorException {
      // 对应上游 content_search_anchor_unavailable：提示用户回阅读页重试
      // 或切换为全局搜索，而不是给一个跳不准的结果列表。
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: AppI18n.t('content_search_anchor_unavailable'),
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.searchFailedArg(e.toString()),
      );
      AppLog().put('SearchContent: 全文搜索出错', error: e);
    }
  }
}

/// 辅助类：模拟 Kotlin 的 Pair
class Pair<A, B> {
  final A first;
  final B second;

  const Pair(this.first, this.second);
}
