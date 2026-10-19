/// 调试模块 - 100% 对齐原 Android 项目的 Debug.kt
///
/// 提供书源和订阅源的调试功能，包括：
/// - 日志输出（带时间戳）
/// - 多步骤调试（搜索、发现、详情、目录、正文）
/// - 任务管理（取消、清理）
/// - 校验模式支持
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/entities/book_source.dart'; // BookSource
import '../data/entities/book.dart'; // Book
import '../data/entities/book_chapter.dart'; // BookChapter
import '../view_models/web_book.dart'; // WebBook
import 'js_source/js_source_engine.dart'; // JsSourceEngine
import 'js_source/js_source_result.dart'; // JsSourceResult
import '../utils/string_extensions.dart'; // isAbsUrl
import '../helpers/html_formatter.dart'; // HtmlFormatter
import '../data/entities/rss_source.dart'; // RssSource
import '../data/entities/rss_article.dart'; // RssArticle
import '../view_models/rss.dart'; // Rss
import '../helpers/source/rss_source_extensions.dart'; // RssSourceExtensions
import '../utils/app_i18n.dart'; // AppI18n

/// 调试模块
class Debug {
  /// 回调接口
  static Callback? callback;

  /// 静态正则：调试符号清理（static final 避免重复编译）
  /// 注意：与 AppPattern.debugMessageSymbolRegex 字符集不同（含 ︾︽，缺 ◇┌└）
  static final RegExp _debugSymbolRegex = RegExp(r'[︾︽⇒≡]');

  /// 当前调试的书源 URL
  static String? debugSource;

  /// 调试消息映射（用于校验模式）
  static final Map<String, String> debugMessageMap = {};

  /// 调试时间映射（用于校验模式）
  static final Map<String, int> debugTimeMap = {};

  /// 是否正在校验
  static bool isChecking = false;

  /// 是否已取消（对应原项目的 CompositeCoroutine tasks.clear()）
  static bool _isCancelled = false;

  /// 开始时间
  static int startTime = 0;

  /// 初始化
  static void init() {
    startTime = DateTime.now().millisecondsSinceEpoch;
  }

  /// 记录日志
  ///
  /// [sourceUrl] 书源 URL
  /// [msg] 日志消息
  /// [print] 是否打印到控制台
  /// [isHtml] 是否是 HTML 格式
  /// [showTime] 是否显示时间
  /// [state] 状态码（1=正常，-1=错误，1000=完成，10=HTML内容）
  static void log({
    String? sourceUrl,
    String msg = '',
    bool print = true,
    bool isHtml = false,
    bool showTime = true,
    int state = 1,
  }) {
    // 调试模式下输出到控制台（对齐原项目 Log.d("sourceDebug", msg)）
    //
    // Flutter 优化：原项目 Android Log.d 高效且可过滤，Flutter debugPrint 输出量大时
    // 会造成 IDE 严重卡顿（尤其换源并行搜索多书源时）。因此仅在调试面板打开
    // （callback != null 或 debugSource != null）时才输出到控制台，
    // 避免正常搜索/换源操作产生大量控制台输出。
    if (kDebugMode && (callback != null || debugSource != null)) {
      if (state == 10 && msg.length > 200) {
        // HTML 内容只输出前 200 字符 + 长度信息
        debugPrint(
          'sourceDebug: ${msg.substring(0, 200)}... (${msg.length} chars)',
        );
      } else if (msg.length > 500) {
        // 其他大段内容截断到 500 字符
        debugPrint(
          'sourceDebug: ${msg.substring(0, 500)}... (${msg.length} chars)',
        );
      } else {
        debugPrint('sourceDebug: $msg');
      }
    }

    // 调用回调
    if (callback != null) {
      if (debugSource != sourceUrl || !print) return;

      var printMsg = msg;

      // 如果是 HTML，格式化（对应原项目 Line 49）
      if (isHtml) {
        printMsg = HtmlFormatter.format(msg);
      }

      // 添加时间戳
      if (showTime) {
        final time = _formatTime(
          DateTime.now().millisecondsSinceEpoch - startTime,
        );
        printMsg = '$time $printMsg';
      }

      callback!.printLog(state, printMsg);
    }

    // 校验模式
    if (isChecking && sourceUrl != null && msg.length < 30) {
      var printMsg = msg;

      if (isHtml) {
        printMsg = HtmlFormatter.format(msg);
      }

      if (showTime && debugTimeMap.containsKey(sourceUrl)) {
        final time = _formatTime(
          DateTime.now().millisecondsSinceEpoch - debugTimeMap[sourceUrl]!,
        );

        // 移除调试符号
        printMsg = printMsg.replaceAll(_debugSymbolRegex, '');

        debugMessageMap[sourceUrl] = '$time $printMsg';
      }
    }
  }

  /// 简化日志（使用当前 debugSource）
  static void logSimple(String? msg) {
    log(sourceUrl: debugSource, msg: msg ?? '');
  }

  /// 取消调试
  ///
  /// 对应原项目: Debug.cancelDebug() 调用 tasks.clear() 取消所有正在运行的协程
  ///
  /// [destroy] 是否完全销毁（清除 callback 和 debugSource）
  static void cancelDebug({bool destroy = false}) {
    // 设置取消标记，使正在运行的异步操作在下一个检查点退出
    _isCancelled = true;

    if (destroy) {
      debugSource = null;
      callback = null;
    }
  }

  /// 检查是否已取消，如果已取消则抛出异常中断异步操作
  ///
  /// 在每个异步操作的关键检查点调用，对应原项目的 currentCoroutineContext().ensureActive()
  static void _ensureActive() {
    if (_isCancelled) {
      throw StateError(AppI18n.t('debug_task_cancelled'));
    }
  }

  /// 重置取消状态（在开始新的调试任务时调用）
  static void _resetCancel() {
    _isCancelled = false;
  }

  /// 开始校验书源
  static void startChecking(String sourceUrl) {
    isChecking = true;
    debugTimeMap[sourceUrl] = DateTime.now().millisecondsSinceEpoch;
    debugMessageMap[sourceUrl] = '${_formatTime(0)} 开始校验';
  }

  /// 完成校验
  static void finishChecking() {
    isChecking = false;
  }

  /// 获取响应时间
  static int getRespondTime(String sourceUrl) {
    return debugTimeMap[sourceUrl] ?? 180000; // 默认 CheckSource.timeout
  }

  /// 更新最终消息
  static void updateFinalMessage(String sourceUrl, String state) {
    if (debugTimeMap.containsKey(sourceUrl) &&
        debugMessageMap.containsKey(sourceUrl)) {
      final spendingTime =
          DateTime.now().millisecondsSinceEpoch - debugTimeMap[sourceUrl]!;

      debugTimeMap[sourceUrl] = state == '校验成功'
          ? spendingTime
          : 180000 + spendingTime; // CheckSource.timeout

      final printTime = _formatTime(spendingTime);
      debugMessageMap[sourceUrl] = '$printTime $state';
    }
  }

  /// 开始调试订阅源（对应原项目 Debug.startDebug Line 110-139）
  ///
  /// [sortIndex] 调试第几个分类。原项目固定取 `sortUrls().first`，
  /// 于是多分类的源只能调试第一个；若问题出在其它分类（例如某个分类的
  /// 规则在特定 URL 下才失败），就完全无法定位，只能手动改源。
  static Future<void> startDebugRss(
    RssSource rssSource, {
    int sortIndex = 0,
  }) async {
    cancelDebug();
    _resetCancel();
    debugSource = rssSource.sourceUrl;
    logSimple('︾开始解析');

    try {
      // 获取全部分类URL（对应原项目 Line 114 取 first，这里可指定）
      final sortList = await RssSourceExtensions.sortUrls(rssSource);
      _ensureActive();

      if (sortList.isEmpty) {
        log(sourceUrl: debugSource, msg: '⇒没有可用分类', showTime: false);
        log(sourceUrl: debugSource, msg: '︽解析完成', showTime: false, state: 1000);
        return;
      }

      final index = sortIndex.clamp(0, sortList.length - 1);
      final sort = sortList[index];
      final sortName = sort.key; // 分类名称
      final sortUrl = sort.value; // 分类URL
      logSimple('︾分类[$index/${sortList.length}]: $sortName');

      // 调用 Rss.getArticlesAwait（对应原项目 Line 115）
      final (articles, nextUrl) = await RssNotifier.getArticlesAwait(
        sortName,
        sortUrl,
        rssSource,
        1,
      );
      _ensureActive();

      if (articles.isEmpty) {
        log(sourceUrl: debugSource, msg: '⇒列表页解析成功，为空', showTime: false);
        log(sourceUrl: debugSource, msg: '︽解析完成', showTime: false, state: 1000);
      } else {
        final ruleContent = rssSource.ruleContent;

        // 检查是否有描述规则（对应原项目 Line 122）
        final hasRuleArticles =
            rssSource.ruleArticles != null &&
            rssSource.ruleArticles!.isNotEmpty;
        final hasNoRuleDescription =
            rssSource.ruleDescription == null ||
            rssSource.ruleDescription!.isEmpty;

        if (hasRuleArticles && hasNoRuleDescription) {
          log(sourceUrl: debugSource, msg: '︽列表页解析完成', showTime: false);
          log(sourceUrl: debugSource, showTime: false);

          if (ruleContent == null || ruleContent.isEmpty) {
            log(
              sourceUrl: debugSource,
              msg: '⇒内容规则为空，默认获取整个网页',
              showTime: false,
              state: 1000,
            );
          } else {
            // 调试第一篇文章的内容页（对应原项目 Line 128）
            await _rssContentDebug(articles.first, ruleContent, rssSource);
          }
        } else {
          log(sourceUrl: debugSource, msg: '⇒存在描述规则，不解析内容页', showTime: false);
          log(
            sourceUrl: debugSource,
            msg: '︽解析完成',
            showTime: false,
            state: 1000,
          );
        }
      }
    } on StateError catch (e) {
      // 调试任务被取消，静默处理
      if (e.message == AppI18n.t('debug_task_cancelled')) {
        log(
          sourceUrl: debugSource,
          msg: '︽调试已取消',
          showTime: false,
          state: 1000,
        );
      } else {
        rethrow;
      }
    } catch (e) {
      log(sourceUrl: debugSource, msg: '❌ 错误: $e', state: -1);
    }
  }

  /// RSS 内容页调试（对应原项目 Debug.rssContentDebug Line 141-156）
  static Future<void> _rssContentDebug(
    RssArticle rssArticle,
    String ruleContent,
    RssSource rssSource,
  ) async {
    log(sourceUrl: debugSource, msg: '︾开始解析内容页');

    try {
      // 调用 Rss.getContentAwait（对应原项目 Line 148）
      final content = await RssNotifier.getContentAwait(
        rssArticle,
        ruleContent,
        rssSource,
      );
      _ensureActive();

      log(sourceUrl: debugSource, msg: content);
      log(
        sourceUrl: debugSource,
        msg: '︽内容页解析完成',
        showTime: false,
        state: 1000,
      );
    } on StateError catch (e) {
      if (e.message == AppI18n.t('debug_task_cancelled')) {
        log(
          sourceUrl: debugSource,
          msg: '︽调试已取消',
          showTime: false,
          state: 1000,
        );
      } else {
        rethrow;
      }
    } catch (e) {
      log(sourceUrl: debugSource, msg: '❌ 错误: $e', state: -1);
    }
  }

  /// 开始调试书源
  ///
  /// [bookSource] 书源对象
  /// [key] 调试关键字（可以是搜索词、URL、特殊前缀）
  static Future<void> startDebugBook(dynamic bookSource, String key) async {
    cancelDebug();
    _resetCancel();
    debugSource = bookSource.bookSourceUrl;
    startTime = DateTime.now().millisecondsSinceEpoch;

    // JS 单文件书源：走引擎函数调试并展示原始返回值（对应上游 JsSourceDebug）
    if (bookSource is BookSource && bookSource.isJsSource) {
      try {
        await _jsDebugBook(bookSource, key);
      } on StateError catch (e) {
        if (e.message == AppI18n.t('debug_task_cancelled')) {
          logSimple('︽调试已取消');
        } else {
          rethrow;
        }
      }
      return;
    }

    try {
      // 判断 key 类型
      if (_isAbsUrl(key)) {
        // 绝对 URL：详情页调试
        logSimple('⇒开始访问详情页:$key');
        await _infoDebug(
          bookSource,
          _createBook(bookSource.bookSourceUrl, bookUrl: key),
        );
      } else if (key.contains('::')) {
        // 发现页调试
        final url = key.split('::').last;
        logSimple('⇒开始访问发现页:$url');
        await _exploreDebug(bookSource, url);
      } else if (key.startsWith('++')) {
        // 目录页调试
        final url = key.substring(2);
        logSimple('⇒开始访问目录页:$url');
        await _tocDebug(
          bookSource,
          _createBook(bookSource.bookSourceUrl, tocUrl: url),
        );
      } else if (key.startsWith('--')) {
        // 正文页调试
        final url = key.substring(2);
        logSimple('⇒开始访问正文页:$url');
        final chapter = _createChapter(AppI18n.t('debug'), url);
        await _contentDebug(
          bookSource,
          _createBook(bookSource.bookSourceUrl),
          chapter,
          null,
        );
      } else {
        // 搜索调试
        logSimple('⇒开始搜索关键字:$key');
        await _searchDebug(bookSource, key);
      }
    } on StateError catch (e) {
      // 调试任务被取消，静默处理
      if (e.message == AppI18n.t('debug_task_cancelled')) {
        logSimple('︽调试已取消');
      } else {
        rethrow;
      }
    }
  }

  // ==================== JS 单文件书源调试（对应上游 JsSourceDebugModel）====================

  /// JS 书源调试入口：按 key 类型调用对应函数并展示原始返回值
  static Future<void> _jsDebugBook(BookSource bookSource, String key) async {
    if (_isAbsUrl(key)) {
      // 绝对 URL：详情页调试
      logSimple('⇒开始访问详情页:$key');
      final book = _createBook(bookSource.bookSourceUrl, bookUrl: key);
      await _jsInfoDebug(bookSource, book);
    } else if (key.contains('::')) {
      // 发现页调试
      final url = key.split('::').last;
      logSimple('⇒开始访问发现页:$url');
      final json = await JsSourceEngine(bookSource).explore(url, 1);
      _logJsResult('explore', json);
      _ensureActive();
      final books = JsSourceResult.parseBooks(json);
      if (books.isEmpty) {
        logSimple('≡没有发现书籍');
        return;
      }
      logSimple('≡找到 ${books.length} 本书');
      await _jsInfoDebug(bookSource, books.first.toBook());
    } else if (key.startsWith('++')) {
      // 目录页调试
      final url = key.substring(2);
      logSimple('⇒开始访问目录页:$url');
      final book = _createBook(bookSource.bookSourceUrl, tocUrl: url);
      await _jsTocDebug(bookSource, book);
    } else if (key.startsWith('--')) {
      // 正文页调试
      final url = key.substring(2);
      logSimple('⇒开始访问正文页:$url');
      final chapter = _createChapter(AppI18n.t('debug'), url);
      await _jsContentDebug(
        bookSource,
        _createBook(bookSource.bookSourceUrl),
        chapter,
      );
    } else {
      // 搜索调试
      logSimple('⇒开始搜索关键字:$key');
      final json = await JsSourceEngine(bookSource).search(key, 1);
      _logJsResult('search', json);
      _ensureActive();
      final books = JsSourceResult.parseBooks(json);
      if (books.isEmpty) {
        logSimple('≡没有搜索结果');
        return;
      }
      logSimple('≡找到 ${books.length} 本书');
      await _jsInfoDebug(bookSource, books.first.toBook());
    }
  }

  /// 打印 JS 函数原始返回值（对应上游展示函数原始返回值）
  static void _logJsResult(String function, String? json) {
    final text = json ?? 'null';
    logSimple('≡$function 函数原始返回值');
    logSimple(text.length > 2000 ? '${text.substring(0, 2000)}…' : text);
  }

  /// JS 书源详情调试：getBookInfo 原始返回值 + 解析结果
  static Future<void> _jsInfoDebug(BookSource bookSource, Book book) async {
    logSimple('︾开始解析详情页');
    try {
      final json = await JsSourceEngine(bookSource, book: book).getBookInfo(book);
      _logJsResult('getBookInfo', json);
      _ensureActive();
      await _infoDebug(bookSource, book);
    } on StateError {
      rethrow;
    } catch (e) {
      logSimple('❌ 错误: $e');
    }
  }

  /// JS 书源目录调试：getChapters 原始返回值 + 解析结果
  static Future<void> _jsTocDebug(BookSource bookSource, Book book) async {
    logSimple('︾开始解析目录页');
    try {
      final json = await JsSourceEngine(bookSource, book: book).getChapters(book);
      _logJsResult('getChapters', json);
      _ensureActive();
      await _tocDebug(bookSource, book);
    } on StateError {
      rethrow;
    } catch (e) {
      logSimple('❌ 错误: $e');
    }
  }

  /// JS 书源正文调试：getContent 原始返回值 + 解析结果
  static Future<void> _jsContentDebug(
    BookSource bookSource,
    Book book,
    BookChapter chapter,
  ) async {
    logSimple('︾开始解析正文页');
    try {
      final json = await JsSourceEngine(
        bookSource,
        book: book,
        chapter: chapter,
      ).getContent(chapter, book: book);
      _logJsResult('getContent', json);
      _ensureActive();
      await _contentDebug(bookSource, book, chapter, null);
    } on StateError {
      rethrow;
    } catch (e) {
      logSimple('❌ 错误: $e');
    }
  }

  /// 发现页调试（对应原项目 Debug.exploreDebug）
  static Future<void> _exploreDebug(BookSource bookSource, String url) async {
    logSimple('︾开始解析发现页');

    try {
      // 调用 WebBook.exploreBookAwait（对应原项目 Line 240）
      final exploreBooks = await WebBook.exploreBookAwait(bookSource, url);
      _ensureActive();

      if (exploreBooks.isEmpty) {
        logSimple('≡没有发现书籍');
      } else {
        logSimple('︽发现页解析完成');
        logSimple('≡找到 ${exploreBooks.length} 本书');

        // 如果有书籍，继续调试第一本的详情、目录、正文
        if (exploreBooks.isNotEmpty) {
          final firstBook = exploreBooks.first.toBook();
          await _infoDebug(bookSource, firstBook);
        }
      }
    } on StateError {
      // 调试任务被取消，向上抛出
      rethrow;
    } catch (e) {
      logSimple('❌ 错误: $e');
    }
  }

  /// 搜索页调试（对应原项目 Debug.searchDebug）
  static Future<void> _searchDebug(BookSource bookSource, String key) async {
    logSimple('︾开始解析搜索页');

    try {
      // 调用 WebBook.searchBookAwait（对应原项目 Line 231）
      final searchBooks = await WebBook.searchBookAwait(bookSource, key);
      _ensureActive();

      if (searchBooks.isEmpty) {
        logSimple('≡没有搜索结果');
      } else {
        logSimple('︽搜索页解析完成');
        logSimple('≡找到 ${searchBooks.length} 本书');

        // 如果有书籍，继续调试第一本的详情、目录、正文
        if (searchBooks.isNotEmpty) {
          final firstBook = searchBooks.first.toBook();
          await _infoDebug(bookSource, firstBook);
        }
      }
    } on StateError {
      // 调试任务被取消，向上抛出
      rethrow;
    } catch (e) {
      logSimple('❌ 错误: $e');
    }
  }

  /// 详情页调试（对应原项目 Debug.infoDebug）
  static Future<void> _infoDebug(BookSource bookSource, Book book) async {
    // 如果已有目录链接，跳过详情页
    if (book.tocUrl.isNotEmpty) {
      logSimple('≡已获取目录链接,跳过详情页');
      await _tocDebug(bookSource, book);
      return;
    }

    logSimple('︾开始解析详情页');

    try {
      // 调用 WebBook.getBookInfoAwait（对应原项目 Line 220）
      await WebBook.getBookInfoAwait(bookSource, book);
      _ensureActive();

      logSimple('︽详情页解析完成');
      logSimple('≡书名: ${book.name}');
      logSimple('≡作者: ${book.getRealAuthor()}');

      // 继续调试目录页（对应原项目 Line 252-255: 文件类书源跳过解析目录）
      if (!book.isWebFile) {
        await _tocDebug(bookSource, book);
      } else {
        logSimple('≡文件类书源跳过解析目录');
        log(sourceUrl: debugSource, msg: '︽解析完成', showTime: false, state: 1000);
      }
    } on StateError {
      // 调试任务被取消，向上抛出
      rethrow;
    } catch (e) {
      logSimple('❌ 错误: $e');
    }
  }

  /// 目录页调试（对应原项目 Debug.tocDebug）
  static Future<void> _tocDebug(BookSource bookSource, Book book) async {
    logSimple('︾开始解析目录页');

    try {
      // 调用 WebBook.getChapterListAwait（对应原项目 Line 265-283）
      final chapters = await WebBook.getChapterListAwait(bookSource, book);
      _ensureActive();

      if (chapters.isEmpty) {
        logSimple('≡没有正文章节');
      } else {
        logSimple('︽目录页解析完成');
        logSimple('≡找到 ${chapters.length} 章');

        // 过滤卷章节并取前2个（对应原项目 Line 270-271）
        final toc = chapters
            .where(
              (chapter) =>
                  !(chapter.isVolume && chapter.url.startsWith(chapter.title)),
            )
            .take(2)
            .toList();

        if (toc.isEmpty) {
          logSimple('≡没有正文章节');
        } else {
          // 继续调试正文页
          final nextChapterUrl = toc.length > 1 ? toc[1].url : toc[0].url;
          await _contentDebug(bookSource, book, toc[0], nextChapterUrl);
        }
      }
    } on StateError {
      // 调试任务被取消，向上抛出
      rethrow;
    } catch (e) {
      logSimple('❌ 错误: $e');
    }
  }

  /// 正文页调试（对应原项目 Debug.contentDebug）
  static Future<void> _contentDebug(
    BookSource bookSource,
    Book book,
    BookChapter chapter,
    String? nextChapterUrl,
  ) async {
    logSimple('︾开始解析正文页');

    try {
      // 调用 WebBook.getContentAwait（对应原项目 Line 294-301）
      final content = await WebBook.getContentAwait(
        bookSource,
        book,
        chapter,
        nextChapterUrl: nextChapterUrl,
        needSave: false,
      );
      _ensureActive();

      logSimple('︽正文页解析完成');
      logSimple('≡内容长度: ${content.length} 字符');

      // 显示部分内容（最多 200 字符）
      final preview = content.length > 200
          ? '${content.substring(0, 200)}...'
          : content;
      logSimple('≡内容预览: $preview');
    } on StateError {
      // 调试任务被取消，向上抛出
      rethrow;
    } catch (e) {
      logSimple('❌ 错误: $e');
    }
  }

  /// 格式化时间 [mm:ss.SSS]
  static String _formatTime(int milliseconds) {
    final minutes = (milliseconds / 60000).floor();
    final seconds = ((milliseconds % 60000) / 1000).floor();
    final millis = milliseconds % 1000;

    return '[${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}.${millis.toString().padLeft(3, '0')}]';
  }

  /// 检查是否是绝对 URL（对应原项目 Debug.kt Line 163: key.isAbsUrl()）
  ///
  /// 注意 http/https 前缀判断是**大小写不敏感**的（StringExtensions.kt Line 36-39）。
  static bool _isAbsUrl(String url) => url.isAbsUrl();

  /// 创建 Book 对象
  static Book _createBook(String origin, {String? bookUrl, String? tocUrl}) {
    // 创建一个临时的 Book 对象用于调试
    return Book(
      name: AppI18n.t('debug_book'),
      author: AppI18n.t('unknown_value'),
      bookUrl: bookUrl ?? origin,
      tocUrl: tocUrl ?? '',
      origin: origin,
    );
  }

  /// 创建 BookChapter 对象
  static BookChapter _createChapter(String title, String url) {
    // 创建一个临时的 BookChapter 对象用于调试
    return BookChapter(url: url, title: title);
  }
}

/// 调试回调接口
abstract class Callback {
  void printLog(int state, String msg);
}
