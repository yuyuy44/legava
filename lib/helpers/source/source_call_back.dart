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
///   本端复用 `evalJS` 已注册的通用 `java` 对象（`java.open`/`ajax`/`get` 等），
///   并注入 `java.customButtonKey`;不含登录页专用的 `java.reLoginView` 一类 UI 桥。
library;

import 'dart:async';
import 'dart:convert';

import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/utils/json_utils.dart';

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

  /// 仅测试使用：清空去重表
  static void resetForTest() => _pendingCustomButtons.clear();

  /// 仅测试使用：当前挂起的自定义按钮请求数
  static int get pendingCountForTest => _pendingCustomButtons.length;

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
  /// 返回 `true` 表示 **书源已接管，调用方不要再执行默认动作**；
  /// `false`（含未启用回调、脚本报错、脚本返回假值）表示走默认动作。
  static Future<bool> callBackBtn({
    required String event,
    required BookSource? source,
    required Book book,
    BookChapter? chapter,
    int bookType = 0,
    String? result,
  }) async {
    if (!isEnabled(source)) return false;
    final jsStr = _callBackJs(source);
    if (jsStr == null || jsStr.isEmpty) return false;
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
    if (requestKey != null && !_pendingCustomButtons.add(requestKey)) {
      // 同一请求正在执行（上游还会检查已打开的半屏 WebView）
      return false;
    }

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
      return isTrue(value);
    } catch (e) {
      AppLog().put(
        '${activeSource.bookSourceName}\n书源执行回调事件$event出错\n$e',
        error: e,
      );
      return false;
    } finally {
      if (requestKey != null) _pendingCustomButtons.remove(requestKey);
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
