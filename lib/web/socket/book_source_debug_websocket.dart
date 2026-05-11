/// 书源调试 WebSocket - 对应原项目 app/web/socket/BookSourceDebugWebSocket.kt
///
/// 提供 Web 端书源调试功能，通过 WebSocket 实时输出调试日志
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../data/app_database.dart' show appDb;
import '../../models/debug.dart';

/// 书源调试 WebSocket（对应原项目 BookSourceDebugWebSocket）
class BookSourceDebugWebSocket {
  final WebSocket webSocket;
  Timer? _heartbeatTimer;

  BookSourceDebugWebSocket(this.webSocket) {
    _init();
  }

  /// 初始化（对应原项目 onOpen/onMessage/onClose）
  void _init() {
    // ignore: avoid_print
    print('书源调试 WebSocket 连接建立');

    // 心跳机制（对应原项目 Line 26-34）
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add('ping');
      } else {
        timer.cancel();
      }
    });

    // 创建调试回调
    final debugCallback = _DebugCallback(webSocket);

    webSocket.listen(
      (message) async {
        try {
          // 忽略 ping 消息
          if (message == 'ping' || message == 'pong') {
            return;
          }

          // 解析 JSON 消息（对应原项目 Line 49-73）
          if (!_isJson(message)) {
            webSocket.add('数据必须为Json格式');
            webSocket.close(1000, '调试结束');
            return;
          }

          final data = jsonDecode(message) as Map<String, dynamic>;
          final tag = data['tag'] as String?;
          final key = data['key'] as String?;

          if (tag == null || tag.isEmpty || key == null || key.isEmpty) {
            webSocket.add('参数不能为空');
            webSocket.close(1000, '调试结束');
            return;
          }

          // 获取书源并开始调试（对应原项目 Line 64-67）
          final bookSource = await appDb.bookSourceDao.getBookSource(tag);
          if (bookSource != null) {
            Debug.callback = debugCallback;
            Debug.debugSource = tag;
            await Debug.startDebugBook(bookSource, key);
          } else {
            webSocket.add('书源不存在: $tag');
            webSocket.close(1000, '调试结束');
          }
        } catch (e) {
          // ignore: avoid_print
          print('书源调试错误: $e');
          webSocket.add('调试错误: $e');
          webSocket.close(1000, '调试结束');
        }
      },
      onDone: () {
        _cleanup();
        // ignore: avoid_print
        print('书源调试连接关闭');
      },
      onError: (error) {
        _cleanup();
        // ignore: avoid_print
        print('书源调试错误: $error');
      },
    );
  }

  /// 清理资源
  void _cleanup() {
    _heartbeatTimer?.cancel();
    Debug.cancelDebug(destroy: true);
  }

  /// 检查字符串是否是 JSON 格式
  bool _isJson(String str) {
    try {
      final decoded = jsonDecode(str);
      return decoded is Map || decoded is List;
    } catch (e) {
      return false;
    }
  }
}

/// 调试回调（实现 Debug.Callback 接口）
class _DebugCallback implements Callback {
  final WebSocket webSocket;

  _DebugCallback(this.webSocket);

  @override
  void printLog(int state, String msg) {
    // 过滤不需要打印的状态（对应原项目 Line 24, 86-88）
    const notPrintStates = [10, 20, 30, 40];
    if (notPrintStates.contains(state)) {
      return;
    }

    try {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add(msg);

        // 调试结束时关闭连接（对应原项目 Line 92-95）
        if (state == -1 || state == 1000) {
          Debug.cancelDebug(destroy: true);
          webSocket.close(1000, '调试结束');
        }
      }
    } catch (e) {
      // ignore: avoid_print
      print('发送调试日志失败: $e');
    }
  }
}
