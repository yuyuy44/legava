/// 书源事件监听回调 - 对应上游 `model/SourceCallBack.kt`
///
/// 书源把 `eventListener` 设为 true 并在 `contentRule.callBackJs` 里写脚本后，
/// App 会在关键事件上执行该脚本，注入 `event` / `result` / `book` / `chapter`。
/// 点击类事件（`callBackBtn`）额外用返回值决定是否让书源接管：
/// 脚本返回真值 → 书源已处理，App 不执行默认动作；否则走默认动作。
///
/// 与上游的差异（Flutter 平台限制，已在注释里逐条标明）：
/// - 上游用 IO 协程 + withTimeout；本端 `BaseSource.evalJS` 是同步 API，
///   放在事件队列里执行，无法中断死循环脚本（QuickJS 运行时不跨 isolate 复用）。
/// - 上游 `callBackBtn` 注入带 Activity 的 `SourceLoginJsExtensions`；
///   本端复用 `evalJS` 已注册的通用 `java` 对象（`java.open`/`ajax`/`get`、
///   `java.reLoginView` 等都在），并注入 `java.customButtonKey`；缺的是
///   Activity 版 `showBrowser` 把 key 绑定到半屏 WebView 的那层，
///   本端改用 [currentCustomButtonKey] + [registerActiveCustomButton] 闭环。
library;

import 'dart:async';
import 'dart:convert';

import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/utils/json_utils.dart';

/// 点击类回调的三种结果（对应上游 `callBackBtn` 的 noCall 分支语义）
enum SourceCallBackOutcome {
  /// 脚本返回真值：书源已接管，App 不执行默认动作
  handled,

  /// 脚本返回假值 / 未启用回调：执行 App 默认动作（noCall）
  defaultAction,

  /// 重复请求、已有半屏 WebView 处理、或脚本异常：丢弃，两边都不执行
  discarded;

  /// 调用方是否需要跳过默认动作
  bool get skipsDefaultAction => this != SourceCallBackOutcome.defaultAction;
}

class SourceCallBack {
  const SourceCallBack._();

  // ==================== 点击事件（callBackBtn）====================
  static const String clickAuthor = 'clickAuthor';
  static const String longClickAuthor = 'longClickAuthor';
  static const String clickBookName = 'clickBookName';
  static const String longClickBookName = 'longClickBookName';
  static const String clickCustomButton = 'clickCustomButton';
  static const String longClickCustomButton = 'longClickCustomButton';
  static const String clickShareBook = 'clickShareBook';
  static const String clickClearCache = 'clickClearCache';
  static const String clickCopyBookUrl = 'clickCopyBookUrl';
  static const String clickCopyTocUrl = 'clickCopyTocUrl';
  static const String clickCopyPlayUrl = 'clickCopyPlayUrl';
  static const String clickBookLabel = 'clickBookLabel';
  static const String longClickBookLabel = 'longClickBookLabel';

  // ==================== 书籍生命周期（callBackBook）====================
  static const String addBookShelf = 'addBookShelf';
  static const String delBookShelf = 'delBookShelf';
  static const String saveRead = 'saveRead';
  static const String startRead = 'startRead';
  static const String endRead = 'endRead';

  // ==================== 书源级（callBackSource）====================
  static const String startShelfRefresh = 'startShelfRefresh';
  static const String endShelfRefresh = 'endShelfRefresh';

  /// 自定义按钮事件去重（对应上游 pendingCustomButtons）
  static final Set<String> _pendingCustomButtons = <String>{};

  /// 已打开、且能处理对应 browserKey 的半屏 WebView
  /// （对应上游 `BottomWebViewDialog.handlesCustomButton`）
  static final Set<String> _activeCustomButtons = <String>{};

  /// 当前正在执行的回调所带的 customButtonKey。
  ///
  /// 上游由 `SourceLoginJsExtensions.customButtonKey` 在 `showBrowser` 时绑到
  /// BottomWebViewDialog；本端 `java` 是通用对象，改由 UI 侧打开半屏
  /// WebView 时读取这个值传入，避免污染通用 java 桥。
  static String? currentCustomButtonKey;

  static void registerActiveCustomButton(String key) =>
      _activeCustomButtons.add(key);

  static void unregisterActiveCustomButton(String key) =>
      _activeCustomButtons.remove(key);

  static bool isCustomButtonHandled(String key) =>
      _activeCustomButtons.contains(key);

  /// 仅测试使用：清空去重表与活跃表
  static void resetForTest() {
    _pendingCustomButtons.clear();
    _activeCustomButtons.clear();
    currentCustomButtonKey = null;
  }

  /// 仅测试使用：当前挂起的自定义按钮请求数
  static int get pendingCountForTest => _pendingCustomButtons.length;

  /// 仅测试使用：当前活跃的半屏 WebView key 数
  static int get activeCountForTest => _activeCustomButtons.length;

  static bool _isCustomButtonEvent(String event) =>
      event == clickCustomButton || event == longClickCustomButton;

  /// 书源是否启用了回调（对应上游 `source.eventListener` + `callBackJs` 判空）
  static bool isEnabled(BookSource? source) =>
      source != null &&
      source.eventListener &&
      (source.ruleContent?.callBackJs ?? '').trim().isNotEmpty;

  static String? _callBackJs(BookSource? source) =>
      source?.ruleContent?.callBackJs?.trim();

  /// 构造注入到脚本作用域的变量
  ///
  /// 实体用 `toJson()` 后再转 camelCase，与上游 GSON 输出一致
  /// （书源脚本里读的是 `book.bookUrl`、`chapter.index` 这种字段名）。
  static String buildBindingsScript({
    required String event,
    String? result,
    Book? book,
    BookChapter? chapter,
    String? customButtonKey,
  }) {
    final buffer = StringBuffer()
      ..writeln('var event = ${jsonEncode(event)};')
      ..writeln('var result = ${result == null ? 'null' : jsonEncode(result)};')
      ..writeln('var book = ${_entityToJs(book)};')
      ..writeln('var chapter = ${_entityToJs(chapter)};');
    if (customButtonKey != null) {
      // 上游设在 java 对象上；本端通用 java 已在 evalJS 里注册，直接挂属性
      buffer.writeln(
        'if (typeof java !== "undefined") { '
        'java.customButtonKey = ${jsonEncode(customButtonKey)}; }',
      );
    }
    return buffer.toString();
  }

  static String _entityToJs(Object? entity) {
    if (entity == null) return 'null';
    try {
      final map = (entity as dynamic).toJson() as Map<String, dynamic>;
      return jsonEncode(JsonUtils.snakeToCamelKeys(map));
    } catch (_) {
      return 'null';
    }
  }

  /// 真值判断（对应上游 `String.isTrue()`）
  static bool isTrue(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value.toString().trim().toLowerCase();
    return text == 'true' ||
        text == '1' ||
        text == 'yes' ||
        text == 'ok' ||
        text == 'success';
  }

  /// 自定义按钮去重键（对应上游 CustomButtonRequest 序列化）
  static String customButtonKey({
    required BookSource source,
    required Book book,
    BookChapter? chapter,
    required int bookType,
    required String event,
  }) {
    return jsonEncode([
      source.getKey(),
      book.bookUrl,
      chapter?.index,
      bookType,
      event,
    ]);
  }

  /// 点击类事件回调
  ///
  /// 三态返回值严格对齐上游 `callBackBtn`：
  /// - [SourceCallBackOutcome.defaultAction]：脚本返回假值 → 执行默认动作（noCall）
  /// - [SourceCallBackOutcome.handled]：脚本返回真值 → 书源接管，跳过默认动作
  /// - [SourceCallBackOutcome.discarded]：未启用回调、重复请求、已有半屏
  ///   WebView 处理、或脚本异常 → **既不执行脚本也不执行默认动作**
  ///   （上游重复请求直接 `return`、异常只在 onFailure 记日志，都不调 noCall）
  static Future<SourceCallBackOutcome> callBackBtn({
    required String event,
    required BookSource? source,
    required Book book,
    BookChapter? chapter,
    int bookType = 0,
    String? result,
  }) async {
    // 未启用回调：上游这里会调用 noCall（走默认动作），不是丢弃
    if (!isEnabled(source)) return SourceCallBackOutcome.defaultAction;
    final jsStr = _callBackJs(source);
    if (jsStr == null || jsStr.isEmpty) {
      return SourceCallBackOutcome.defaultAction;
    }
    final activeSource = source!;

    final requestKey = _isCustomButtonEvent(event)
        ? customButtonKey(
            source: activeSource,
            book: book,
            chapter: chapter,
            bookType: bookType,
            event: event,
          )
        : null;
    if (requestKey != null) {
      // 上游 `if (!pendingCustomButtons.add(request)) return`
      if (!_pendingCustomButtons.add(requestKey)) {
        return SourceCallBackOutcome.discarded;
      }
      // 上游 `fragments.any { it is BottomWebViewDialog && handlesCustomButton(key) }`
      // 命中时同样丢弃，不执行脚本也不执行默认动作
      if (isCustomButtonHandled(requestKey)) {
        _pendingCustomButtons.remove(requestKey);
        return SourceCallBackOutcome.discarded;
      }
    }

    final previousKey = currentCustomButtonKey;
    if (requestKey != null) currentCustomButtonKey = requestKey;
    try {
      final bindings = buildBindingsScript(
        event: event,
        result: result,
        book: book,
        chapter: chapter,
        customButtonKey: requestKey,
      );
      // evalJS 是同步 API，放到事件队列避免在当前帧直接阻塞调用方
      final value = await Future<dynamic>.microtask(
        () => activeSource.evalJS(
          jsStr,
          bindingsConfig: (engine) => engine.evaluate(bindings),
        ),
      );
      return isTrue(value)
          ? SourceCallBackOutcome.handled
          : SourceCallBackOutcome.defaultAction;
    } catch (e) {
      AppLog().put(
        '${activeSource.bookSourceName}\n书源执行回调事件$event出错\n$e',
        error: e,
      );
      // 上游 onFailure 只记日志，不调 noCall
      return SourceCallBackOutcome.discarded;
    } finally {
      if (requestKey != null) {
        _pendingCustomButtons.remove(requestKey);
        currentCustomButtonKey = previousKey;
      }
    }
  }

  /// 书籍生命周期事件（对应上游 callBackBook，fire-and-forget）
  static void callBackBook({
    required String event,
    required BookSource? source,
    required Book? book,
    BookChapter? chapter,
    String? result,
  }) {
    unawaited(
      Future<void>.microtask(
        () => _callBackBookInternal(
          event: event,
          source: source,
          book: book,
          chapter: chapter,
          result: result,
        ),
      ),
    );
  }

  /// 批量（对应上游 callBackBooks）
  static void callBackBooks(
    String event,
    List<({BookSource? source, Book book})> books,
  ) {
    for (final entry in books) {
      callBackBook(event: event, source: entry.source, book: entry.book);
    }
  }

  static Future<void> _callBackBookInternal({
    required String event,
    required BookSource? source,
    required Book? book,
    BookChapter? chapter,
    String? result,
  }) async {
    if (!isEnabled(source) || book == null) return;
    final activeSource = source!;
    final jsStr = _callBackJs(activeSource);
    if (jsStr == null || jsStr.isEmpty) return;
    final bindings = buildBindingsScript(
      event: event,
      result: result,
      book: book,
      chapter: chapter,
    );
    try {
      activeSource.evalJS(
        jsStr,
        bindingsConfig: (engine) => engine.evaluate(bindings),
      );
    } catch (e) {
      AppLog().put(
        '${activeSource.bookSourceName}\n书源执行回调事件$event出错\n$e',
        error: e,
      );
    }
  }

  /// 书架刷新开始/结束时通知所有启用回调的书源
  ///
  /// 对应上游 `MainViewModel.kt:221-230 / :338`：对每个参与刷新的、
  /// `eventListener=true` 的书源调一次 `callBackSource`。上游用
  /// putIfAbsent 去重，本端由调用方保证一轮刷新只调用一次本方法。
  static Future<void> notifyShelfRefresh(String event) async {
    try {
      final sources = await appDb.bookSourceDao.all;
      for (final source in sources) {
        if (!isEnabled(source)) continue;
        await callBackSource(event, source);
      }
    } catch (e) {
      AppLog().put('书源执行回调事件$event出错\n$e', error: e);
    }
  }

  /// 书源级事件（对应上游 callBackSource）
  ///
  /// 上游这里**不检查** `eventListener`，只要 `callBackJs` 非空就执行，
  /// 且 book/chapter/result 都注入 null。照搬该语义。
  static Future<void> callBackSource(String event, BookSource source) async {
    final jsStr = _callBackJs(source);
    if (jsStr == null || jsStr.isEmpty) return;
    final bindings = buildBindingsScript(event: event);
    try {
      await Future<dynamic>.microtask(
        () => source.evalJS(
          jsStr,
          bindingsConfig: (engine) => engine.evaluate(bindings),
        ),
      );
    } catch (e) {
      AppLog().put(
        '${source.bookSourceName}\n书源执行回调事件$event出错\n$e',
        error: e,
      );
    }
  }
}
