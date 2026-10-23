/// WebSocket 服务器 - 对应原项目 app/web/WebSocketServer.kt
///
/// 提供 WebSocket 连接，支持书源调试、订阅源调试、书籍搜索
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../helpers/config/app_config.dart';
import '../utils/app_i18n.dart';
import 'socket/book_source_debug_websocket.dart'; // BookSourceDebugWebSocket
import 'socket/rss_source_debug_websocket.dart'; // RssSourceDebugWebSocket
import 'socket/book_search_websocket.dart'; // BookSearchWebSocket

/// WebSocket 服务器类（对应原项目 WebSocketServer）
class WebSocketServer {
  /// 令牌协议前缀（对应原项目 JS_SOURCE_WEBSOCKET_PROTOCOL_PREFIX）
  ///
  /// 原项目为 "legado.token."，本项目改用 legava；必须与自带 web 客户端
  /// modules/web/src/api/sourceToken.ts 中的同名常量保持一致，
  /// 否则调试用的 WebSocket 会被 403 拒绝。
  static const String _tokenProtocolPrefix = 'legava.token.';

  /// 基础协议名（对应原项目 JS_SOURCE_WEBSOCKET_PROTOCOL）
  static const String _baseProtocol = 'legava';

  final int port;
  HttpServer? _server; // dart:io 的 HttpServer

  WebSocketServer(this.port);

  /// 启动 WebSocket 服务器
  Future<void> start() async {
    _server = await HttpServer.bind(
      InternetAddress.anyIPv4,
      port,
      shared: true,
    );

    _server!.listen((HttpRequest request) async {
      if (WebSocketTransformer.isUpgradeRequest(request)) {
        // 令牌校验（对应原项目 hasValidJsSourceWebSocketProtocol Line 154-173）
        // dart:io 的 HttpHeaders[] 返回 List<String>?，按 HTTP 规范拼接为单行
        final protocolValues = request.headers['sec-websocket-protocol'];
        if (!_hasValidProtocol(protocolValues?.join(','))) {
          request.response.statusCode = HttpStatus.forbidden;
          request.response.headers.add('Cache-Control', 'no-store');
          request.response.headers.add('X-Content-Type-Options', 'nosniff');
          request.response.write(AppI18n.t('web_service_token_invalid'));
          await request.response.close();
          return;
        }
        final webSocket = await WebSocketTransformer.upgrade(request);
        _handleWebSocket(webSocket, request.uri.path);
      } else {
        request.response.statusCode = HttpStatus.badRequest;
        await request.response.close();
      }
    });
  }

  /// 停止 WebSocket 服务器
  Future<void> stop() async {
    await _server?.close();
    _server = null;
  }

  /// 校验 sec-websocket-protocol 头（对应原项目 hasValidJsSourceWebSocketProtocol）
  ///
  /// - 关闭令牌保护：首个协议必须是 `legava`；
  /// - 开启令牌保护：必须恰好两个协议 `["legava", "legava.token.<base64url(令牌)>"]`，
  ///   且第二个与期望值常数时间相等。
  static bool _hasValidProtocol(String? header) {
    if (header == null || header.isEmpty) return false;
    final protocols = header.split(',').map((e) => e.trim()).toList();
    if (!AppConfig.instance.jsSourceApiTokenRequired) {
      return protocols.isNotEmpty && protocols.first == _baseProtocol;
    }
    final token = AppConfig.instance.jsSourceApiToken;
    if (token == null) return false;
    final expected = _tokenProtocol(token);
    if (protocols.length != 2 || protocols.first != _baseProtocol) return false;
    return AppConfig.matchesJsSourceApiToken(expected, protocols.last);
  }

  /// 构造令牌协议（对应原项目 jsSourceWebSocketProtocol）
  static String _tokenProtocol(String token) {
    final encoded = base64Url.encode(utf8.encode(token)).replaceAll('=', '');
    return _tokenProtocolPrefix + encoded;
  }

  /// 处理 WebSocket 连接（对应原项目 openWebSocket Line 9-23）
  void _handleWebSocket(WebSocket webSocket, String uri) {
    switch (uri) {
      case '/bookSourceDebug':
        // 书源调试 WebSocket（对应原项目 socket/BookSourceDebugWebSocket.kt）
        BookSourceDebugWebSocket(webSocket);
        break;
      case '/rssSourceDebug':
        // 订阅源调试 WebSocket（对应原项目 socket/RssSourceDebugWebSocket.kt）
        RssSourceDebugWebSocket(webSocket);
        break;
      case '/searchBook':
        // 书籍搜索 WebSocket（对应原项目 socket/BookSearchWebSocket.kt）
        BookSearchWebSocket(webSocket);
        break;
      default:
        unawaited(webSocket.close());
        break;
    }
  }
}
