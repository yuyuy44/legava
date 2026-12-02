/// MCP 工具服务器（JSON-RPC 2.0 子集） - 对应原项目 web/mcp/McpToolServer.kt
///
/// legava 无 MCP SDK 依赖，这里实现协议最小可用集：
/// - `initialize` / `ping` / `notifications/*`
/// - `tools/list` / `tools/call`
/// - `resources/list` / `resources/read`（帮助文档）
///
/// S3-1 工具集（对应上游首批）：
/// save_source / list_sources / get_source / delete_sources / eval_js /
/// get_cookies / set_cookie / clear_cookies
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/book_source_part.dart';
import 'package:legava/data/entities/cookie.dart'; // Cookie
import 'package:legava/exceptions/no_stack_trace_exception.dart';
import 'package:legava/helpers/config/app_config.dart'; // AppConfig.recordHttpLog
import 'package:legava/helpers/http/http_log_store.dart'; // HttpLogStore
import 'package:legava/models/debug.dart'; // Debug

import 'mcp_sse.dart'; // SSE 会话广播

import 'package:legava/models/js_source/js_source_config.dart';
import 'package:legava/models/js_source/js_source_upsert.dart';
import 'package:legava/services/check_source_service.dart'; // CheckSourceService
import 'package:legava/utils/js_engine/js_engine_manager.dart';
import 'package:legava/utils/network_utils.dart'; // NetworkUtils

/// MCP 协议版本（对应上游 server 声明的协议版本）
const String mcpProtocolVersion = '2024-11-05';

/// MCP 服务器信息
const Map<String, Object?> mcpServerInfo = {
  'name': 'legava',
  'version': '1.0.0',
};

/// MCP 工具服务器
class McpToolServer {
  const McpToolServer._();

  /// 对应上游 `debugMutex`：MCP 调试/校验是进程级独占通道。
  ///
  /// Dart 没有 Kotlin 的 tryLock，这里用一个布尔量实现同样的「抢占失败即报错」，
  /// 防止两个 MCP 校验同时申请 Debug 会话、互相覆盖快照。
  static bool _debugMutexHeld = false;

  /// tools/call 的 requestId → 正在运行的校验会话。
  ///
  /// 用于 `notifications/cancelled` 精确定位；只登记 MCP 自己申请的会话，
  /// 不会误停 UI 发起的校验。
  static final Map<Object?, int> _activeChecks = <Object?, int>{};

  static bool _tryAcquireDebugMutex() {
    if (_debugMutexHeld) return false;
    _debugMutexHeld = true;
    return true;
  }

  static void _releaseDebugMutex() => _debugMutexHeld = false;

  /// 取消 MCP 校验：只停止本工具登记、且仍是当前会话的校验。
  static void _cancelCheck(Object? requestId) {
    final session = _activeChecks.remove(requestId);
    if (session == null) return;
    final service = CheckSourceService();
    if (Debug.currentCheckSession() == session) {
      if (service.isRunning) {
        // CheckSourceService.stop() 没有 sessionId 参数（本端是单例服务），
        // 先确认当前会话仍是本工具申请的，再停止，避免误停 UI 的校验。
        service.stop();
      } else {
        Debug.finishChecking(session);
      }
    }
  }

  /// 处理 JSON-RPC 请求，返回响应 Map（通知返回 null）
  ///
  /// [id] 为请求 id（null 表示通知）；[method] 方法名；[params] 参数。
  static Future<Map<String, Object?>?> handleRequest({
    Object? id,
    required String method,
    Map<String, Object?>? params,
  }) async {
    // 通知（无 id）：不响应
    final isNotification = id == null;
    switch (method) {
      case 'initialize':
        return _result(id, {
          'protocolVersion': mcpProtocolVersion,
          'capabilities': {
            'tools': {'listChanged': false},
            'resources': {},
            'logging': <String, Object?>{},
          },
          'serverInfo': mcpServerInfo,
        });
      case 'ping':
        return _result(id, <String, Object?>{});
      case 'tools/list':
        return _result(id, {'tools': toolDefinitions});
      case 'tools/call':
        final name = params?['name'] as String?;
        final arguments = (params?['arguments'] as Map?)
            ?.cast<String, Object?>();
        // 进度令牌（对应上游 request.meta?.progressToken）：
        // legava 为单次 HTTP 响应（无 SSE 流），进度在结果末尾汇总呈现。
        final progressToken = (params?['_meta'] as Map?)?['progressToken'];
        final progress = progressToken == null
            ? null
            : McpProgress(progressToken);
        try {
          var text = await callTool(
            name ?? '',
            arguments ?? const {},
            progress: progress,
            // 供 notifications/cancelled 按 requestId 定位并停止校验会话。
            requestId: id,
          );
          final summary = progress?.summary;
          if (summary != null) text = '$text\n\n$summary';
          return _result(id, {
            'content': [
              {'type': 'text', 'text': text},
            ],
            'isError': false,
          });
        } catch (e) {
          return _result(id, {
            'content': [
              {'type': 'text', 'text': e.toString()},
            ],
            'isError': true,
          });
        }
      case 'resources/list':
        return _result(id, {'resources': resourceList()});
      case 'resources/read':
        final uri = params?['uri'] as String? ?? '';
        try {
          return _result(id, await readResource(uri));
        } catch (e) {
          return _error(id, -32002, e.toString());
        }
      case 'notifications/initialized':
        return null;
      case 'notifications/cancelled':
        // 标准 MCP 取消通知：{"method":"notifications/cancelled",
        // "params":{"requestId": <tools/call 的 id>}}。Dart 端没有协程取消，
        // 这里按 requestId 找到 MCP 校验会话并主动 stop。
        _cancelCheck(params?['requestId']);
        return null;
      default:
        // 通用通知（notifications/*）：无响应体（对应上游 202 Accepted）
        if (isNotification || method.startsWith('notifications/')) return null;
        return _error(id, -32601, 'Method not found: $method');
    }
  }

  // ==================== 工具定义（对应上游 registerTools）====================

  /// 工具定义列表（tools/list 用）
  static List<Map<String, Object?>> get toolDefinitions => [
    {
      'name': 'save_source',
      'description':
          '保存单个书源。纯 JavaScript 单文件源传脚本原文；声明式源传 BookSource JSON。'
          'format 可省略，缺省时按内容自动识别（js|json）。',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'source': {
            'type': 'string',
            'description': 'JS 脚本原文或 BookSource JSON 对象',
          },
          'format': {
            'type': 'string',
            'enum': ['json', 'js'],
            'description': 'js|json；缺省时自动识别',
          },
        },
        // 对齐上游：只有 source 必填，format 是可选提示。
        'required': ['source'],
      },
    },
    {
      'name': 'list_sources',
      'description': '列出书源摘要，可按名称或 URL 子串过滤（大小写不敏感）。',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'search': {
            'type': 'string',
            'description': '名称或 URL 子串，大小写不敏感；上游标准参数',
          },
          // 本端兼容旧客户端；新客户端请用 search。
          'keyword': {'type': 'string', 'description': 'search 的旧别名（兼容本端旧客户端）'},
          // 以下两项是本端增强，上游 schema 没有，不与上游语义冲突。
          'group': {'type': 'string', 'description': '本端增强：按分组过滤'},
          'limit': {'type': 'number', 'description': '本端增强：限制返回条数，默认 100'},
        },
      },
    },
    {
      'name': 'debug_source',
      'description':
          '运行应用内书源调试并返回逐步日志。'
          'key 可为关键词、绝对 URL、::URL、++URL 或 --URL。',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'url': {'type': 'string'},
          'key': {'type': 'string'},
          'timeoutSec': {
            'type': 'integer',
            'description': '超时秒数，默认 120，范围 10..600',
          },
        },
        'required': ['url', 'key'],
      },
    },
    {
      'name': 'check_source',
      'description':
          '按应用当前校验配置批量校验书源（单批最多 50 个），'
          '结果独立持久化；按本端增强会把失效分组写回书源，便于手动筛选。',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'urls': {
            'type': 'array',
            'items': {'type': 'string'},
            'description': 'bookSourceUrl 列表，单批最多 50 个',
          },
        },
        'required': ['urls'],
      },
    },
    {
      'name': 'get_source',
      'description': '按 URL 获取书源完整 JSON',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'url': {'type': 'string'},
        },
        'required': ['url'],
      },
    },
    {
      'name': 'delete_sources',
      'description': '按 URL 批量删除书源',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'urls': {
            'type': 'array',
            'items': {'type': 'string'},
          },
        },
        'required': ['urls'],
      },
    },
    {
      'name': 'eval_js',
      'description': '在应用内书源环境执行 JavaScript（source 可选，提供书源上下文）',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'script': {'type': 'string'},
          'source_url': {'type': 'string'},
        },
        'required': ['script'],
      },
    },
    {
      'name': 'get_cookies',
      'description': '非破坏性读取 Cookie（合并 URL 与主域条目）',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'url': {'type': 'string'},
        },
        'required': ['url'],
      },
    },
    {
      'name': 'set_cookie',
      'description': '写入 Cookie（持久层合并，不清空同域既有条目）',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'url': {'type': 'string'},
          'cookie': {'type': 'string'},
        },
        'required': ['url', 'cookie'],
      },
    },
    {
      'name': 'clear_cookies',
      'description': '清除 Cookie（全部或指定 URL）',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'url': {'type': 'string'},
        },
      },
    },
    {
      'name': 'get_http_logs',
      'description': '读取最近 HTTP 日志摘要列表（含录制开关状态）',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'limit': {'type': 'integer', 'description': '返回条数，默认 50，范围 1..50'},
        },
      },
    },
    {
      'name': 'get_http_log',
      'description': '按 ID 读取单条 HTTP 日志详情（请求/响应完整内容）',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'id': {'type': 'integer'},
        },
        'required': ['id'],
      },
    },
    {
      'name': 'set_http_log_recording',
      'description': '开关 HTTP 日志录制（持久化到应用配置）',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'enabled': {'type': 'boolean'},
        },
        'required': ['enabled'],
      },
    },
  ];

  // ==================== 工具实现 ====================

  /// 调用工具，返回文本结果（对应上游 addTool 的各个 handler）
  static Future<String> callTool(
    String name,
    Map<String, Object?> args, {
    McpProgress? progress,
    Object? requestId,
  }) async {
    switch (name) {
      case 'save_source':
        return _saveSource(args);
      case 'list_sources':
        return _listSources(args);
      case 'get_source':
        return _getSource(args);
      case 'delete_sources':
        return _deleteSources(args);
      case 'debug_source':
        return _debugSource(args, progress);
      case 'check_source':
        return _checkSource(args, progress, requestId: requestId);
      case 'eval_js':
        return _evalJs(args);
      case 'get_cookies':
        return _getCookies(args);
      case 'set_cookie':
        return _setCookie(args);
      case 'clear_cookies':
        return _clearCookies(args);
      case 'get_http_logs':
        return _getHttpLogs(args);
      case 'get_http_log':
        return _getHttpLog(args);
      case 'set_http_log_recording':
        return _setHttpLogRecording(args);
      default:
        throw NoStackTraceException('Unknown tool: $name');
    }
  }

  // ==================== HTTP 日志工具（对应上游 HttpLogController）====================

  /// get_http_logs（对应上游 getLogs）
  static String _getHttpLogs(Map<String, Object?> args) {
    final limit = (args['limit'] as num?)?.toInt() ?? HttpLogStore.maxRecords;
    final records = HttpLogStore.latest(limit);
    return jsonEncode({
      'recording': AppConfig.instance.recordHttpLog,
      'logs': records.map((r) => r.toSummaryJson()).toList(),
    });
  }

  /// get_http_log（对应上游 getLog）
  static String _getHttpLog(Map<String, Object?> args) {
    final id = (args['id'] as num?)?.toInt();
    if (id == null) throw const NoStackTraceException('参数 id 不能为空');
    final record = HttpLogStore.get(id);
    if (record == null) {
      throw NoStackTraceException('未找到 HTTP 记录 #$id');
    }
    return jsonEncode({
      'id': record.id,
      'time': record.time,
      'method': record.method,
      'url': record.url,
      'statusCode': record.statusCode,
      'duration': record.duration,
      'requestHeaders': record.requestHeaders,
      'requestBody': record.requestBody,
      'responseHeaders': record.responseHeaders,
      'responseBody': record.responseBody,
      'error': record.error,
      'detail': record.detail,
    });
  }

  /// set_http_log_recording（对应上游 setRecording）
  static String _setHttpLogRecording(Map<String, Object?> args) {
    final enabled = args['enabled'] as bool?;
    if (enabled == null) {
      throw const NoStackTraceException('参数 enabled 不能为空');
    }
    AppConfig.instance.recordHttpLog = enabled;
    return jsonEncode({'recording': enabled});
  }

  // ==================== 格式辅助（对应上游 McpFormat）====================

  /// 工具结果最大字符数（对应上游 McpFormat 截断上限）
  static const int maxToolResultChars = 30000;

  /// 自动识别格式（对应上游 McpFormat.detectFormat：JSON 以 { 开头）
  static String detectFormat(String source) =>
      source.trimLeft().startsWith('{') ? 'json' : 'js';

  /// 截断（对应上游 McpFormat.truncate）
  static String truncate(String text, [int max = maxToolResultChars]) =>
      text.length <= max ? text : text.substring(0, max);

  /// save_source（对应上游 save_source 工具）
  static Future<String> _saveSource(Map<String, Object?> args) async {
    final text = (args['source'] as String?) ?? '';
    if (text.trim().isEmpty) {
      throw const NoStackTraceException('参数 source 不能为空');
    }
    final format =
        (args['format'] as String?)?.trim().toLowerCase() ?? detectFormat(text);
    if (format != 'js' && format != 'json') {
      throw const NoStackTraceException('参数 format 必须为 js 或 json');
    }
    if (format == 'js') {
      // JS 单文件书源：载荷校验 + 保存链路
      final issue = JsSourceUpsert.validatePayload(text);
      if (issue == PayloadIssue.empty) {
        throw const NoStackTraceException('数据不能为空');
      }
      if (issue == PayloadIssue.tooLarge) {
        throw const NoStackTraceException('JS源脚本不能超过 1 MiB');
      }
      final source = await JsSourceUpsert.save(text);
      return '已保存：${source.bookSourceName}\nbookSourceUrl: ${source.bookSourceUrl}';
    }
    // 声明式 JSON
    if (text.length > JsSourceConfig.maxSourceBytes) {
      throw const NoStackTraceException('书源 JSON 不能超过 1 MiB');
    }
    final trimmed = text.replaceFirst(RegExp(r'^\s+'), '');
    BookSource source;
    try {
      source = BookSource.fromJson(
        (jsonDecode(trimmed) as Map).cast<String, dynamic>(),
      );
    } catch (_) {
      throw const NoStackTraceException('书源 JSON 解析失败');
    }
    if (source.bookSourceName.trim().isEmpty ||
        source.bookSourceUrl.trim().isEmpty) {
      throw const NoStackTraceException('源名称和 URL 不能为空');
    }
    if (source.isJsSource) {
      throw const NoStackTraceException('带 mainJs 的书源必须使用 format=js 提交脚本原文');
    }
    final old = await appDb.bookSourceDao.getBookSource(source.bookSourceUrl);
    if (old != null && !old.equal(source)) {
      // DAO.deleteByUrl 已在事务内级联清理校验状态（对应上游外键 CASCADE），
      // 这里显式再清一次：即使 DAO 的清理分支后续调整，也不会把旧版本的
      // 「校验失败」挂到新保存的规则上。
      await appDb.bookSourceDao.deleteByUrl(key: old.bookSourceUrl);
      await CheckSourceService.clearCheckStatus(source.bookSourceUrl);
    }
    await appDb.bookSourceDao.insertBookSource(bookSource: source);
    return '已保存：${source.bookSourceName}\nbookSourceUrl: ${source.bookSourceUrl}';
  }

  /// debug_source（对应上游 debug_source 工具）
  ///
  /// 运行应用内书源调试（关键词/绝对 URL/::URL/++URL/--URL），
  /// 收集逐步日志后返回；超时默认 120s（10..600）。
  static Future<String> _debugSource(
    Map<String, Object?> args,
    McpProgress? progress,
  ) async {
    // 与 check_source 共用上游 debugMutex 语义：MCP 调试/校验互不重叠。
    if (!_tryAcquireDebugMutex()) {
      throw const NoStackTraceException('调试通道占用中，请稍后重试');
    }
    try {
      final url = (args['url'] as String?)?.trim() ?? '';
      if (url.isEmpty) throw const NoStackTraceException('参数 url 不能为空');
      final key = (args['key'] as String?)?.trim() ?? '';
      if (key.isEmpty) throw const NoStackTraceException('参数 key 不能为空');
      final timeoutSec = ((args['timeoutSec'] as num?)?.toInt() ?? 120).clamp(
        10,
        600,
      );
      final source = await appDb.bookSourceDao.getBookSource(url);
      if (source == null) {
        throw const NoStackTraceException('未找到书源，请检查书源地址');
      }
      final lines = <String>[];
      final completer = Completer<void>();
      // 临时回调收集日志（对应上游 McpDebugCollector）
      final collector = _LogCollector(lines, completer, progress);
      // 通道占用保护（对应上游 McpDebugCollector 的 tryAcquireCallback）
      if (!Debug.tryAcquireCallback(collector)) {
        throw const NoStackTraceException('调试通道占用中，请稍后重试');
      }
      try {
        await Debug.startDebugBook(source, key);
        // 等待完成（state 1000）或超时
        await completer.future.timeout(
          Duration(seconds: timeoutSec),
          onTimeout: () {},
        );
        final body = lines.isEmpty ? '（调试无输出）' : lines.join('\n');
        final timedOut = !completer.isCompleted;
        return truncate(
          timedOut ? '$body\n\n[调试超时 ${timeoutSec}s，以上为已收到的部分日志]' : body,
        );
      } finally {
        // 对齐上游 McpDebugCollector 的 finally { Debug.cancelDebug(this) }：
        // 超时/结束后仅清 callback 会让后台任务继续跑、debugSource 残留。
        Debug.cancelDebug(destroy: true, owner: collector);
      }
    } finally {
      _releaseDebugMutex();
    }
  }

  /// check_source（对应上游 check_source 工具）
  ///
  /// 按应用当前校验配置批量校验（单批最多 50 个），结果独立持久化。
  ///
  /// 对齐上游核心链路：debugMutex → Debug.tryStartCheckSession() →
  /// service.start(sessionId) → 等待 started（5 秒）→ 每 250ms 轮询
  /// Debug.getCheckSnapshot() 轮询与最终汇总 →
  /// 失败/取消时 stop 或 finishChecking。
  ///
  /// 残留差异（Dart 架构限制，已用等价手段覆盖）：
  /// - 本端 [CheckSourceService.stop] 没有 sessionId 参数，取消前先校验
  ///   `Debug.currentCheckSession()` 仍等于本工具申请的会话，避免误停 UI 校验；
  /// - Dart 没有 Kotlin 的 CancellationException，`notifications/cancelled`
  ///   通过 [requestId] 主动调用 [_cancelCheck] 停止当前会话。
  static Future<String> _checkSource(
    Map<String, Object?> args,
    McpProgress? progress, {
    Object? requestId,
  }) async {
    final urls =
        (args['urls'] as List?)
            ?.cast<String>()
            .map((u) => u.trim())
            .where((u) => u.isNotEmpty)
            .toSet()
            .toList() ??
        const [];
    if (urls.isEmpty) throw const NoStackTraceException('参数 urls 不能为空');
    if (urls.length > 50) throw const NoStackTraceException('单批最多校验 50 个书源');
    final parts = <BookSourcePart>[];
    for (final url in urls) {
      final part = await appDb.bookSourceDao.getBookSourcePart(url);
      if (part == null) throw NoStackTraceException('未找到书源：$url');
      parts.add(part);
    }

    // 上游 debugMutex.tryLock()：抢不到就明确报忙，不等候、不重叠。
    if (!_tryAcquireDebugMutex()) {
      throw const NoStackTraceException('调试通道占用中，请稍后重试');
    }
    final service = CheckSourceService();
    if (service.isRunning || Debug.currentCheckSession() != null) {
      _releaseDebugMutex();
      throw const NoStackTraceException('调试通道占用中，请稍后重试');
    }

    int? session;
    var serviceRequested = false;
    var registered = false;
    final owner = Object();
    try {
      // 会话令牌必须在启动 service 之前申请；失败/取消时只清理这个会话。
      session = Debug.tryStartCheckSession();
      if (session == null) {
        throw const NoStackTraceException('调试通道占用中，请稍后重试');
      }
      if (requestId != null) {
        _activeChecks[requestId] = session;
        registered = true;
      }
      CheckSourceService.addListener(
        owner,
        sessionId: session,
        onProgress: (message, current, total) {
          progress?.report(current, total, message);
        },
      );

      serviceRequested = service.start(parts, sessionId: session);
      if (!serviceRequested) {
        throw const NoStackTraceException('书源校验已在运行或通道被占用');
      }

      final sourcesByUrl = <String, BookSourcePart>{
        for (final part in parts) part.bookSourceUrl: part,
      };
      final reportedUrls = <String>{};

      // 等待 service 真正接管会话（上游也是 5 秒上限）。本端 start() 是同步
      // markCheckServiceStarted，通常第一轮即通过；保留轮询以兼容异步启动。
      final startedDeadline = DateTime.now().add(const Duration(seconds: 5));
      while (!Debug.isCheckServiceStarted(session) &&
          Debug.isCheckingSession(session) &&
          DateTime.now().isBefore(startedDeadline)) {
        _sendCheckProgress(
          sourcesByUrl,
          Debug.getCheckSnapshot(session, urls).results,
          reportedUrls,
          urls.length,
          progress,
        );
        await Future.delayed(const Duration(milliseconds: 100));
      }
      if (!Debug.isCheckServiceStarted(session)) {
        if (Debug.currentCheckSession() != session) {
          throw const NoStackTraceException('校验会话已失效，请重试');
        }
        throw const NoStackTraceException('校验服务未能启动，请将应用置于前台后重试');
      }

      // 上游按 250ms 轮询快照推进度；本端额外保留 10 分钟上限（原增强），
      // 避免旧实现里 `completer.future.timeout(10min)` 丢失后的无限等待。
      final deadline = DateTime.now().add(const Duration(minutes: 10));
      while (Debug.isCheckingSession(session) &&
          DateTime.now().isBefore(deadline)) {
        if (Debug.currentCheckSession() != session) {
          throw const NoStackTraceException('校验会话已失效，请重试');
        }
        _sendCheckProgress(
          sourcesByUrl,
          Debug.getCheckSnapshot(session, urls).results,
          reportedUrls,
          urls.length,
          progress,
        );
        await Future.delayed(const Duration(milliseconds: 250));
      }
      if (Debug.isCheckingSession(session)) {
        throw const NoStackTraceException('校验超时，已停止当前会话');
      }

      // 只读汇总：上游用 takeCheckSnapshot 消费快照，但本端书源管理页
      // 增加了“最近 4 次校验结果”入口；若在这里消费，MCP 发起的校验
      // 会从 UI 历史中消失，因此改为只读快照。快照仍按 4 个 FIFO 保留。
      final snapshot = Debug.getCheckSnapshot(session, urls);
      _sendCheckProgress(
        sourcesByUrl,
        snapshot.results,
        reportedUrls,
        urls.length,
        progress,
      );
      return truncate(
        _renderCheckSummary(parts, snapshot.results, snapshot.messages),
      );
    } on Object catch (_) {
      // 对齐上游 catch：服务已接管则 stop；否则只结束会话令牌。
      if (session != null) {
        if (serviceRequested &&
            Debug.currentCheckSession() == session &&
            service.isRunning) {
          service.stop();
        } else if (Debug.isCheckingSession(session)) {
          Debug.finishChecking(session);
        }
      }
      rethrow;
    } finally {
      if (registered && requestId != null) _activeChecks.remove(requestId);
      if (session != null) CheckSourceService.removeListener(owner);
      _releaseDebugMutex();
    }
  }

  /// 上游 sendCheckProgress：每个 URL 只上报一次已完成结果。
  static void _sendCheckProgress(
    Map<String, BookSourcePart> sourcesByUrl,
    Map<String, CheckSourceResult> results,
    Set<String> reportedUrls,
    int total,
    McpProgress? progress,
  ) {
    for (final entry in results.entries) {
      final source = sourcesByUrl[entry.key];
      if (source == null || !reportedUrls.add(entry.key)) continue;
      progress?.report(
        reportedUrls.length,
        total,
        '[${reportedUrls.length}/$total] ${_renderCheckResult(source, entry.value)}',
      );
    }
  }

  /// 对应上游 McpFormat.renderCheckResult
  static String _renderCheckResult(
    BookSourcePart source,
    CheckSourceResult result,
  ) {
    final status = switch (result.status) {
      CheckSourceStatus.passed => '通过',
      CheckSourceStatus.failed => '失败',
      CheckSourceStatus.uncheckable => '无法校验',
      CheckSourceStatus.notCompleted => '未完成',
    };
    final detail = result.detail.isEmpty ? '' : ':${result.detail}';
    return '[$status] ${source.bookSourceName}(${source.bookSourceUrl})$detail';
  }

  /// 对应上游 McpFormat.renderCheckSummary
  static String _renderCheckSummary(
    List<BookSourcePart> requested,
    Map<String, CheckSourceResult> results,
    Map<String, String> messages,
  ) {
    final failed = <String>[];
    final passed = <String>[];
    final uncheckable = <String>[];
    final pending = <String>[];
    for (final source in requested) {
      final result = results[source.bookSourceUrl];
      if (result == null) {
        final message = messages[source.bookSourceUrl] ?? '';
        final detail = message.isEmpty ? '' : ':$message';
        pending.add(
          '[未完成] ${source.bookSourceName}(${source.bookSourceUrl})$detail',
        );
        continue;
      }
      final line = _renderCheckResult(source, result);
      switch (result.status) {
        case CheckSourceStatus.failed:
          failed.add(line);
        case CheckSourceStatus.passed:
          passed.add(line);
        case CheckSourceStatus.uncheckable:
          uncheckable.add(line);
        case CheckSourceStatus.notCompleted:
          pending.add(line);
      }
    }
    void appendGroup(StringBuffer buffer, String title, List<String> lines) {
      buffer.writeln('$title ${lines.length}/${requested.length}:');
      if (lines.isEmpty) {
        buffer.writeln('(无)');
      } else {
        for (final line in lines) {
          buffer.writeln(line);
        }
      }
      buffer.writeln();
    }

    final buffer = StringBuffer();
    appendGroup(buffer, '失败', failed);
    appendGroup(buffer, '通过', passed);
    appendGroup(buffer, '无法校验', uncheckable);
    appendGroup(buffer, '未完成', pending);
    return buffer.toString().trimRight();
  }

  /// list_sources（对应上游 list_sources 工具）
  static Future<String> _listSources(Map<String, Object?> args) async {
    // 上游契约是 search；keyword 只作为本端旧客户端的兼容别名。
    final search =
        ((args['search'] as String?) ?? (args['keyword'] as String?) ?? '')
            .trim();
    final needle = search.toLowerCase();
    final group = (args['group'] as String?)?.trim();
    final limit = (args['limit'] as num?)?.toInt() ?? 100;
    // 全量书源（list 展示 url/name/group/enabled/isJsSource）
    final all = await appDb.bookSourceDao.all;
    final sources = needle.isEmpty
        ? all
        : all
              .where(
                (s) =>
                    s.bookSourceName.toLowerCase().contains(needle) ||
                    s.bookSourceUrl.toLowerCase().contains(needle),
              )
              .toList();
    final filtered = group == null || group.isEmpty
        ? sources
        : sources
              .where(
                (s) => (s.bookSourceGroup ?? '')
                    .split(RegExp(r'[,，]'))
                    .contains(group),
              )
              .toList();
    final limited = filtered.take(limit.clamp(1, 1000)).toList();
    return jsonEncode(
      limited
          .map(
            (s) => {
              'bookSourceUrl': s.bookSourceUrl,
              'bookSourceName': s.bookSourceName,
              'bookSourceGroup': s.bookSourceGroup,
              'enabled': s.enabled,
              'isJsSource': s.isJsSource,
            },
          )
          .toList(),
    );
  }

  /// get_source（对应上游 get_source 工具）
  static Future<String> _getSource(Map<String, Object?> args) async {
    final url = (args['url'] as String?)?.trim() ?? '';
    if (url.isEmpty) throw const NoStackTraceException('url 不能为空');
    final source = await appDb.bookSourceDao.getBookSource(url);
    if (source == null) throw NoStackTraceException('未找到书源: $url');
    return jsonEncode(source.toJson());
  }

  /// delete_sources（对应上游 delete_sources 工具）
  static Future<String> _deleteSources(Map<String, Object?> args) async {
    final urls = (args['urls'] as List?)?.cast<String>() ?? const [];
    if (urls.isEmpty) throw const NoStackTraceException('urls 不能为空');
    var deleted = 0;
    for (final url in urls) {
      final source = await appDb.bookSourceDao.getBookSource(url);
      if (source == null) continue;
      await appDb.bookSourceDao.deleteBookSource(source);
      // 上游删除书源时 book_source_check_states 由外键 CASCADE 清理；
      // 本端 DAO.deleteBookSource 已级联清理，这里再显式同步清 cache 状态，
      // 避免重新导入同一 URL 时残留上一次的校验结果。
      await CheckSourceService.clearCheckStatus(url);
      deleted++;
    }
    return jsonEncode({'deleted': deleted});
  }

  /// eval_js（对应上游 eval_js 工具：应用内书源环境执行）
  static Future<String> _evalJs(Map<String, Object?> args) async {
    final script = (args['script'] as String?) ?? '';
    if (script.trim().isEmpty) throw const NoStackTraceException('script 不能为空');
    final sourceUrl = (args['source_url'] as String?)?.trim();
    final source = (sourceUrl == null || sourceUrl.isEmpty)
        ? null
        : await appDb.bookSourceDao.getBookSource(sourceUrl);
    final result = JsEngineManager.withEngine((engine) {
      if (source != null) {
        // 注入书源上下文：执行 mainJs（若有）+ 书源信息
        final mainJs = source.mainJs;
        if (mainJs != null && mainJs.isNotEmpty) {
          engine.evaluate(mainJs);
        }
      }
      return engine.evaluate(script);
    });
    return result.toString();
  }

  /// get_cookies（对应上游 get_cookies 工具：非破坏性读取）
  ///
  /// 合并持久层 URL 精确条目与二级域条目（对应上游
  /// `CookieManager.getCookieNoSession(url)` + 会话层合并语义；
  /// legava 无独立会话层，域条目优先、URL 精确条目覆盖同名键）。
  static Future<String> _getCookies(Map<String, Object?> args) async {
    final url = (args['url'] as String?)?.trim() ?? '';
    if (url.isEmpty) throw const NoStackTraceException('url 不能为空');
    final domain = NetworkUtils.getSubDomainOrNull(url);
    final merged = <String, String>{};
    // 1. 二级域条目优先（兜底）
    if (domain != null && domain != url) {
      final domainCookie = await appDb.cookieDao.get(domain);
      if (domainCookie != null) merged.addAll(parseCookie(domainCookie.cookie));
    }
    // 2. URL 精确条目覆盖同名键
    final exact = await appDb.cookieDao.get(url);
    if (exact != null) merged.addAll(parseCookie(exact.cookie));
    if (merged.isEmpty) return '（该域名没有 Cookie）';
    return merged.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  /// set_cookie（对应上游 set_cookie 工具：合并写入）
  ///
  /// 解析为键值对后与既有条目合并（不删除其他持久键）。
  static Future<String> _setCookie(Map<String, Object?> args) async {
    final url = (args['url'] as String?)?.trim() ?? '';
    final cookie = (args['cookie'] as String?)?.trim() ?? '';
    if (url.isEmpty) throw const NoStackTraceException('url 不能为空');
    if (cookie.isEmpty) throw const NoStackTraceException('参数 cookie 不能为空');
    final newMap = parseCookie(cookie);
    if (newMap.isEmpty || newMap.keys.any((k) => k.trim().isEmpty)) {
      throw const NoStackTraceException('参数 cookie 必须包含有效的 name=value');
    }
    final existing = await appDb.cookieDao.get(url);
    final merged = <String, String>{};
    if (existing != null) merged.addAll(parseCookie(existing.cookie));
    merged.addAll(newMap);
    final serialized = merged.entries
        .map((e) => '${e.key}=${e.value}')
        .join('; ');
    await appDb.cookieDao.insertCookie(
      cookie: Cookie(url: url, cookie: serialized),
    );
    return 'Cookie 已写入持久层';
  }

  /// clear_cookies（对应上游 clear_cookies 工具）
  static Future<String> _clearCookies(Map<String, Object?> args) async {
    final url = (args['url'] as String?)?.trim();
    if (url == null || url.isEmpty) {
      // 清空全部：逐条删除（DAO 无 truncate，条目量级小）
      final all = await appDb.cookieDao.all();
      for (final c in all) {
        await appDb.cookieDao.deleteByUrl(c.url);
      }
      return 'Cookie 已全部清除';
    }
    await appDb.cookieDao.deleteByUrl(url);
    // 同时清掉二级域条目（对应上游 removeCookie 的域清理）
    final domain = NetworkUtils.getSubDomainOrNull(url);
    if (domain != null && domain != url) {
      await appDb.cookieDao.deleteByUrl(domain);
    }
    return 'Cookie 已清除';
  }

  /// 解析 Cookie 字符串为键值对（对应上游 CookieStore.cookieToMap）
  static Map<String, String> parseCookie(String cookie) {
    final result = <String, String>{};
    for (final pair in cookie.split(';')) {
      final trimmed = pair.trim();
      if (trimmed.isEmpty) continue;
      final index = trimmed.indexOf('=');
      if (index <= 0) continue;
      final key = trimmed.substring(0, index).trim();
      final value = trimmed.substring(index + 1).trim();
      if (key.isNotEmpty) result[key] = value;
    }
    return result;
  }

  // ==================== 资源（帮助文档）====================

  /// 帮助文档资产目录（对应上游 assets/web/help/md）
  static const String _helpAssetDir = 'assets/web/help/md';

  /// 帮助文档清单（对应上游 registerResources：assets/web/help/md 枚举）
  static const List<String> helpDocNames = [
    'appHelp',
    'debugHelp',
    'dictRuleHelp',
    'ExtensionContentType',
    'httpTTSHelp',
    'jsHelp',
    'readMenuHelp',
    'regexHelp',
    'replaceRuleHelp',
    'ruleHelp',
    'SourceMBookHelp',
    'SourceMRssHelp',
    'txtTocRuleHelp',
    'webDavBookHelp',
    'webDavHelp',
    'xpathHelp',
  ];

  /// 资源列表（对应上游 registerResources）
  static List<Map<String, Object?>> resourceList() {
    return helpDocNames
        .map(
          (name) => {
            'uri': 'legado://help/$name',
            'name': name,
            'description': 'Legado 应用内帮助文档：$name',
            'mimeType': 'text/markdown',
          },
        )
        .toList();
  }

  /// 读取资源（对应上游 ReadResourceResult）
  static Future<Map<String, Object?>> readResource(String uri) async {
    const prefix = 'legado://help/';
    if (!uri.startsWith(prefix)) {
      throw NoStackTraceException('Resource not found: $uri');
    }
    final name = uri.substring(prefix.length);
    if (!helpDocNames.contains(name)) {
      throw NoStackTraceException('Resource not found: $uri');
    }
    final text = await rootBundle.loadString('$_helpAssetDir/$name.md');
    return {
      'contents': [
        {
          'uri': uri,
          'mimeType': 'text/markdown',
          'text': truncate(text, 200000),
        },
      ],
    };
  }

  // ==================== JSON-RPC 辅助 ====================

  static Map<String, Object?> _result(Object? id, Object? result) => {
    'jsonrpc': '2.0',
    'id': id,
    'result': result,
  };

  static Map<String, Object?> _error(Object? id, int code, String message) => {
    'jsonrpc': '2.0',
    'id': id,
    'error': {'code': code, 'message': message},
  };
}

/// 调试日志收集器（对应上游 McpDebugCollector）
///
/// 安装为 [Callback] 收集逐步日志；state==1000（完成）时
/// 触发 [Completer] 通知调用方结束等待。每行同时上报进度
/// （对应上游 sendProgressLine）。
class _LogCollector implements Callback {
  final List<String> lines;
  final Completer<void> completer;
  final McpProgress? progress;

  _LogCollector(this.lines, this.completer, this.progress);

  /// 源码类状态：原文（HTML）不适合塞进 MCP 结果
  static const List<int> _sourceStates = [10, 20, 30, 40];

  @override
  void printLog(int state, String msg) {
    // 对齐上游 McpDebugCollector：源码状态不打印
    if (_sourceStates.contains(state)) return;
    lines.add(msg);
    progress?.report(lines.length, null, msg);
    // 对齐上游：state == -1（失败）或 1000（完成）都结束等待，
    // 否则失败场景要干等到超时。
    if ((state == -1 || state == 1000) && !completer.isCompleted) {
      completer.complete();
    }
  }
}

/// MCP 进度收集器（对应上游 progressToken 通知）
///
/// 每次上报除了收集到 [summary]，还会向已建立的 Streamable HTTP
/// SSE 会话实时推送标准的 `notifications/progress`（见 `McpSseHub`）。
/// 没有 SSE 连接时广播直接返回 0，仍然保留「末尾附汇总」的降级路径，
/// 让只发 POST 的老客户端也能看到进度。
class McpProgress {
  /// 客户端进度令牌（对应上游 progressToken）
  final Object? token;

  final List<String> _events = [];

  McpProgress(this.token);

  /// 上报一次进度（对应上游 sendProgress）
  void report(num progress, num? total, String? message) {
    final buffer = StringBuffer()
      ..write('[progress ')
      ..write(progress);
    if (total != null) buffer.write('/$total');
    buffer.write(']');
    final text = message?.trim();
    if (text != null && text.isNotEmpty) buffer.write(' $text');
    _events.add(buffer.toString());

    // Streamable HTTP：向已建立 GET SSE 长连接的客户端实时推送标准
    // `notifications/progress`（对应上游 Ktor SSE 的进度通知）。
    // 没有 SSE 连接时 broadcast 返回 0，行为与「末尾附汇总」的降级路径一致；
    // 没有 progressToken 时不推，避免发出规范不允许的 null token。
    if (token != null) {
      McpSseHub.broadcast({
        'jsonrpc': '2.0',
        'method': 'notifications/progress',
        'params': {
          'progressToken': token,
          'progress': progress,
          'total': ?total,
          if (text != null && text.isNotEmpty) 'message': text,
        },
      });
    }
  }

  /// 进度汇总（无事件返回 null）
  String? get summary {
    if (_events.isEmpty) return null;
    // 仅保留头尾，避免结果过长（对应上游只推最新行的策略）
    final head = _events.take(3).join('\n');
    if (_events.length <= 6) return head;
    final tail = _events.skip(_events.length - 3).join('\n');
    return '$head\n…（省略 ${_events.length - 6} 条）\n$tail';
  }
}
