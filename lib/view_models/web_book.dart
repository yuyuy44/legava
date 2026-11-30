/// 网络书籍服务 - 对应原 Android 项目的 model/webBook/WebBook.kt
///
/// 负责从书源获取书籍信息、章节列表、章节内容等
///
/// 子模块：
/// - search_model.dart     - 搜索模型
/// - book_list.dart        - 书籍列表解析
/// - book_info.dart        - 书籍信息解析
/// - book_chapter_list.dart - 章节列表解析
/// - book_content.dart     - 章节内容解析
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async'; // Completer

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/dao/book_source_dao.dart'; // BookSourceDao
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/book_source_part.dart'; // BookSourcePart
import 'package:legava/exceptions/no_stack_trace_exception.dart'; // NoStackTraceException
import 'package:legava/data/entities/rule/book_list_rule.dart'; // BookListRule
import 'package:legava/data/entities/search_book.dart';
import 'package:legava/helpers/http/str_response.dart'; // StrResponse
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart'; // AnalyzeRule
import 'package:legava/models/analyze_rule/analyze_url.dart'; // AnalyzeUrl
import 'package:legava/models/analyze_rule/rule_data.dart'; // RuleData
import 'package:legava/models/debug.dart'; // Debug
import 'package:legava/models/js_source/js_source_engine.dart'; // JsSourceEngine
import 'package:legava/models/js_source/js_source_result.dart'; // JsSourceResult
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/exceptions/content_empty_exception.dart'; // ContentEmptyException
import 'package:legava/models/web_book/book_chapter_list.dart'; // BookChapterListParser
import 'package:legava/models/web_book/book_content.dart'; // BookContentParser
import 'package:legava/models/web_book/book_info.dart'; // BookInfoParser
import 'package:legava/models/web_book/book_list.dart'; // BookListParser

part 'web_book.g.dart';

/// 网络书籍状态
class WebBookState {
  /// 搜索结果列表
  final List<SearchBook> searchResults;

  /// 是否正在搜索
  final bool isSearching;

  /// 书籍详情
  final Book? bookDetail;

  /// 章节列表
  final List<BookChapter> chapterList;

  /// 是否正在加载章节
  final bool isLoadingChapters;

  /// 章节内容
  final String? chapterContent;

  /// 是否正在加载内容
  final bool isLoadingContent;

  /// 错误信息
  final String? error;

  const WebBookState({
    this.searchResults = const [],
    this.isSearching = false,
    this.bookDetail,
    this.chapterList = const [],
    this.isLoadingChapters = false,
    this.chapterContent,
    this.isLoadingContent = false,
    this.error,
  });

  WebBookState copyWith({
    List<SearchBook>? searchResults,
    bool? isSearching,
    Book? bookDetail,
    List<BookChapter>? chapterList,
    bool? isLoadingChapters,
    String? chapterContent,
    bool? isLoadingContent,
    String? error,
  }) {
    return WebBookState(
      searchResults: searchResults ?? this.searchResults,
      isSearching: isSearching ?? this.isSearching,
      bookDetail: bookDetail ?? this.bookDetail,
      chapterList: chapterList ?? this.chapterList,
      isLoadingChapters: isLoadingChapters ?? this.isLoadingChapters,
      chapterContent: chapterContent ?? this.chapterContent,
      isLoadingContent: isLoadingContent ?? this.isLoadingContent,
      error: error,
    );
  }
}

/// 网络书籍Notifier
@Riverpod(keepAlive: true)
class WebBookNotifier extends _$WebBookNotifier {
  BookSourceDao get _sourceDao => appDb.bookSourceDao;

  @override
  WebBookState build() => const WebBookState();

  /// 搜索书籍
  Future<void> searchBooks(String keyword, {int page = 1}) async {
    state = state.copyWith(isSearching: true, searchResults: []);

    try {
      // 获取所有启用的书源（对应原项目 Line 103）
      final enabledSources = await _sourceDao.allEnabled;

      if (enabledSources.isEmpty) {
        state = state.copyWith(
          isSearching: false,
          error: AppI18n.t('no_enabled_book_source'),
        );
        return;
      }

      // 并发搜索所有书源
      final searchFutures = enabledSources.map((sourcePart) async {
        try {
          // 获取完整的 BookSource（对应原项目 Line 103）
          final source = await _sourceDao.getBookSource(
            sourcePart.bookSourceUrl,
          );
          if (source == null) return <SearchBook>[];

          // 执行搜索
          return await WebBook.searchBookAwait(source, keyword, page: page);
        } catch (e) {
          Debug.log(sourceUrl: sourcePart.bookSourceUrl, msg: '搜索失败: $e');
          return <SearchBook>[];
        }
      });

      // 等待所有搜索完成
      final allResults = await Future.wait<List<SearchBook>>(searchFutures);

      // 合并结果
      final mergedResults = allResults.expand((list) => list).toList();

      state = state.copyWith(isSearching: false, searchResults: mergedResults);
    } catch (e) {
      state = state.copyWith(
        isSearching: false,
        error: I18nFmt.searchFailedArg(e),
      );
    }
  }

  /// 获取书籍详情
  Future<void> getBookDetail(BookSource source, String bookUrl) async {
    state = state.copyWith(isLoadingChapters: true);

    try {
      // 创建 Book 对象（对应原项目 Line 152-193）
      final book = Book(
        bookUrl: bookUrl,
        tocUrl: bookUrl,
        origin: source.bookSourceUrl,
        originName: source.bookSourceName,
      );

      // 获取书籍信息（对应原项目 Line 152-193）
      final bookDetail = await WebBook.getBookInfoAwait(source, book);

      // 获取章节列表（对应原项目 Line 196-267）
      final chapterList = await WebBook.getChapterListAwait(source, bookDetail);

      state = state.copyWith(
        isLoadingChapters: false,
        bookDetail: bookDetail,
        chapterList: chapterList,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingChapters: false,
        error: I18nFmt.getBookInfoFailed(e),
      );
    }
  }

  /// 获取章节内容
  Future<void> getChapterContent(
    BookSource source,
    Book book,
    BookChapter chapter,
  ) async {
    state = state.copyWith(isLoadingContent: true);

    try {
      // 获取章节内容（对应原项目 Line 269-345）
      final content = await WebBook.getContentAwait(source, book, chapter);

      state = state.copyWith(isLoadingContent: false, chapterContent: content);
    } catch (e) {
      state = state.copyWith(
        isLoadingContent: false,
        error: I18nFmt.getChapterContentFailed(e),
      );
    }
  }

  /// 清除搜索结果
  void clearSearchResults() {
    state = state.copyWith(searchResults: []);
  }

  /// 清除状态
  void clear() {
    state = const WebBookState();
  }
}

// ==================== 静态方法（对应原项目的 suspend fun）====================

/// WebBook 工具类 - 提供静态方法供其他模块调用
class WebBook {
  /// 搜索书籍（对应原项目 Line 48-88）
  static Future<List<SearchBook>> searchBookAwait(
    BookSource bookSource,
    String key, {
    int page = 1,
    bool Function(String name, String author, String? kind)? filter,
    bool Function(int size)? shouldBreak,
  }) async {
    // JS 单文件书源：走引擎 search 函数（对应上游 JsSource 接入）
    if (bookSource.isJsSource) {
      return _searchBookByJs(bookSource, key, page);
    }

    // 检查搜索URL（对应原项目 Line 55-58）
    final searchUrl = bookSource.searchUrl;
    if (searchUrl == null || searchUrl.isEmpty) {
      throw Exception('搜索url不能为空');
    }

    // 创建 RuleData（对应原项目 Line 59）
    final ruleData = RuleData('', null);

    // 构建 AnalyzeUrl（对应原项目 Line 60-68）
    final analyzeUrl = AnalyzeUrl(
      mUrl: searchUrl,
      key: key,
      page: page,
      baseUrl: bookSource.bookSourceUrl,
      source: bookSource,
      ruleData: ruleData,
    );

    // 发送 HTTP 请求（对应原项目 Line 69）
    var res = await analyzeUrl.getStrResponseAwait();

    // 检测书源是否已登录（对应原项目 Line 71-75）
    final loginCheckJs = bookSource.loginCheckJs;
    if (loginCheckJs != null && loginCheckJs.isNotEmpty) {
      // 用 is 判断而非 as 强转：loginCheckJs 未必返回响应对象
      //（返回 null 或字符串都很常见），强转会抛
      // "type 'Null' is not a subtype of type 'StrResponse'"，
      // 导致整个搜索/发现/详情/目录流程直接失败。
      // JS 未返回响应对象时保留原响应，与 http_read_aloud_service 的处理一致。
      final checked = await analyzeUrl.evalJSAsync(loginCheckJs, result: res);
      if (checked is StrResponse) {
        res = checked;
      }
    }

    // 检查重定向（对应原项目 Line 76）
    _checkRedirect(bookSource, res);

    // 调用 BookListParser.analyzeBookList 解析结果（对应原项目 Line 77-87）
    //
    // 对齐上游 BookList.kt:84-117：`getSearchRule()` 在无规则时返回空规则，
    // 各字段一律容错（`?: ""`）。此前用 `!` 强解包，只配 searchUrl +
    // bookUrlPattern 的"搜索直达详情页"书源会直接抛 Null check 崩溃；
    // 而空 bookList 本应走"列表为空 → 按详情页解析"的 fallback。
    final searchRule = bookSource.getSearchRule();

    // 使用 BookListRule 接口访问 lastChapter
    final ruleAsInterface = searchRule as BookListRule;

    // 响应为空时把状态码/原因写进调试面板：
    // 此前只抛「获取网页内容失败: <url>」，403/反爬/编码错误都长得一样。
    if ((res.body ?? '').isEmpty) {
      Debug.log(
        sourceUrl: bookSource.bookSourceUrl,
        msg: '≡响应为空 code=${res.code} message=${res.message} url=${res.url}',
        state: -1,
      );
    }

    return await BookListParser.parseBookList(
      source: bookSource,
      html: res.body ?? '',
      ruleList: searchRule.bookList ?? '',
      ruleName: searchRule.name ?? '',
      ruleAuthor: searchRule.author ?? '',
      ruleCoverUrl: searchRule.coverUrl ?? '',
      ruleBookUrl: searchRule.bookUrl ?? '',
      ruleIntro: searchRule.intro ?? '',
      ruleKind: searchRule.kind ?? '',
      ruleWordCount: searchRule.wordCount ?? '',
      ruleLastChapter: ruleAsInterface.lastChapter ?? '',
      baseUrl: res.url,
      // 检测是否为重定向响应（对应原项目 isRedirect = res.raw.priorResponse?.isRedirect == true）
      isRedirect: res.dioResponse?.redirects.isNotEmpty == true,
      variable: ruleData.getAllVariablesAsJson(), // 传递变量 JSON 字符串
      filter: filter,
      shouldBreak: shouldBreak,
      analyzeUrl: analyzeUrl, // 传递 analyzeUrl 用于计算绝对 URL
    );
  }

  // ==================== JS 单文件书源读取（对应上游 JsSource 接入）====================

  /// JS 书源搜索（对应上游 JsSource.search）
  static Future<List<SearchBook>> _searchBookByJs(
    BookSource bookSource,
    String key,
    int page,
  ) async {
    final json = await JsSourceEngine(bookSource).search(key, page);
    return JsSourceResult.parseBooks(json);
  }

  /// JS 书源发现（对应上游 JsSource.explore）
  static Future<List<SearchBook>> _exploreBookByJs(
    BookSource bookSource,
    String url,
    int page,
  ) async {
    final json = await JsSourceEngine(bookSource).explore(url, page);
    return JsSourceResult.parseBooks(json);
  }

  /// JS 书源书籍详情（对应上游 JsSource.getBookInfo）
  static Future<Book> _getBookInfoByJs(BookSource bookSource, Book book) async {
    final json = await JsSourceEngine(bookSource, book: book).getBookInfo(book);
    return JsSourceResult.parseBookInfo(json, book);
  }

  /// JS 书源目录（对应上游 JsSource.getChapters）
  static Future<List<BookChapter>> _getChapterListByJs(
    BookSource bookSource,
    Book book,
  ) async {
    final json = await JsSourceEngine(bookSource, book: book).getChapters(book);
    return JsSourceResult.parseChapters(json, book);
  }

  /// JS 书源正文（对应上游 `JsSourceBook.getContentAwait`）
  static Future<String> _getContentByJs(
    BookSource bookSource,
    Book book,
    BookChapter bookChapter, {
    String? nextChapterUrl,
    bool needSave = true,
  }) async {
    // 一级目录（卷标题）无正文
    // 对应上游：`chapter.isVolume && chapter.url.startsWith(chapter.title)`
    if (bookChapter.isVolume && bookChapter.url.startsWith(bookChapter.title)) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '⇒一级目录正文不解析');
      return '';
    }

    final json = await JsSourceEngine(
      bookSource,
      book: book,
      chapter: bookChapter,
    ).getContent(bookChapter, book: book, nextChapterUrl: nextChapterUrl);
    final content = JsSourceResult.parseContent(json);

    // 对应上游：非卷章节正文为空 → ContentEmptyException("内容为空")
    if (!bookChapter.isVolume && content.trim().isEmpty) {
      throw const ContentEmptyException('内容为空');
    }

    Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: content, state: 40);

    // 对应上游：`if (needSave) BookHelp.saveContent(source, book, chapter, content)`
    // JS 源此前**没有落盘**，导致每次阅读都要重新请求。
    if (needSave) {
      await BookHelp.saveContent(bookSource, book, bookChapter, content);
    }
    return content;
  }

  /// 检查重定向（对应原项目 checkRedirect）
  static void _checkRedirect(BookSource bookSource, StrResponse response) {
    if (response.dioResponse != null &&
        response.dioResponse!.realUri.toString() != response.url) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '≡检测到重定向');
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '┌重定向后地址');
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '└${response.url}');
    }
  }

  /// 发现书籍（对应原项目 exploreBookAwait Line 105-135）
  static Future<List<SearchBook>> exploreBookAwait(
    BookSource bookSource,
    String url, {
    int page = 1,
  }) async {
    // JS 单文件书源：走引擎 explore 函数（对应上游 JsSource 接入）
    if (bookSource.isJsSource) {
      return _exploreBookByJs(bookSource, url, page);
    }

    // 创建 RuleData（对应原项目 Line 110）
    final ruleData = RuleData('', null);

    // 构建 AnalyzeUrl（对应原项目 Line 111-118）
    final analyzeUrl = AnalyzeUrl(
      mUrl: url,
      page: page,
      baseUrl: bookSource.bookSourceUrl,
      source: bookSource,
      ruleData: ruleData,
    );

    Future<List<SearchBook>> parseWith(StrResponse response) {
      // 调用 BookListParser.analyzeBookList 解析结果（对应原项目 Line 127-134）
      // 对齐原项目 BookList.kt Line 84-88:
      //   val bookListRule: BookListRule = when {
      //       isSearch -> bookSource.getSearchRule()
      //       bookSource.getExploreRule().bookList.isNullOrBlank() -> bookSource.getSearchRule()
      //       else -> bookSource.getExploreRule()
      //   }
      // 即：发现页场景下，若发现规则的 bookList 为空，则 fallback 到搜索规则
      final exploreRule = bookSource.getExploreRule();
      final searchRule = bookSource.getSearchRule();
      final bool isExploreListEmpty =
          exploreRule.bookList == null || exploreRule.bookList!.trim().isEmpty;
      final BookListRule rule = isExploreListEmpty ? searchRule : exploreRule;

      return BookListParser.parseBookList(
        source: bookSource,
        html: response.body ?? '',
        ruleList: rule.bookList ?? '',
        ruleName: rule.name ?? '',
        ruleAuthor: rule.author ?? '',
        ruleCoverUrl: rule.coverUrl ?? '',
        ruleBookUrl: rule.bookUrl ?? '',
        ruleIntro: rule.intro ?? '',
        ruleKind: rule.kind ?? '',
        ruleWordCount: rule.wordCount ?? '',
        ruleLastChapter: rule.lastChapter ?? '',
        baseUrl: response.url,
        isSearch: false,
        variable: ruleData.getAllVariablesAsJson(), // 传递变量 JSON 字符串
        analyzeUrl: analyzeUrl, // 传递 analyzeUrl 用于计算绝对 URL
      );
    }

    // 发现规则是「纯 JS 且不引用 result」时，这次页面请求的结果根本用不到。
    //
    // 番茄漫画这类源的 bookList 写成 `@js: FQ_tabBooks(java,source,...)`，
    // 自己发 API 请求取列表；先抓一遍发现页只是白等（实测 2.7s 里占 0.8s）。
    // 判定同时看规则和 jsLib，任何一处引用 `result` 都不跳过。
    final ruleTextForSkip = (bookSource.getExploreRule().bookList ?? '').trim();
    final jsLibText = bookSource.jsLib ?? '';
    final resultRef = RegExp(r'\bresult\b');
    final netCallRef = RegExp(r'\.ajax\s*\(|openConnection|openStream');
    // 必须能确认「它自己会发网络请求」，否则跳过就是断它的数据来源；
    // jsLib 为空（远程库还没落地）时也不冒险，照旧抓页面。
    final selfFetches =
        netCallRef.hasMatch(ruleTextForSkip) || netCallRef.hasMatch(jsLibText);
    final skipPageFetch =
        _isPureJsRule(ruleTextForSkip) &&
        jsLibText.isNotEmpty &&
        selfFetches &&
        !resultRef.hasMatch(ruleTextForSkip) &&
        !resultRef.hasMatch(jsLibText);

    StrResponse res;
    if (skipPageFetch) {
      Debug.log(
        sourceUrl: bookSource.bookSourceUrl,
        msg: '⇒发现规则为纯 JS 且不用 result，跳过页面请求',
      );
      // 注意不能传空串：BookListParser.parseBookList 有「html 为空就抛
      // 获取网页内容失败」的守卫（对齐上游 BookList.kt:46-51）。这里给一个
      // 占位内容，纯 JS 规则不会读它。
      final skipped = StrResponse(
        url: url,
        code: 200,
        message: 'OK',
        body: ' ',
      );
      final books = await parseWith(skipped);
      if (books.isNotEmpty) return books;
      // 纯 JS 没拿到数据（可能它其实依赖页面响应或 Cookie）：退回真实请求，
      // 让这条优化永远不会把书源弄坏。
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '⇒跳过页面请求后无结果，退回真实请求');
      res = await analyzeUrl.getStrResponseAwait();
      _checkRedirect(bookSource, res);
    } else {
      // 发送 HTTP 请求（对应原项目 Line 119）
      res = await analyzeUrl.getStrResponseAwait();

      // 检测书源是否已登录（对应原项目 Line 121-125）
      final loginCheckJs = bookSource.loginCheckJs;
      if (loginCheckJs != null && loginCheckJs.isNotEmpty) {
        // 用 is 判断而非 as 强转：loginCheckJs 未必返回响应对象
        //（返回 null 或字符串都很常见），强转会抛
        // "type 'Null' is not a subtype of type 'StrResponse'"，
        // 导致整个搜索/发现/详情/目录流程直接失败。
        // JS 未返回响应对象时保留原响应，与 http_read_aloud_service 的处理一致。
        final checked = await analyzeUrl.evalJSAsync(loginCheckJs, result: res);
        if (checked is StrResponse) {
          res = checked;
        }
      }

      // 检查重定向（对应原项目 Line 126）
      _checkRedirect(bookSource, res);
    }

    // 正文为空时把 HTTP 状态与原因一起带出去。
    // 只抛「访问网站失败：<url>」的话，403 风控 / 连接被重置 / 超时
    // 在用户看来一模一样，没法判断该重试还是该换源。
    if ((res.body ?? '').isEmpty) {
      final detail = res.message.isEmpty ? '' : ' ${res.message}';
      throw Exception(
        '${I18nFmt.errorGetWebContent(res.url)}'
        '（HTTP ${res.code}$detail）',
      );
    }

    return await parseWith(res);
  }

  /// 规则是否是「整条都是 JS」（`@js:...` 或 `<js>...</js>`）
  static bool _isPureJsRule(String rule) {
    if (rule.isEmpty) return false;
    final lower = rule.toLowerCase();
    if (lower.startsWith('@js:')) return true;
    return lower.startsWith('<js>') && lower.endsWith('</js>');
  }

  /// 获取书籍详情（对应原项目 getBookInfoAwait Line 152-193）
  static Future<Book> getBookInfoAwait(
    BookSource bookSource,
    Book book, {
    bool canReName = true,
  }) async {
    // JS 单文件书源：走引擎 getBookInfo 函数（对应上游 JsSource 接入）
    if (bookSource.isJsSource) {
      return _getBookInfoByJs(bookSource, book);
    }

    // 移除所有书籍类型，添加书源类型（对应原项目 Line 154-156）
    book.removeAllBookType();
    book.addType([bookSource.getBookType()]);

    // 如果已有 infoHtml，直接解析（对应原项目 Line 158-160）
    if (book.infoHtml != null && book.infoHtml!.isNotEmpty) {
      await BookInfoParser.parseBookInfo(
        source: bookSource,
        book: book,
        html: book.infoHtml!,
        baseUrl: book.bookUrl,
        redirectUrl: book.bookUrl,
        canReName: canReName,
      );
      return book;
    }

    // 构建 AnalyzeUrl（对应原项目 Line 169-175）
    // 注意：原项目使用 book.bookUrl 作为 mUrl，不是 tocUrl
    final analyzeUrl = AnalyzeUrl(
      mUrl: book.bookUrl,
      baseUrl: bookSource.bookSourceUrl,
      source: bookSource,
      ruleData: book,
    );

    // 发送 HTTP 请求（对应原项目 Line 170）
    var res = await analyzeUrl.getStrResponseAwait();

    // 检测书源是否已登录（对应原项目 Line 172-176）
    final loginCheckJs = bookSource.loginCheckJs;
    if (loginCheckJs != null && loginCheckJs.isNotEmpty) {
      // 用 is 判断而非 as 强转：loginCheckJs 未必返回响应对象
      //（返回 null 或字符串都很常见），强转会抛
      // "type 'Null' is not a subtype of type 'StrResponse'"，
      // 导致整个搜索/发现/详情/目录流程直接失败。
      // JS 未返回响应对象时保留原响应，与 http_read_aloud_service 的处理一致。
      final checked = await analyzeUrl.evalJSAsync(loginCheckJs, result: res);
      if (checked is StrResponse) {
        res = checked;
      }
    }

    // 检查重定向（对应原项目 Line 177）
    _checkRedirect(bookSource, res);

    // 调用 BookInfoParser.parseBookInfo 解析结果（对应原项目 Line 178-192）
    // 注意：直接修改传入的 book 对象
    await BookInfoParser.parseBookInfo(
      source: bookSource,
      book: book,
      html: res.body ?? '',
      baseUrl: book.bookUrl, // 与原项目一致，使用 book.bookUrl 作为 baseUrl
      redirectUrl: res.url,
      canReName: canReName,
    );

    return book;
  }

  /// 获取章节列表（对应原项目 getChapterListAwait Line 196-267）
  static Future<List<BookChapter>> getChapterListAwait(
    BookSource bookSource,
    Book book, {
    bool runPreJs = false,
  }) async {
    // JS 单文件书源：走引擎 getChapters 函数（对应上游 JsSource 接入）
    if (bookSource.isJsSource) {
      return _getChapterListByJs(bookSource, book);
    }

    // 移除所有书籍类型，添加书源类型（对应原项目 Line 198-200）
    book.removeAllBookType();
    book.addType([bookSource.getBookType()]);

    // 执行 preUpdateJs（如果需要）（对应原项目 Line 202-204）
    if (runPreJs) {
      await runPreUpdateJs(bookSource, book);
    }

    // 如果 bookUrl == tocUrl 且已有 tocHtml，直接解析（对应原项目 Line 206-208）
    if (book.bookUrl == book.tocUrl &&
        book.tocHtml != null &&
        book.tocHtml!.isNotEmpty) {
      final result = await BookChapterListParser.parseChapterList(
        source: bookSource,
        book: book,
        html: book.tocHtml!,
        baseUrl: book.bookUrl,
        redirectUrl: book.bookUrl,
      );
      return result;
    }

    // 构建 AnalyzeUrl（对应原项目 Line 210-217）
    final analyzeUrl = AnalyzeUrl(
      mUrl: book.tocUrl,
      baseUrl: book.bookUrl,
      source: bookSource,
      ruleData: book,
    );

    // 发送 HTTP 请求（对应原项目 Line 218）
    var res = await analyzeUrl.getStrResponseAwait();

    // 检测书源是否已登录（对应原项目 Line 220-224）
    final loginCheckJs = bookSource.loginCheckJs;
    if (loginCheckJs != null && loginCheckJs.isNotEmpty) {
      // 用 is 判断而非 as 强转：loginCheckJs 未必返回响应对象
      //（返回 null 或字符串都很常见），强转会抛
      // "type 'Null' is not a subtype of type 'StrResponse'"，
      // 导致整个搜索/发现/详情/目录流程直接失败。
      // JS 未返回响应对象时保留原响应，与 http_read_aloud_service 的处理一致。
      final checked = await analyzeUrl.evalJSAsync(loginCheckJs, result: res);
      if (checked is StrResponse) {
        res = checked;
      }
    }

    // 检查重定向（对应原项目 Line 225）
    _checkRedirect(bookSource, res);

    // 调用 BookChapterListParser.parseChapterList 解析结果（对应原项目 Line 226-266）
    //
    // 对齐上游 WebBook.kt:355-362：baseUrl 用 **book.tocUrl**（章节相对链接的
    // 基准），redirectUrl 才用响应最终地址。此前两者都是 res.url，
    // 目录页发生重定向时章节链接会拼到错误域名/路径。
    final result = await BookChapterListParser.parseChapterList(
      source: bookSource,
      book: book,
      html: res.body ?? '',
      baseUrl: book.tocUrl,
      redirectUrl: res.url,
    );
    return result;
  }

  /// 批量正文（对应上游 WebBook.getContentBatchAwait）
  ///
  /// 书源在 `contentBatch` 规则 / JS 源的 `getContentBatch` 函数里拿到本批
  /// 章节数组，每处理完一章调用 `java.cacheContent` 回存。
  ///
  /// 返回**书源没有回存的章节**，由调用方按普通单章流程重试
  /// （与上游一致：返回值是 missing 而不是成功列表）。
  static Future<List<BookChapter>> getContentBatchAwait(
    BookSource bookSource,
    Book book,
    List<BookChapter> chapters,
  ) async {
    if (bookSource.isJsSource) {
      return JsSourceEngine(
        bookSource,
        book: book,
      ).getContentBatchMissing(chapters);
    }
    return BookContentParser.analyzeContentBatch(
      bookSource: bookSource,
      book: book,
      chapters: chapters,
    );
  }

  /// 获取章节内容（对应原项目 getContentAwait）
  static Future<String> getContentAwait(
    BookSource bookSource,
    Book book,
    BookChapter bookChapter, {
    String? nextChapterUrl,
    bool needSave = true,
  }) async {
    // JS 单文件书源：走引擎 getContent 函数（对应上游 JsSource 接入）
    if (bookSource.isJsSource) {
      return _getContentByJs(
        bookSource,
        book,
        bookChapter,
        nextChapterUrl: nextChapterUrl,
        needSave: needSave,
      );
    }

    // 一级目录不解析（对齐上游 WebBook.kt:427-430：先判卷，再判正文规则；
    // 卷章节的"正文"必须是空串，不能把 tag/更新时间当正文返回）
    if (bookChapter.isVolume && bookChapter.url.startsWith(bookChapter.title)) {
      Debug.log(sourceUrl: bookSource.bookSourceUrl, msg: '⇒一级目录正文不解析规则');
      return '';
    }

    // 检查正文规则
    final contentRule = bookSource.getContentRuleMap();
    if (contentRule['content'] == null || contentRule['content']!.isEmpty) {
      Debug.log(
        sourceUrl: bookSource.bookSourceUrl,
        msg: '⇒正文规则为空,使用章节链接:${bookChapter.url}',
      );
      return bookChapter.url;
    }

    // 如果章节URL == 书籍URL 且已有 tocHtml，直接解析
    if (bookChapter.url == book.bookUrl &&
        book.tocHtml != null &&
        book.tocHtml!.isNotEmpty) {
      return await BookContentParser.parseContent(
        source: bookSource,
        book: book,
        chapter: bookChapter,
        baseUrl: bookChapter.getAbsoluteURL(),
        redirectUrl: bookChapter.getAbsoluteURL(),
        html: book.tocHtml!,
        nextChapterUrl: nextChapterUrl,
        needSave: needSave,
      );
    }

    // 构建 AnalyzeUrl
    final analyzeUrl = AnalyzeUrl(
      mUrl: bookChapter.getAbsoluteURL(),
      baseUrl: book.tocUrl,
      source: bookSource,
      ruleData: book,
      chapter: bookChapter,
    );

    // 发送 HTTP 请求
    var res = await analyzeUrl.getStrResponseAwait(
      jsStr: contentRule['webJs'],
      sourceRegex: contentRule['sourceRegex'],
    );

    // 检测书源是否已登录（对应原项目 loginCheckJs）
    if (bookSource.loginCheckJs != null &&
        bookSource.loginCheckJs!.isNotEmpty) {
      try {
        // 执行 loginCheckJs（对应原项目 analyzeUrl.evalJS）
        final checkResult = await analyzeUrl.evalJSAsync(
          bookSource.loginCheckJs!,
          result: res,
        );

        // 如果返回的是StrResponse，更新res
        if (checkResult is StrResponse) {
          res = checkResult;
        }
      } catch (e) {
        AppLog().put('执行 loginCheckJs 失败', error: e);
      }
    }

    // 检查重定向
    _checkRedirect(bookSource, res);

    // 解析章节内容
    return await BookContentParser.parseContent(
      source: bookSource,
      book: book,
      chapter: bookChapter,
      baseUrl: bookChapter.getAbsoluteURL(),
      redirectUrl: res.url,
      html: res.body ?? '',
      nextChapterUrl: nextChapterUrl,
      needSave: needSave,
    );
  }

  /// 执行 preUpdateJs（对应原项目 runPreUpdateJs Line 211-223）
  /// 执行预更新 JS（对应原项目 WebBook.kt Line 211-223: runPreUpdateJs）
  ///
  /// 在更新目录前执行书源的 preUpdateJs 规则
  /// 使用 AnalyzeRule 传递 book 和 bookSource 上下文（对应原项目 AnalyzeRule(book, bookSource, true)）
  static Future<void> runPreUpdateJs(BookSource bookSource, Book book) async {
    final preUpdateJs = bookSource.ruleToc?.preUpdateJs;
    if (preUpdateJs != null && preUpdateJs.isNotEmpty) {
      try {
        // 使用 AnalyzeRule 传递 book 和 bookSource 上下文（对应原项目 AnalyzeRule(book, bookSource, true)）
        final analyzeRule = AnalyzeRule(
          ruleData: book,
          source: bookSource,
          preUpdateJs: true,
        );
        // 设置协程超时上下文（对应原项目 .setCoroutineContext(coroutineContext)）
        analyzeRule.setCoroutineContext();
        // 执行 preUpdateJs（使用异步版本，因为可能包含 ajax/webView 等异步调用）
        await analyzeRule.evalJSAsync(preUpdateJs);
      } catch (e) {
        // 对应原项目 AppLog.put("执行preUpdateJs规则失败 书源:${bookSource.bookSourceName}", it)
        AppLog().put(
          '执行preUpdateJs规则失败 书源:${bookSource.bookSourceName}',
          error: e,
        );
        rethrow;
      }
    }
  }

  /// 精确搜索书籍（对应原项目 `WebBook.preciseSearchAwait`）
  ///
  /// 用于批量换源 / 自动换源时，根据书名和作者精确匹配书籍。
  ///
  /// 上游返回 `Result<Book>`，找不到时 failure 带
  /// `NoStackTraceException("未搜索到 $name($author) 书籍")`。
  /// Dart 没有 Result，这里直接抛该异常：
  /// - 需要「失败即跳过」的调用方用 `try/catch` 得到等价于 `getOrNull()` 的效果；
  /// - 需要 `getOrThrow()` 的调用方（reGetBook、自动换源）直接用即可。
  static Future<Book> preciseSearchAwait(
    BookSource bookSource,
    String name,
    String author,
  ) async {
    // 调用 searchBookAwait，使用过滤器精确匹配
    final results = await searchBookAwait(
      bookSource,
      name,
      filter: (fName, fAuthor, _) => fName == name && fAuthor == author,
      shouldBreak: (size) => size > 0, // 找到第一个匹配项就停止
    );

    final searchBook = results.firstOrNull;
    if (searchBook == null) {
      throw NoStackTraceException('未搜索到 $name($author) 书籍');
    }

    // 将 SearchBook 转换为 Book
    return Book(
      name: searchBook.name,
      author: searchBook.author,
      kind: searchBook.kind,
      wordCount: searchBook.wordCount,
      coverUrl: searchBook.coverUrl,
      intro: searchBook.intro,
      origin: bookSource.bookSourceUrl,
      originName: bookSource.bookSourceName,
      bookUrl: searchBook.bookUrl,
      tocUrl: searchBook.tocUrl,
    );
  }

  /// 多源精确搜索（对应原项目 `WebBook.preciseSearch`）
  ///
  /// 逐个书源精确搜索，找到第一个匹配就返回；全部失败抛
  /// `NoStackTraceException("没有搜索到<$name>$author")`（上游同文案）。
  ///
  /// 上游返回 `Coroutine<Pair<Book, BookSource>>`；本端没有 Coroutine 抽象，
  /// 用 `Future<(Book, BookSource)>` 作为等价载体。
  static Future<(Book, BookSource)> preciseSearchAwaitAll(
    List<BookSourcePart> bookSourceParts,
    String name,
    String author,
  ) async {
    for (final part in bookSourceParts) {
      final source = await appDb.bookSourceDao.getBookSource(
        part.bookSourceUrl,
      );
      if (source == null) continue;
      try {
        // 上游用 getOrNull()：单个源失败（搜不到/网络错误）直接跳过
        final book = await preciseSearchAwait(source, name, author);
        return (book, source);
      } catch (_) {
        continue;
      }
    }
    throw NoStackTraceException('没有搜索到<$name>$author');
  }
}
