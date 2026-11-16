/// 订阅源调试 WebSocket - 对应原项目 app/web/socket/RssSourceDebugWebSocket.kt
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../data/app_database.dart' show appDb;
import '../../models/debug.dart';
import '../../constants/app_log.dart';
import '../../utils/app_i18n.dart';

class RssSourceDebugWebSocket {
  final WebSocket webSocket;
  Timer? _heartbeatTimer;

  /// 本连接的回调（用于按 owner 占用/释放全局调试通道）
  late final _DebugCallback _debugCallback;

  RssSourceDebugWebSocket(this.webSocket) {
    _debugCallback = _DebugCallback(webSocket);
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

    webSocket.listen(
      (message) async {
        try {
          if (message == 'ping' || message == 'pong') return;

          if (!_isJson(message)) {
            webSocket.add(AppI18n.t('data_must_be_json'));
            unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
            return;
          }

          final data = jsonDecode(message) as Map<String, dynamic>;
          final tag = data['tag'] as String?;

          if (tag == null || tag.isEmpty) {
            webSocket.add(AppI18n.t('cannot_empty'));
            unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
            return;
          }

          final rssSource = await appDb.rssSourceDao.getByKey(tag);
          if (rssSource != null) {
            // 对齐上游：同一时刻只允许一个调试会话占用通道
            if (!Debug.tryAcquireCallback(_debugCallback)) {
              webSocket.add('调试通道占用中，请稍后重试');
              unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
              return;
            }
            Debug.debugSource = tag;
            await Debug.startDebugRss(rssSource);
          } else {
            webSocket.add(I18nFmt.rssSourceNotExistsArg(tag));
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
        AppLog().put('订阅源调试错误', error: error);
      },
    );
  }

  void _cleanup() {
    _heartbeatTimer?.cancel();
    // 只取消本连接持有的调试会话，避免误杀其它页面/连接
    Debug.cancelDebug(destroy: true, owner: _debugCallback);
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
          // 对齐上游 cancelOwnedDebug()：只释放本回调持有的会话
          Debug.cancelDebug(destroy: true, owner: this);
          unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
        }
      }
    } catch (e) {
      AppLog().put('发送调试日志失败', error: e);
    }
  }
}
