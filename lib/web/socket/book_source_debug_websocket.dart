/// 书源调试 WebSocket - 对应原项目 app/web/socket/BookSourceDebugWebSocket.kt
///
/// 提供 Web 端书源调试功能，通过 WebSocket 实时输出调试日志
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../data/app_database.dart' show appDb;
import '../../models/debug.dart';
import '../../utils/app_i18n.dart';

/// 书源调试 WebSocket（对应原项目 BookSourceDebugWebSocket）
class BookSourceDebugWebSocket {
  final WebSocket webSocket;
  Timer? _heartbeatTimer;

  /// 本连接的回调（用于按 owner 占用/释放全局调试通道）
  late final _DebugCallback _debugCallback;

  BookSourceDebugWebSocket(this.webSocket) {
    _debugCallback = _DebugCallback(webSocket);
    _init();
  }

  /// 初始化（对应原项目 onOpen/onMessage/onClose）
  void _init() {
    // 心跳机制（对应原项目 Line 26-34）
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (webSocket.readyState == WebSocket.open) {
        webSocket.add('ping');
      } else {
        timer.cancel();
      }
    });

    webSocket.listen(
      (message) async {
        try {
          // 忽略 ping 消息
          if (message == 'ping' || message == 'pong') {
            return;
          }

          // 解析 JSON 消息（对应原项目 Line 49-73）
          if (!_isJson(message)) {
            webSocket.add(AppI18n.t('data_must_be_json'));
            unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
            return;
          }

          final data = jsonDecode(message) as Map<String, dynamic>;
          final tag = data['tag'] as String?;
          final key = data['key'] as String?;

          if (tag == null || tag.isEmpty || key == null || key.isEmpty) {
            webSocket.add(AppI18n.t('cannot_empty'));
            unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
            return;
          }

          // 获取书源并开始调试（对应原项目 Line 64-67）
          final bookSource = await appDb.bookSourceDao.getBookSource(tag);
          if (bookSource != null) {
            // 对齐上游：同一时刻只允许一个调试会话占用通道
            if (!Debug.tryAcquireCallback(_debugCallback)) {
              webSocket.add('调试通道占用中，请稍后重试');
              unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
              return;
            }
            Debug.debugSource = tag;
            await Debug.startDebugBook(bookSource, key);
          } else {
            webSocket.add(I18nFmt.sourceNotExistsArg(tag));
            unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
          }
        } catch (e) {
          webSocket.add(I18nFmt.debugError(e));
          unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
        }
      },
      onDone: () {
        _cleanup();
      },
      onError: (error) {
        _cleanup();
      },
    );
  }

  /// 清理资源
  void _cleanup() {
    _heartbeatTimer?.cancel();
    // 只取消本连接持有的调试会话，避免误杀其它页面/连接
    Debug.cancelDebug(destroy: true, owner: _debugCallback);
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
          // 对齐上游 cancelOwnedDebug()：只释放本回调持有的会话
          Debug.cancelDebug(destroy: true, owner: this);
          unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
        }
      }
    } catch (e) {
      // 原项目无 AppLog 调用
    }
  }
}
