/// 订阅源调试 WebSocket - 对应原项目 app/web/socket/RssSourceDebugWebSocket.kt
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../data/app_database.dart' show appDb;
import '../../models/debug.dart';
import '../../constants/app_log.dart';

class RssSourceDebugWebSocket {
  final WebSocket webSocket;
  Timer? _heartbeatTimer;

  RssSourceDebugWebSocket(this.webSocket) {
    _init();
  }

  void _init() {
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add('ping');
      } else {
        timer.cancel();
      }
    });

    final debugCallback = _DebugCallback(webSocket);

    webSocket.listen(
      (message) async {
        try {
          if (message == 'ping' || message == 'pong') return;

          if (!_isJson(message)) {
            webSocket.add('数据必须为Json格式');
            webSocket.close(1000, '调试结束');
            return;
          }

          final data = jsonDecode(message) as Map<String, dynamic>;
          final tag = data['tag'] as String?;

          if (tag == null || tag.isEmpty) {
            webSocket.add('参数不能为空');
            webSocket.close(1000, '调试结束');
            return;
          }

          final rssSource = await appDb.rssSourceDao.getByKey(tag);
          if (rssSource != null) {
            Debug.callback = debugCallback;
            Debug.debugSource = tag;
            await Debug.startDebugRss(rssSource);
          } else {
            webSocket.add('订阅源不存在: $tag');
            webSocket.close(1000, '调试结束');
          }
        } catch (e) {
          webSocket.add('调试错误: $e');
          webSocket.close(1000, '调试结束');
        }
      },
      onDone: () {
        _cleanup();
      },
      onError: (error) {
        _cleanup();
        AppLog().put('订阅源调试错误', error: error);
      },
    );
  }

  void _cleanup() {
    _heartbeatTimer?.cancel();
    Debug.cancelDebug(destroy: true);
  }

  bool _isJson(String str) {
    try {
      final decoded = jsonDecode(str);
      return decoded is Map || decoded is List;
    } catch (e) {
      return false;
    }
  }
}

class _DebugCallback implements Callback {
  final WebSocket webSocket;
  _DebugCallback(this.webSocket);

  @override
  void printLog(int state, String msg) {
    const notPrintStates = [10, 20, 30, 40];
    if (notPrintStates.contains(state)) return;

    try {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add(msg);
        if (state == -1 || state == 1000) {
          Debug.cancelDebug(destroy: true);
          webSocket.close(1000, '调试结束');
        }
      }
    } catch (e) {
      AppLog().put('发送调试日志失败', error: e);
    }
  }
}
