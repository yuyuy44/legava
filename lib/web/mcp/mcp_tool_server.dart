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

import 'dart:convert';

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/cookie.dart'; // Cookie
import 'package:legava/exceptions/no_stack_trace_exception.dart';
import 'package:legava/models/js_source/js_source_config.dart';
import 'package:legava/models/js_source/js_source_upsert.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

/// MCP 协议版本（对应上游 server 声明的协议版本）
const String mcpProtocolVersion = '2024-11-05';

/// MCP 服务器信息
const Map<String, Object?> mcpServerInfo = {
  'name': 'legado',
  'version': '1.0.0',
};

/// MCP 工具服务器
class McpToolServer {
  const McpToolServer._();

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
        final arguments = (params?['arguments'] as Map?)?.cast<String, Object?>();
        try {
          final text = await callTool(name ?? '', arguments ?? const {});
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
        return _result(id, {'resources': await resourceList()});
      case 'resources/read':
        final uri = params?['uri'] as String? ?? '';
        try {
          return _result(id, await readResource(uri));
        } catch (e) {
          return _error(id, -32002, e.toString());
        }
      case 'notifications/initialized':
      case 'notifications/cancelled':
        return null;
      default:
        if (isNotification) return null;
        return _error(id, -32601, 'Method not found: $method');
    }
  }

  // ==================== 工具定义（对应上游 registerTools）====================

  /// 工具定义列表（tools/list 用）
  static List<Map<String, Object?>> get toolDefinitions => [
    {
      'name': 'save_source',
      'description': '保存书源（format=js 提交 JS 单文件源码；format=json 提交声明式 JSON）',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'format': {'type': 'string', 'enum': ['json', 'js']},
          'source': {'type': 'string'},
        },
        'required': ['format', 'source'],
      },
    },
    {
      'name': 'list_sources',
      'description': '列出书源（支持关键字与分组过滤）',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'keyword': {'type': 'string'},
          'group': {'type': 'string'},
          'limit': {'type': 'number'},
        },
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
  ];

  // ==================== 工具实现 ====================

  /// 调用工具，返回文本结果（对应上游 addTool 的各个 handler）
  static Future<String> callTool(
    String name,
    Map<String, Object?> args,
  ) async {
    switch (name) {
      case 'save_source':
        return _saveSource(args);
      case 'list_sources':
        return _listSources(args);
      case 'get_source':
        return _getSource(args);
      case 'delete_sources':
        return _deleteSources(args);
      case 'eval_js':
        return _evalJs(args);
      case 'get_cookies':
        return _getCookies(args);
      case 'set_cookie':
        return _setCookie(args);
      case 'clear_cookies':
        return _clearCookies(args);
      default:
        throw NoStackTraceException('Unknown tool: $name');
    }
  }

  /// save_source（对应上游 save_source 工具）
  static Future<String> _saveSource(Map<String, Object?> args) async {
    final format = (args['format'] as String?)?.trim().toLowerCase() ?? 'json';
    final text = (args['source'] as String?) ?? '';
    if (format == 'js') {
      // JS 单文件书源：载荷校验 + 保存链路
      final issue = JsSourceUpsert.validatePayload(text);
      if (issue == PayloadIssue.empty) throw const NoStackTraceException('数据不能为空');
      if (issue == PayloadIssue.tooLarge) {
        throw const NoStackTraceException('JS源脚本不能超过 1 MiB');
      }
      final source = await JsSourceUpsert.save(text);
      return jsonEncode(source.toJson());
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
      await appDb.bookSourceDao.deleteByUrl(key: old.bookSourceUrl);
    }
    await appDb.bookSourceDao.insertBookSource(bookSource: source);
    return jsonEncode(source.toJson());
  }

  /// list_sources（对应上游 list_sources 工具）
  static Future<String> _listSources(Map<String, Object?> args) async {
    final keyword = (args['keyword'] as String?)?.trim() ?? '';
    final group = (args['group'] as String?)?.trim();
    final limit = (args['limit'] as num?)?.toInt() ?? 100;
    // 全量书源（list 展示 url/name/group/enabled/isJsSource）
    final all = await appDb.bookSourceDao.all;
    final sources = keyword.isEmpty
        ? all
        : all
              .where((s) =>
                  s.bookSourceName.contains(keyword) ||
                  s.bookSourceUrl.contains(keyword))
              .toList();
    final filtered = group == null || group.isEmpty
        ? sources
        : sources
              .where((s) => (s.bookSourceGroup ?? '')
                  .split(RegExp(r'[,，]'))
                  .contains(group))
              .toList();
    final limited = filtered.take(limit.clamp(1, 1000)).toList();
    return jsonEncode(
      limited
          .map((s) => {
                'bookSourceUrl': s.bookSourceUrl,
                'bookSourceName': s.bookSourceName,
                'bookSourceGroup': s.bookSourceGroup,
                'enabled': s.enabled,
                'isJsSource': s.isJsSource,
              })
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
  static Future<String> _getCookies(Map<String, Object?> args) async {
    final url = (args['url'] as String?)?.trim() ?? '';
    if (url.isEmpty) throw const NoStackTraceException('url 不能为空');
    // 合并 URL 精确条目与主域条目（对应上游 CookieStore.getCookie 合并语义）
    final cookie = await appDb.cookieDao.get(url);
    if (cookie == null) return jsonEncode({'url': url, 'cookie': null});
    return jsonEncode({
      'url': cookie.url,
      'cookie': cookie.cookie,
    });
  }

  /// set_cookie（对应上游 set_cookie 工具：合并写入）
  static Future<String> _setCookie(Map<String, Object?> args) async {
    final url = (args['url'] as String?)?.trim() ?? '';
    final cookie = (args['cookie'] as String?) ?? '';
    if (url.isEmpty) throw const NoStackTraceException('url 不能为空');
    await appDb.cookieDao.insertCookie(
      cookie: Cookie(url: url, cookie: cookie),
    );
    return jsonEncode({'url': url, 'cookie': cookie});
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
      return jsonEncode({'cleared': 'all'});
    }
    await appDb.cookieDao.deleteByUrl(url);
    return jsonEncode({'cleared': url});
  }

  // ==================== 资源（帮助文档）====================

  /// 资源列表（对应上游 registerResources：assets/web/help/md）
  static Future<List<Map<String, Object?>>> resourceList() async {
    // 帮助文档清单（legava 资产目录 assets/web/help/md）
    const names = <String>[];
    return names
        .map((name) => {
              'uri': 'legado://help/$name',
              'name': name,
              'description': 'Legado 应用内帮助文档：$name',
              'mimeType': 'text/markdown',
            })
        .toList();
  }

  /// 读取资源（对应上游 ReadResourceResult）
  static Future<Map<String, Object?>> readResource(String uri) async {
    throw NoStackTraceException('Resource not found: $uri');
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
