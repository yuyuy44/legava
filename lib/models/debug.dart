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
import './check_source.dart'; // CheckSource.timeout

/// 调试模块
class Debug {
  /// 回调接口
  ///
  /// 对应上游 `Debug.callback`：同一时刻只允许一个调试会话持有，
  /// 通过 [tryAcquireCallback] 获取、通过 `cancelDebug(owner: ...)` 释放，
  /// 避免页面销毁时误取消其它调试会话。
  static Callback? callback;

  /// 静态正则：调试符号清理（static final 避免重复编译）
  /// 对应上游 AppPattern.debugMessageSymbolRegex：`[⇒◇┌└≡]`
  static final RegExp _debugSymbolRegex = RegExp(r'[⇒◇┌└≡]');

  /// 当前调试的书源 URL
  static String? debugSource;

  /// 调试消息映射（用于校验模式）
  static final Map<String, String> debugMessageMap = {};

  /// 按书源累积的调试日志（校验收尾时持久化，供重启后查看完整过程）
  ///
  /// [debugMessageMap] 只保留**最后一条**消息（列表项就显示这一行），
  /// 完整过程此前没有留存；这里额外按源累积，校验结束时写库。
  static final Map<String, StringBuffer> _checkLogBuffers = {};

  /// 最多保留多少个书源的日志缓冲
  ///
  /// 不设上限时批量校验（数百个书源）会让缓冲只增不减，
  /// 每个源最多 20KB —— 800 个源就是十几 MB 常驻且持续增长。
  static const int maxCheckLogBuffers = 100;

  /// 缓冲的新近使用顺序（LRU 淘汰用）
  static final List<String> _checkLogBufferOrder = [];

  /// 累积一条调试日志
  static void appendCheckLog(String? sourceUrl, String line) {
    if (sourceUrl == null || sourceUrl.isEmpty) return;

    // LRU：淘汰最久未写入的源，保持缓冲规模可控
    if (!_checkLogBuffers.containsKey(sourceUrl)) {
      _checkLogBuffers[sourceUrl] = StringBuffer();
      _checkLogBufferOrder.add(sourceUrl);
      while (_checkLogBufferOrder.length > maxCheckLogBuffers) {
        final oldest = _checkLogBufferOrder.removeAt(0);
        _checkLogBuffers.remove(oldest);
      }
    } else {
      _checkLogBufferOrder
        ..remove(sourceUrl)
        ..add(sourceUrl);
    }

    final sb = _checkLogBuffers[sourceUrl]!;
    // 单源上限约 20KB，避免超长日志（整页 HTML）撑爆缓冲
    if (sb.length > 20000) return;
    sb.writeln(line);
  }

  /// 取出并清空某源的累积日志
  static String takeCheckLog(String sourceUrl) {
    final sb = _checkLogBuffers.remove(sourceUrl);
    return sb?.toString().trim() ?? '';
  }

  /// 读取某源的累积日志（**不清空**，供界面反复查看）
  ///
  /// [debugMessageMap] 只有最后一行，完整过程在这里。
  /// 这是内存态：重启应用后自然消失（与上游一致，不做持久化）。
  static String checkLogOf(String sourceUrl) {
    return _checkLogBuffers[sourceUrl]?.toString().trim() ?? '';
  }

  /// 丢弃某源的累积日志
  ///
  /// 批量校验几百个源时，缓冲上限（[maxCheckLogBuffers]）会把早期的日志挤掉。
  /// 校验通过的源不需要留存完整过程，收尾时清掉，把容量让给失败源——
  /// 这样「哪个源失败、卡在哪一步」的日志不会被无关的成功源冲掉。
  static void clearCheckLog(String sourceUrl) {
    _checkLogBuffers.remove(sourceUrl);
    _checkLogBufferOrder.remove(sourceUrl);
  }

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
    // 上游是 `if (BuildConfig.DEBUG) Log.d("sourceDebug", msg)` —— 无条件输出。
    // 但这是**平台差异**：Android 的 Log.d 只进 logcat，用户看不到；
    // 桌面端 debugPrint 直接打到用户正在看的控制台，阅读/搜索时会被刷屏。
    // 因此只在「调试会话进行中」输出：对齐上游 Log.d 的用途（排查书源），
    // 而不是它「总能看见」的副作用。
    final debugActive = debugSource != null || callback != null;
    if (kDebugMode && debugActive) {
      // 按**长度**截断，不依赖 state：
      // 书源调试会打出整页 HTML（几百 KB），大量输出会让 IDE 卡顿，
      // 也把真正的错误信息淹没。此前只在 state==10 时截断，但很多
      // 调用点没标 state，msg 同样是整页源码，于是控制台被 HTML 刷满。
      // 调试面板里仍是完整内容，这里只影响控制台。
      if (msg.length > 200) {
        debugPrint(
          'sourceDebug: ${msg.substring(0, 200)}... (${msg.length} chars)',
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
        // 同步累积到完整日志缓冲（供校验收尾时持久化）
        appendCheckLog(sourceUrl, '$time $printMsg');
      }
    }
  }

  /// 简化日志（使用当前 debugSource）
  static void logSimple(String? msg) {
    log(sourceUrl: debugSource, msg: msg ?? '');
  }

  /// 尝试获取调试通道（对应上游 `Debug.tryAcquireCallback`）
  ///
  /// 同一时刻只允许一个回调持有调试通道：
  /// - 没有占用者时直接占用并返回 true；
  /// - 已被同一 owner 占用时返回 true（重复开始调试）；
  /// - 已被其它 owner 占用（或正在校验）时返回 false。
  static bool tryAcquireCallback(Callback owner) {
    if (isChecking) return false;
    final current = callback;
    if (current != null) return identical(current, owner);
    callback = owner;
    return true;
  }

  /// 取消调试（对应上游 `Debug.cancelDebug(owner)`）
  ///
  /// [destroy] 是否完全销毁（清除 callback 和 debugSource）
  /// [owner] 占用调试通道的回调。传入后只有持有者才能取消，
  /// 避免页面 onDispose 时把其它正在运行的调试会话一起杀掉。
  ///
  /// 返回是否真正执行了取消。
  static bool cancelDebug({bool destroy = false, Callback? owner}) {
    if (owner != null && !identical(callback, owner)) {
      // 通道已释放或已被其它调试会话占用，不能动别人的会话
      return false;
    }

    // 设置取消标记，使正在运行的异步操作在下一个检查点退出
    _isCancelled = true;

    if (destroy) {
      debugSource = null;
      callback = null;
    }
    return true;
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

  /// 获取响应时间（毫秒）
  ///
  /// 对应上游 `Debug.getRespondTime`：`now - 开始校验时间`；校验失败时再加
  /// `CheckSource.timeout`（用于"按响应时间换源"时把失败源排到后面）。
  ///
  /// 注意：`debugTimeMap` 里必须始终是**开始时间戳**；
  /// 之前 [updateFinalMessage] 会把它改写成耗时，导致随后取值变成
  /// `now - 耗时` ≈ 1.7e12 并持久化进 `respondTime`，排序彻底失效。
  static int getRespondTime(String sourceUrl, {bool succeeded = true}) {
    final start = debugTimeMap[sourceUrl];
    if (start == null) return CheckSource.timeout;
    final spendingTime = DateTime.now().millisecondsSinceEpoch - start;
    return succeeded ? spendingTime : CheckSource.timeout + spendingTime;
  }

  /// 更新某书源的最终消息（对应上游 `updateFinalMessage(sessionId, url, msg)`）
  ///
  /// 只写消息，不动 [debugTimeMap]（那是开始时间戳，响应时间要用）。
  static void updateFinalMessage(
    int sessionId,
    String sourceUrl,
    String state,
  ) {
    if (!isCheckingSession(sessionId)) return;
    final start = debugTimeMap[sourceUrl];
    if (start == null) return;
    final spendingTime = DateTime.now().millisecondsSinceEpoch - start;
    debugMessageMap[sourceUrl] = '${_formatTime(spendingTime)} $state';
  }

  // ==================== 校验会话 / 快照 ====================
  //
  // 对应上游 `Debug.kt` 的 check-session 区：
  // 一次「校验书源」是一个 session，服务在多线程里并发跑各书源，
  // 界面/API 通过 `getCheckSnapshot(sessionId, urls)` 取各自的进度与结果，
  // 结束后快照保留在 `_finishedCheckSnapshots`（最多 4 个），
  // 便于 API 在校验刚结束时取到最终结果。

  /// 已结束会话快照的保留上限（对应上游 MAX_FINISHED_CHECK_SESSIONS）
  static const int maxFinishedCheckSessions = 4;

  static int _nextCheckSessionId = 0;
  static int? _activeCheckSessionId;
  static int? _startedCheckSessionId;
  static final Set<String> _activeCheckSourceUrls = <String>{};
  static final Map<String, CheckSourceResult> _activeCheckResults =
      <String, CheckSourceResult>{};
  static final Map<int, CheckSourceSnapshot> _finishedCheckSnapshots =
      <int, CheckSourceSnapshot>{};

  /// 开启校验会话；已被调试面板或其它校验占用时返回 null
  ///
  /// 对应上游 `tryStartCheckSession()`。
  static int? tryStartCheckSession() {
    if (callback != null || isChecking) return null;
    final sessionId = ++_nextCheckSessionId;
    _activeCheckSessionId = sessionId;
    _startedCheckSessionId = null;
    _activeCheckSourceUrls.clear();
    _activeCheckResults.clear();
    isChecking = true;
    return sessionId;
  }

  /// 仅判断能否开始校验（对应上游 `tryStartChecking()`）
  static bool tryStartChecking() => tryStartCheckSession() != null;

  /// 服务真正开始执行该会话（对应上游 `markCheckServiceStarted`）
  static bool markCheckServiceStarted(int sessionId) {
    if (!isChecking || _activeCheckSessionId != sessionId) return false;
    _startedCheckSessionId = sessionId;
    return true;
  }

  /// 服务是否已启动过该会话（或该会话已有结束快照）
  static bool isCheckServiceStarted(int sessionId) =>
      _startedCheckSessionId == sessionId ||
      _finishedCheckSnapshots.containsKey(sessionId);

  /// 该会话是否仍在进行（对应上游 `isChecking(sessionId)`）
  static bool isCheckingSession(int sessionId) =>
      isChecking && _activeCheckSessionId == sessionId;

  /// 当前进行中的校验会话 id
  static int? currentCheckSession() =>
      isChecking ? _activeCheckSessionId : null;

  /// 准备会话：登记本次要校验的书源，清掉它们的历史消息
  ///
  /// 对应上游 `prepareCheckSession(sessionId, sourceUrls)`。
  static void prepareCheckSession(int sessionId, Iterable<String> sourceUrls) {
    if (_activeCheckSessionId != sessionId) return;
    _activeCheckSourceUrls
      ..clear()
      ..addAll(sourceUrls);
    _activeCheckResults.clear();
    for (final url in sourceUrls) {
      debugMessageMap.remove(url);
      debugTimeMap.remove(url);
    }
  }

  /// 取会话快照（对应上游 `getCheckSnapshot`）
  static CheckSourceSnapshot getCheckSnapshot(
    int sessionId,
    Iterable<String> sourceUrls,
  ) {
    final snapshot = _activeCheckSessionId == sessionId
        ? CheckSourceSnapshot(
            Map<String, String>.of(debugMessageMap),
            Map<String, CheckSourceResult>.of(_activeCheckResults),
          )
        : _finishedCheckSnapshots[sessionId] ??
              const CheckSourceSnapshot(
                <String, String>{},
                <String, CheckSourceResult>{},
              );

    return CheckSourceSnapshot(
      <String, String>{
        for (final url in sourceUrls) url: snapshot.messages[url] ?? '',
      },
      <String, CheckSourceResult>{
        for (final url in sourceUrls)
          if (snapshot.results[url] != null) url: snapshot.results[url]!,
      },
    );
  }

  /// 最近一次已完成校验会话（只读，不消费）。
  ///
  /// 本端“最近校验结果”入口据此显示最后一次真正跑过的批次，
  /// 上游 `Debug.finishedCheckSnapshots` 同样保留最近 4 个会话。
  static CheckSourceSnapshot? get latestFinishedCheckSnapshot {
    if (_finishedCheckSnapshots.isEmpty) return null;
    return _finishedCheckSnapshots.entries.last.value;
  }

  /// 最近 4 个已完成会话，按从旧到新排列（对应上游 snapshots FIFO）。
  static List<({int sessionId, CheckSourceSnapshot snapshot})>
      get recentFinishedCheckSnapshots => _finishedCheckSnapshots.entries
          .map((e) => (sessionId: e.key, snapshot: e.value))
          .toList(growable: false);

  /// 最近一次已完成校验会话 id。
  static int? get latestFinishedCheckSessionId {
    if (_finishedCheckSnapshots.isEmpty) return null;
    return _finishedCheckSnapshots.entries.last.key;
  }

  /// 取快照并消费掉已结束会话的快照（对应上游 `takeCheckSnapshot`）
  static CheckSourceSnapshot takeCheckSnapshot(
    int sessionId,
    Iterable<String> sourceUrls,
  ) {
    final snapshot = getCheckSnapshot(sessionId, sourceUrls);
    if (_activeCheckSessionId != sessionId) {
      _finishedCheckSnapshots.remove(sessionId);
    }
    return snapshot;
  }

  /// 记录单个书源的校验结果（对应上游 `recordCheckResult`）
  static void recordCheckResult(
    int sessionId,
    String sourceUrl,
    CheckSourceResult result,
  ) {
    if (_activeCheckSessionId != sessionId) return;
    _activeCheckResults[sourceUrl] = result;
  }

  /// 标记某个书源开始校验（对应上游 `startChecking(sessionId, source)`）
  static void startChecking(int sessionId, String sourceUrl) {
    if (!isChecking || _activeCheckSessionId != sessionId) return;
    // 校验与调试互斥，回调存在不应导致 respondTime 回退到 timeout。
    debugTimeMap[sourceUrl] = DateTime.now().millisecondsSinceEpoch;
    debugMessageMap[sourceUrl] = '${_formatTime(0)} 开始校验';
  }

  /// 结束会话（对应上游 `finishChecking(sessionId)`）
  static bool finishChecking(int sessionId) {
    if (!isChecking || _activeCheckSessionId != sessionId) return false;
    if (_startedCheckSessionId == sessionId) {
      _finishedCheckSnapshots[sessionId] = CheckSourceSnapshot(
        <String, String>{
          for (final url in _activeCheckSourceUrls)
            url: debugMessageMap[url] ?? '',
        },
        <String, CheckSourceResult>{
          for (final url in _activeCheckSourceUrls)
            if (_activeCheckResults[url] != null)
              url: _activeCheckResults[url]!,
        },
      );
    }
    while (_finishedCheckSnapshots.length > maxFinishedCheckSessions) {
      _finishedCheckSnapshots.remove(_finishedCheckSnapshots.keys.first);
    }
    isChecking = false;
    _activeCheckSessionId = null;
    _startedCheckSessionId = null;
    _activeCheckSourceUrls.clear();
    _activeCheckResults.clear();
    return true;
  }

  /// 结束当前会话（无参重载，对应上游 `finishChecking()`）
  static void finishCurrentCheckSession() {
    final session = _activeCheckSessionId;
    if (session != null) finishChecking(session);
  }

  /// 取响应时间（对应上游 `getRespondTime(sessionId, url, succeeded)`）
  static int getRespondTimeInSession(
    int sessionId,
    String sourceUrl, {
    bool succeeded = true,
  }) {
    if (_activeCheckSessionId != sessionId) return CheckSource.timeout;
    return getRespondTime(sourceUrl, succeeded: succeeded);
  }

  /// 更新某书源的中间消息（对应上游 `updateCheckMessage`）
  static void updateCheckMessage(
    int sessionId,
    String sourceUrl,
    String message,
  ) {
    if (_activeCheckSessionId != sessionId) return;
    debugMessageMap[sourceUrl] = '${_formatTime(0)} $message';
  }

  /// 开始调试订阅源（对应原项目 Debug.startDebug Line 110-139）
  ///
  /// [sortIndex] 调试第几个分类。原项目固定取 `sortUrls().first`，
  /// 于是多分类的源只能调试第一个；若问题出在其它分类（例如某个分类的
  /// 规则在特定 URL 下才失败），就完全无法定位，只能手动改源。
  static Future<void> startDebugRss(
    RssSource rssSource, {
    int sortIndex = 0,
    String? key,
  }) async {
    cancelDebug();
    _resetCancel();
    debugSource = rssSource.sourceUrl;
    // 对齐上游 beginDebugSession：每次调试都重置时间戳基准，
    // 否则第二次调试的 [mm:ss.SSS] 会从上一次累计。
    startTime = DateTime.now().millisecondsSinceEpoch;
    logSimple('︾开始解析');

    // 单 URL 源（singleUrl）：打开时是直接显示网页（上游 ReadRssActivity 的
    // singleUrl 模式），没有分类/列表规则可调试。先说明这一点，
    // 免得看到「列表为空」误以为是解析坏了。
    if (rssSource.singleUrl) {
      log(
        sourceUrl: rssSource.sourceUrl,
        msg: '⇒单 URL 源：打开时直接显示网页，这里仍按文章列表流程调试',
        showTime: false,
      );
    }

    try {
      // 对齐上游 Debug.startDebug(rssSource, key)：
      //   "分类::url" → 调试指定分类；绝对地址 → 调试该文章正文；
      //   其它 → 当关键词用 searchUrl 搜索后调试。
      if (key != null && key.trim().isNotEmpty) {
        await _rssDebugByKey(rssSource, key.trim());
        return;
      }

      // 获取全部分类URL（对应原项目 Line 114 取 first，这里可指定）
      //
      // 分类可能是 JS（`<js>...</js>` / `@js:`）：上游会执行脚本得到
      // 「分类名::url&&…」，不传 jsExecutor 会让这类源拿不到分类。
      final sortList = await RssSourceExtensions.sortUrls(
        rssSource,
        jsExecutor: (js) async => (await rssSource.evalJSAsync(js))?.toString(),
      );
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

      await _rssAfterArticles(rssSource, articles);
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
    } catch (e, st) {
      // 对齐上游 `log(debugSource, it.stackTraceStr, state = -1)`：
      // 只有 message 无法定位到具体规则，堆栈是排查规则错误的关键。
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
    }
  }

  /// 按 key 调试订阅源（对应上游 `Debug.startDebug(rssSource, key)`）
  ///
  /// 三种形态：
  /// - `分类名::url`：直接调试该分类（不再依赖 sortUrls 顺序）；
  /// - 绝对地址：当作文章链接，直接调试正文规则；
  /// - 其它：当关键词，用 `searchUrl` 搜索后调试。
  static Future<void> _rssDebugByKey(RssSource rssSource, String key) async {
    // 1. 分类名::url
    if (key.contains('::')) {
      final index = key.indexOf('::');
      final sortName = key.substring(0, index);
      final sortUrl = key.substring(index + 2);
      // 对齐上游 startDebug：先报访问地址，再报开始解析分类页
      logSimple('⇒开始访问分类页:$sortUrl');
      logSimple('︾开始解析分类页');
      final (articles, _) = await RssNotifier.getArticlesAwait(
        sortName,
        sortUrl,
        rssSource,
        1,
      );
      _ensureActive();
      await _rssAfterArticles(rssSource, articles);
      return;
    }

    // 2. 绝对地址 → 正文
    if (key.startsWith('http://') || key.startsWith('https://')) {
      logSimple('⇒开始访问内容页:$key');
      final ruleContent = rssSource.ruleContent;
      if (ruleContent == null || ruleContent.isEmpty) {
        log(
          sourceUrl: debugSource,
          msg: '⇒内容规则为空，默认获取整个网页',
          showTime: false,
          state: 1000,
        );
        return;
      }
      final article = RssArticle(origin: rssSource.sourceUrl, link: key);
      await _rssContentDebug(article, ruleContent, rssSource);
      return;
    }

    // 3. 关键词搜索
    final searchUrl = rssSource.searchUrl;
    if (searchUrl == null || searchUrl.trim().isEmpty) {
      // 对应上游 `log(debugSource, "⇒搜索URL为空", state = -1)`
      log(sourceUrl: debugSource, msg: '⇒搜索URL为空', state: -1);
      return;
    }
    logSimple('⇒开始搜索关键字:$key');
    logSimple('︾开始解析搜索页');
    final (articles, _) = await RssNotifier.getArticlesAwait(
      '搜索',
      searchUrl,
      rssSource,
      1,
      key: key,
    );
    _ensureActive();
    await _rssAfterArticles(rssSource, articles);
  }

  /// 列表解析完之后的公共流程：空列表收尾，否则按需调试正文
  static Future<void> _rssAfterArticles(
    RssSource rssSource,
    List<RssArticle> articles,
  ) async {
    if (articles.isEmpty) {
      log(sourceUrl: debugSource, msg: '⇒列表页解析成功，为空', showTime: false);
      log(sourceUrl: debugSource, msg: '︽解析完成', showTime: false, state: 1000);
      return;
    }

    final ruleContent = rssSource.ruleContent;

    // 检查是否有描述规则（对应原项目 Line 122）
    final hasRuleArticles =
        rssSource.ruleArticles != null && rssSource.ruleArticles!.isNotEmpty;
    final hasNoRuleDescription =
        rssSource.ruleDescription == null || rssSource.ruleDescription!.isEmpty;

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
      log(sourceUrl: debugSource, msg: '︽解析完成', showTime: false, state: 1000);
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
    } catch (e, st) {
      // 对齐上游 `log(debugSource, it.stackTraceStr, state = -1)`：
      // 只有 message 无法定位到具体规则，堆栈是排查规则错误的关键。
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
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
          log(sourceUrl: debugSource, msg: '︽调试已取消', state: 1000);
        } else {
          rethrow;
        }
      } catch (e, st) {
        // 兜底：任何未预期异常都必须收尾，否则调试面板一直转圈
        log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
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
        // 发现页调试（对齐上游 substringAfter("::")：取第一个 :: 之后全部）
        final url = key.substring(key.indexOf('::') + 2);
        logSimple('⇒开始访问发现页:$url');
        await _exploreDebug(bookSource, url);
      } else if (key.startsWith('++')) {
        // 目录页调试
        final url = key.substring(2);
        logSimple('⇒开始访目录页:$url');
        await _tocDebug(
          bookSource,
          _createBook(bookSource.bookSourceUrl, tocUrl: url),
        );
      } else if (key.startsWith('--')) {
        // 正文页调试
        final url = key.substring(2);
        logSimple('⇒开始访正文页:$url');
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
        log(sourceUrl: debugSource, msg: '︽调试已取消', state: 1000);
      } else {
        rethrow;
      }
    } catch (e, st) {
      // 兜底：任何未预期异常都必须收尾，否则调试面板一直转圈
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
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
        log(sourceUrl: debugSource, msg: '︽未获取到书籍', state: -1);
        return;
      }
      logSimple('≡找到 ${books.length} 本书');
      await _jsInfoDebug(bookSource, books.first.toBook());
    } else if (key.startsWith('++')) {
      // 目录页调试
      final url = key.substring(2);
      logSimple('⇒开始访目录页:$url');
      final book = _createBook(bookSource.bookSourceUrl, tocUrl: url);
      await _jsTocDebug(bookSource, book);
    } else if (key.startsWith('--')) {
      // 正文页调试
      final url = key.substring(2);
      logSimple('⇒开始访正文页:$url');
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
        log(sourceUrl: debugSource, msg: '︽未获取到书籍', state: -1);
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
      final json = await JsSourceEngine(
        bookSource,
        book: book,
      ).getBookInfo(book);
      _logJsResult('getBookInfo', json);
      _ensureActive();
      await _infoDebug(bookSource, book);
    } on StateError {
      rethrow;
    } catch (e, st) {
      // 对齐上游 `log(debugSource, it.stackTraceStr, state = -1)`：
      // 只有 message 无法定位到具体规则，堆栈是排查规则错误的关键。
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
    }
  }

  /// JS 书源目录调试：getChapters 原始返回值 + 解析结果
  static Future<void> _jsTocDebug(BookSource bookSource, Book book) async {
    logSimple('︾开始解析目录页');
    try {
      final json = await JsSourceEngine(
        bookSource,
        book: book,
      ).getChapters(book);
      _logJsResult('getChapters', json);
      _ensureActive();
      await _tocDebug(bookSource, book);
    } on StateError {
      rethrow;
    } catch (e, st) {
      // 对齐上游 `log(debugSource, it.stackTraceStr, state = -1)`：
      // 只有 message 无法定位到具体规则，堆栈是排查规则错误的关键。
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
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
    } catch (e, st) {
      // 对齐上游 `log(debugSource, it.stackTraceStr, state = -1)`：
      // 只有 message 无法定位到具体规则，堆栈是排查规则错误的关键。
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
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
        // 对齐原项目 Debug.kt:516 `log(debugSource, "︽未获取到书籍", state = -1)`
        //
        // 结束态必须是 -1/1000：调试面板只在收到这两个状态时关闭加载动画，
        // 用默认状态 1 收尾会让进度条一直转（"没有发现书籍"但一直加载）。
        log(sourceUrl: debugSource, msg: '︽未获取到书籍', state: -1);
      } else {
        logSimple('︽发现页解析完成');
        logSimple('≡找到 ${exploreBooks.length} 本书');

        // 如果有书籍，继续调试第一本的详情、目录、正文
        final firstBook = exploreBooks.first.toBook();
        await _infoDebug(bookSource, firstBook);
      }
    } on StateError {
      // 调试任务被取消，向上抛出
      rethrow;
    } catch (e, st) {
      // 对齐上游 `log(debugSource, it.stackTraceStr, state = -1)`：
      // 只有 message 无法定位到具体规则，堆栈是排查规则错误的关键。
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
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
        // 对齐原项目 Debug.kt:538：空结果即错误态，否则进度条不会停
        log(sourceUrl: debugSource, msg: '︽未获取到书籍', state: -1);
      } else {
        logSimple('︽搜索页解析完成');
        logSimple('≡找到 ${searchBooks.length} 本书');

        // 如果有书籍，继续调试第一本的详情、目录、正文
        final firstBook = searchBooks.first.toBook();
        await _infoDebug(bookSource, firstBook);
      }
    } on StateError {
      // 调试任务被取消，向上抛出
      rethrow;
    } catch (e, st) {
      // 对齐上游 `log(debugSource, it.stackTraceStr, state = -1)`：
      // 只有 message 无法定位到具体规则，堆栈是排查规则错误的关键。
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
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
        log(sourceUrl: debugSource, msg: '≡文件类书源跳过解析目录', state: 1000);
      }
    } on StateError {
      // 调试任务被取消，向上抛出
      rethrow;
    } catch (e, st) {
      // 对齐上游 `log(debugSource, it.stackTraceStr, state = -1)`：
      // 只有 message 无法定位到具体规则，堆栈是排查规则错误的关键。
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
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
        // 对齐原项目 Debug.kt:587：空目录是错误态（结束调试）
        log(sourceUrl: debugSource, msg: '≡没有正文章节', state: -1);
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
          log(sourceUrl: debugSource, msg: '≡没有正文章节', state: -1);
        } else {
          // 继续调试正文页
          final nextChapterUrl = toc.length > 1 ? toc[1].url : toc[0].url;
          await _contentDebug(bookSource, book, toc[0], nextChapterUrl);
        }
      }
    } on StateError {
      // 调试任务被取消，向上抛出
      rethrow;
    } catch (e, st) {
      // 对齐上游 `log(debugSource, it.stackTraceStr, state = -1)`：
      // 只有 message 无法定位到具体规则，堆栈是排查规则错误的关键。
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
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

      // 对齐原项目 Debug.kt:620 `log(debugSource, "︽正文页解析完成", state = 1000)`：
      // 1000 必须是整个调试的最后一条消息，调试面板据此关闭加载动画，
      // WebSocket 调试端点也据此关闭连接。
      log(sourceUrl: debugSource, msg: '︽调试完成', state: 1000);
    } on StateError {
      // 调试任务被取消，向上抛出
      rethrow;
    } catch (e, st) {
      // 对齐上游 `log(debugSource, it.stackTraceStr, state = -1)`：
      // 只有 message 无法定位到具体规则，堆栈是排查规则错误的关键。
      log(sourceUrl: debugSource, msg: '$e\n$st', state: -1);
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
      // 上游 `++` 目录调试只设 origin + tocUrl（bookUrl 为空），
      // 这里保持一致：不传 bookUrl 时不要用书源地址顶替。
      bookUrl: bookUrl ?? '',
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

/// 书源校验状态（对应上游 CheckSourceStatus）
enum CheckSourceStatus {
  passed,
  failed,
  uncheckable,
  notCompleted;

  /// 上游用大写枚举名写入数据库（PASSED/FAILED/...）；这里提供同样形态
  String get upperName => switch (this) {
    CheckSourceStatus.passed => 'PASSED',
    CheckSourceStatus.failed => 'FAILED',
    CheckSourceStatus.uncheckable => 'UNCHECKABLE',
    CheckSourceStatus.notCompleted => 'NOT_COMPLETED',
  };
}

/// 单个书源的校验结果（对应上游 CheckSourceResult）
class CheckSourceResult {
  const CheckSourceResult(this.status, [this.detail = '']);

  final CheckSourceStatus status;
  final String detail;
}

/// 一次校验会话的快照（对应上游 CheckSourceSnapshot）
class CheckSourceSnapshot {
  const CheckSourceSnapshot(this.messages, this.results);

  /// 书源 URL -> 进度/结果消息
  final Map<String, String> messages;

  /// 书源 URL -> 校验结果
  final Map<String, CheckSourceResult> results;
}
