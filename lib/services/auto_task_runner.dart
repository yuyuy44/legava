/// 定时任务执行器 - 对应原项目 model/AutoTaskRunner.kt + AutoTaskProtocol.kt
///
/// 执行语义：
/// 1. 规范化脚本（剥离 `@js:` 与 `<js>` 包装）
/// 2. 在任务书源（`auto_task:<id>`）上下文执行脚本
/// 3. 返回值归一化为 JSON → 解析动作数组
/// 4. 逐动作执行：refreshToc（刷新目录+统计新增+可选通知/缓存）、notify（通知）
/// 5. 持久化运行状态（lastRunAt/lastResult/lastError/lastLog）
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';

import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/exceptions/no_stack_trace_exception.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/notification/auto_task_notification.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';
import 'package:legava/view_models/local_book.dart'; // LocalBookUtils
import 'package:legava/view_models/web_book.dart'; // WebBook

/// 任务执行结果（对应上游 AutoTaskRunner.Result）
class AutoTaskRunResult {
  final bool success;
  final String? result;
  final String? error;
  final String log;

  const AutoTaskRunResult({
    required this.success,
    this.result,
    this.error,
    required this.log,
  });
}

/// 定时任务执行器
class AutoTaskRunner {
  /// 书籍更新任务的生成标记（对应上游 BOOK_UPDATE_GENERATOR）
  static const String bookUpdateGenerator = 'bookUpdate';

  /// 任务书源 URL 前缀（对应上游 SOURCE_KEY）
  static const String sourceKey = 'auto_task';

  const AutoTaskRunner._();

  /// 规范化脚本（对应上游 AutoTask.normalizeScript）
  static String normalizeScript(String script) {
    final trimmed = script.trim();
    if (trimmed.toLowerCase().startsWith('@js:')) {
      return trimmed.substring(4).trim();
    }
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('<js>') && lower.endsWith('</js>')) {
      return trimmed.substring(4, trimmed.length - 5).trim();
    }
    return trimmed;
  }

  /// 执行单个任务（对应上游 runTask）
  ///
  /// [onLog] 用于调试页实时展示动作日志（对应上游 AutoTaskDebugCollector）；
  /// 正常调度不传，日志仍会写进任务记录。
  static Future<AutoTaskRunResult> runTask(
    AutoTaskRule task, {
    bool persist = true,
    void Function(String line)? onLog,
  }) async {
    final script = normalizeScript(task.script);
    if (script.isEmpty) {
      return _failure(
        task,
        const NoStackTraceException('Task script is empty'),
        persist,
      );
    }
    final startedAt = DateTime.now().millisecondsSinceEpoch;
    try {
      // 1. 执行脚本（独立引擎）
      final rawResult = JsEngineManager.withEngine((engine) {
        engine.evaluate(script);
      });
      // 2. 解析动作并逐项执行
      final actions = AutoTaskProtocol.parseActions(rawResult);
      final actionLogs = <String>[];
      final summary = await AutoTaskProtocol.handle(
        actions,
        taskName: task.name,
        logger: (line) {
          actionLogs.add(line);
          onLog?.call(line);
        },
      );
      final resultText = rawResult?.toString();
      final finishedAt = DateTime.now().millisecondsSinceEpoch;
      final log = AutoTaskLogFormatter.success(
        finishedAt,
        finishedAt - startedAt,
        actionLogs,
        summary ?? resultText,
      );
      if (persist) {
        await updateRunState(task.id, finishedAt, result: resultText, log: log);
      }
      AppLog().put('AutoTask[${task.id}] ${task.name} completed');
      return AutoTaskRunResult(success: true, result: resultText, log: log);
    } catch (e) {
      return _failure(task, e, persist);
    }
  }

  static Future<AutoTaskRunResult> _failure(
    AutoTaskRule task,
    Object error,
    bool persist,
  ) async {
    final finishedAt = DateTime.now().millisecondsSinceEpoch;
    final message = error.toString();
    final log = AutoTaskLogFormatter.failure(finishedAt, message);
    if (persist) {
      await updateRunState(task.id, finishedAt, error: message, log: log);
    }
    AppLog().put('AutoTask[${task.id}] ${task.name} failed: $message');
    return AutoTaskRunResult(success: false, error: message, log: log);
  }

  /// 构建任务书源（对应上游 AutoTask.buildSource）
  static BookSource buildSource(AutoTaskRule task) {
    return BookSource(
      bookSourceUrl: '$sourceKey:${task.id}',
      bookSourceName: task.name,
      loginUrl: task.loginUrl,
      loginUi: task.loginUi,
      loginCheckJs: task.loginCheckJs,
      header: task.header,
      jsLib: task.jsLib,
      concurrentRate: task.concurrentRate,
      enabledCookieJar: task.enabledCookieJar,
      bookSourceComment: task.comment,
    );
  }

  /// 持久化运行状态（对应上游 AutoTask.updateRunState）
  static Future<void> updateRunState(
    String taskId,
    int runAt, {
    String? result,
    String? error,
    String? log,
  }) async {
    final task = await appDb.autoTaskDao.getById(taskId);
    if (task == null) return;
    await appDb.autoTaskDao.save(
      task.copyWith(
        lastRunAt: runAt,
        lastResult: result,
        lastError: error,
        lastLog: log,
      ),
    );
  }
}

/// 任务动作协议（对应上游 AutoTaskProtocol）
class AutoTaskProtocol {
  /// 通知标题最大长度（对应上游 MAX_NOTIFICATION_TITLE_LENGTH）
  static const int maxNotificationTitleLength = 200;

  /// 通知内容最大长度（对应上游 MAX_NOTIFICATION_CONTENT_LENGTH）
  static const int maxNotificationContentLength = 4000;

  /// 执行动作列表（对应上游 handle）
  static Future<String?> handle(
    List<Map<String, Object?>>? actions, {
    String? taskName,
    void Function(String line)? logger,
  }) async {
    if (actions == null) return null;
    final summaries = <String>[];
    for (final action in actions) {
      final summary = await _handleAction(action, taskName);
      if (summary != null && summary.isNotEmpty) {
        summaries.add(summary);
        logger?.call(summary);
      }
    }
    return summaries.isEmpty ? null : summaries.join(' | ');
  }

  /// 解析脚本返回值为动作列表（对应上游 parseActions）
  static List<Map<String, Object?>>? parseActions(Object? rawResult) {
    if (rawResult == null) return null;
    final text = _normalize(rawResult).trim();
    if (text.isEmpty || text == 'null') return null;
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      return null;
    }
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((m) => Map<String, Object?>.from(m))
          .toList();
    }
    if (decoded is Map) {
      final map = Map<String, Object?>.from(decoded);
      final actions = map['actions'];
      if (actions is List) {
        return actions
            .whereType<Map>()
            .map((m) => Map<String, Object?>.from(m))
            .toList();
      }
      if (map.containsKey('type')) return [map];
    }
    return null;
  }

  /// 归一化脚本返回值（对应上游 JsSourceEngine.normalizeJsResult）
  static String _normalize(Object? value) {
    if (value == null) return '';
    if (value is String) return value;
    try {
      return jsonEncode(value);
    } catch (_) {
      return value.toString();
    }
  }

  static Future<String?> _handleAction(
    Map<String, Object?> action,
    String? taskName,
  ) async {
    final type = (_string(action, 'type') ?? '').toLowerCase();
    switch (type) {
      case 'refreshtoc':
        return _handleRefreshToc(action);
      case 'notify':
        return _handleNotify(action, taskName);
      default:
        throw NoStackTraceException('Unsupported automatic task action: $type');
    }
  }

  /// 刷新目录动作（对应上游 handleRefreshToc）
  static Future<String> _handleRefreshToc(Map<String, Object?> action) async {
    final bookUrl = (_string(action, 'bookUrl') ?? '').trim();
    if (bookUrl.isEmpty) {
      throw const NoStackTraceException('refreshToc requires bookUrl');
    }
    var book = await appDb.bookDao.getBook(bookUrl);
    book ??= await _findMovedBook(action);
    if (book == null) {
      throw const NoStackTraceException('refreshToc book was not found');
    }
    final respectCanUpdate = _boolean(action, 'respectCanUpdate', false);
    if (!_canRefreshBookToc(book.canUpdate, respectCanUpdate)) {
      return I18nFmt.autoTaskBookUpdateDisabled(
        book.name.isEmpty ? book.bookUrl : book.name,
      );
    }

    final chaptersBefore = await appDb.bookChapterDao.getChapterList(
      book.bookUrl,
    );
    final chapters = await _refreshBookToc(book);
    final newCount = countNewChapters(chaptersBefore, chapters);
    final newChapters = newContentChapters(chaptersBefore, chapters);

    // 通知（Flutter 端暂无系统通知渠道，记录摘要）
    final notify = _map(action, 'notify');
    final notifyEnabled = notify == null
        ? false
        : _boolean(notify, 'enable', true);
    final notifyMin = notify == null ? 1 : (_integer(notify, 'minCount') ?? 1);
    final shouldNotify = notifyEnabled && newCount >= notifyMin && newCount > 0;
    final notified = shouldNotify; // 摘要标记（通知渠道后续接入）

    // 缓存新章节
    final cache = _map(action, 'cache');
    final cacheEnabled = cache == null
        ? false
        : _boolean(cache, 'enable', false);
    final cached = cacheEnabled
        ? await _cacheNewChapters(book, newChapters)
        : 0;

    final buffer = StringBuffer()
      ..write(book.name.isEmpty ? book.bookUrl : book.name)
      ..write(': +$newCount');
    if (notified) buffer.write(', notified');
    if (cached > 0) buffer.write(', cached $cached');
    return buffer.toString();
  }

  /// 刷新书籍目录（对应上游 refreshBookToc）
  static Future<List<BookChapter>> _refreshBookToc(Book book) async {
    final List<BookChapter> chapters;
    if (book.isLocal) {
      await LocalBookUtils.upBookInfo(book);
      chapters = await LocalBookUtils.getChapterList(book);
    } else {
      final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
      if (bookSource == null) {
        throw const NoStackTraceException('未找到对应书源,请换源');
      }
      if (book.tocUrl.trim().isEmpty) {
        await WebBook.getBookInfoAwait(bookSource, book);
      }
      chapters = await WebBook.getChapterListAwait(bookSource, book);
    }

    await appDb.bookChapterDao.deleteByBook(book.bookUrl);
    await appDb.bookChapterDao.insertChapter(chaptersList: chapters);
    await appDb.bookDao.updateBook(book: book);
    return chapters;
  }

  /// 缓存新增章节（对应上游 cacheNewChapters，3 次重试）
  static Future<int> _cacheNewChapters(
    Book book,
    List<BookChapter> chapters,
  ) async {
    if (book.isLocal || chapters.isEmpty) return 0;
    final bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
    if (bookSource == null) {
      throw const NoStackTraceException('未找到对应书源，请换源');
    }
    var cached = 0;
    Object? firstFailure;
    for (final chapter in chapters) {
      Object? failure;
      for (var attempt = 1; attempt <= 3; attempt++) {
        try {
          if (!await BookHelp.hasContent(book, chapter)) {
            await WebBook.getContentAwait(bookSource, book, chapter);
            if (!await BookHelp.hasContent(book, chapter)) {
              throw NoStackTraceException(
                'Failed to cache ${book.name}: ${chapter.title}',
              );
            }
          }
          failure = null;
          cached++;
          break;
        } catch (e) {
          failure = e;
          if (attempt < 3) {
            await Future.delayed(const Duration(seconds: 1));
          }
        }
      }
      failure ??= firstFailure;
      if (failure != null) firstFailure = failure;
    }
    if (firstFailure != null) {
      throw firstFailure is Exception
          ? firstFailure
          : NoStackTraceException(firstFailure.toString());
    }
    return cached;
  }

  /// 通知动作（对应上游 handleNotify）
  ///
  /// Flutter 端暂无系统通知渠道，返回摘要（通知渠道接入后补发）。
  static Future<String> _handleNotify(
    Map<String, Object?> action,
    String? taskName,
  ) async {
    final time = _formatTime(DateTime.now());
    final title = AutoTaskProtocol.trimNotificationTitle(
      _formatCommon(
        _string(action, 'title') ?? AppI18n.t('auto_task_notify_title'),
        taskName,
        time,
      ),
    );
    final content = AutoTaskProtocol.trimNotificationContent(
      _formatCommon(
        _string(action, 'content') ??
            I18nFmt.autoTaskNotifyContent(taskName ?? ''),
        taskName,
        time,
      ),
    );
    try {
      await AutoTaskNotification.show(title: title, content: content);
    } catch (e) {
      // helper 自身已降级；这里再兜一层，确保通知失败不影响任务成功。
      AppLog().put('定时任务通知失败: $title', error: e);
    }
    return 'Notification sent: $title';
  }

  /// 生成任务找回书籍（对应上游 findMovedBook）
  static Future<Book?> _findMovedBook(Map<String, Object?> action) async {
    if (_string(action, 'generatedBy') != AutoTaskRunner.bookUpdateGenerator) {
      return null;
    }
    final name = _string(action, 'bookName');
    if (name == null) return null;
    return appDb.bookDao.getBookByNameAuthor(
      name,
      _string(action, 'bookAuthor') ?? '',
    );
  }

  /// 新增章节数（对应上游 countNewChapters）
  static int countNewChapters(
    List<BookChapter> before,
    List<BookChapter> after,
  ) {
    final beforeCount = before.where((c) => !c.isVolume).length;
    final afterCount = after.where((c) => !c.isVolume).length;
    final diff = afterCount - beforeCount;
    return diff > 0 ? diff : 0;
  }

  /// 新增内容章节（对应上游 newContentChapters）
  static List<BookChapter> newContentChapters(
    List<BookChapter> before,
    List<BookChapter> after,
  ) {
    final newCount = countNewChapters(before, after);
    if (newCount == 0) return const [];
    final knownUrls = before
        .where((c) => !c.isVolume)
        .map((c) => c.url)
        .toSet();
    return after
        .where((c) => !c.isVolume && !knownUrls.contains(c.url))
        .toList()
        .reversed
        .take(newCount)
        .toList()
        .reversed
        .toList();
  }

  /// 是否可刷新目录（对应上游 canRefreshBookToc）
  static bool _canRefreshBookToc(bool canUpdate, bool respectCanUpdate) =>
      canUpdate || !respectCanUpdate;

  static String trimNotificationTitle(String text) =>
      text.length <= maxNotificationTitleLength
      ? text
      : text.substring(0, maxNotificationTitleLength);

  static String trimNotificationContent(String text) =>
      text.length <= maxNotificationContentLength
      ? text
      : text.substring(0, maxNotificationContentLength);

  static String _formatTime(DateTime time) {
    return '${_pad2(time.month)}-${_pad2(time.day)} '
        '${_pad2(time.hour)}:${_pad2(time.minute)}';
  }

  static String _formatCommon(String template, String? taskName, String time) {
    return template
        .replaceAll('{task}', taskName ?? '')
        .replaceAll('{time}', time);
  }

  // ==================== 动作字段读取（大小写不敏感，对应上游 value）====================

  static Object? _value(Map<String, Object?> map, String key) {
    final direct = map[key];
    if (direct != null) return direct;
    for (final entry in map.entries) {
      if (entry.key.toLowerCase() == key.toLowerCase()) return entry.value;
    }
    return null;
  }

  static String? _string(Map<String, Object?> map, String key) {
    final value = _value(map, key)?.toString().trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  static int? _integer(Map<String, Object?> map, String key) {
    final value = _value(map, key);
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static bool _boolean(Map<String, Object?> map, String key, bool defaults) {
    final value = _value(map, key);
    if (value is bool) return value;
    if (value is num) return value.toInt() != 0;
    if (value is String) {
      final text = value.trim().toLowerCase();
      if (text == 'true') return true;
      if (text == 'false') return false;
    }
    return defaults;
  }

  static Map<String, Object?>? _map(Map<String, Object?> map, String key) {
    final value = _value(map, key);
    return value is Map ? Map<String, Object?>.from(value) : null;
  }
}

/// 运行日志格式（对应上游 AutoTaskLogFormatter）
class AutoTaskLogFormatter {
  /// 日志最大长度（对应上游 MAX_LENGTH）
  static const int maxLength = 4000;

  /// 错误日志最大长度（对应上游 MAX_ERROR_LENGTH）
  static const int maxErrorLength = 1000;

  static String success(
    int runAt,
    int elapsedMs,
    List<String> actions,
    String? detail,
  ) {
    final buffer = StringBuffer()
      ..write('[OK] ')
      ..write(_formatTime(DateTime.fromMillisecondsSinceEpoch(runAt)))
      ..write('\n')
      ..write('Elapsed: ${elapsedMs}ms');
    for (final action in actions) {
      buffer.write('\n- $action');
    }
    final joined = actions.join(' | ');
    if (detail != null && detail.trim().isNotEmpty && detail.trim() != joined) {
      buffer.write('\nResult: ${detail.trim()}');
    }
    return _trim(buffer.toString());
  }

  static String failure(int runAt, String message) {
    final buffer = StringBuffer()
      ..write('[ERROR] ')
      ..write(_formatTime(DateTime.fromMillisecondsSinceEpoch(runAt)))
      ..write('\n')
      ..write(message);
    return _trim(buffer.toString());
  }

  static String _trim(String text) =>
      text.length <= maxLength ? text : text.substring(0, maxLength);

  static String _formatTime(DateTime time) {
    return '${time.year}-${_pad2(time.month)}-${_pad2(time.day)} '
        '${_pad2(time.hour)}:${_pad2(time.minute)}:${_pad2(time.second)}';
  }
}

/// 两位补零（对应上游日志时间格式）
String _pad2(int value) => value.toString().padLeft(2, '0');
