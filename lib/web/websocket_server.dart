/// WebSocket 服务器 - 对应原项目 app/web/WebSocketServer.kt
///
/// 提供 WebSocket 连接，支持书源调试、RSS 源调试、书籍搜索
library;

import 'dart:io';

import 'socket/book_source_debug_websocket.dart'; // BookSourceDebugWebSocket
import 'socket/rss_source_debug_websocket.dart'; // RssSourceDebugWebSocket
import 'socket/book_search_websocket.dart'; // BookSearchWebSocket

/// WebSocket 服务器类（对应原项目 WebSocketServer）
class WebSocketServer {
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
        final webSocket = await WebSocketTransformer.upgrade(request);
        _handleWebSocket(webSocket, request.uri.path);
      } else {
        request.response.statusCode = HttpStatus.badRequest;
        await request.response.close();
      }
    });

    // ignore: avoid_print
    print('WebSocket 服务器启动: port=$port');
  }

  /// 停止 WebSocket 服务器
  Future<void> stop() async {
    await _server?.close();
    _server = null;
    // ignore: avoid_print
    print('WebSocket 服务器已停止');
  }

  /// 处理 WebSocket 连接（对应原项目 openWebSocket Line 9-23）
  void _handleWebSocket(WebSocket webSocket, String uri) {
    // ignore: avoid_print
    print('WebSocket 连接: $uri');

    switch (uri) {
      case '/bookSourceDebug':
        // 书源调试 WebSocket（对应原项目 socket/BookSourceDebugWebSocket.kt）
        BookSourceDebugWebSocket(webSocket);
        break;
      case '/rssSourceDebug':
        // RSS 源调试 WebSocket（对应原项目 socket/RssSourceDebugWebSocket.kt）
        RssSourceDebugWebSocket(webSocket);
        break;
      case '/searchBook':
        // 书籍搜索 WebSocket（对应原项目 socket/BookSearchWebSocket.kt）
        BookSearchWebSocket(webSocket);
        break;
      default:
        webSocket.close();
        break;
    }
  }
}
