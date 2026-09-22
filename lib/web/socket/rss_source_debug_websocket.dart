/// 订阅源调试 WebSocket - 对应原项目 app/web/socket/RssSourceDebugWebSocket.kt
library;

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
            Debug.callback = debugCallback;
            Debug.debugSource = tag;
            await Debug.startDebugRss(rssSource);
          } else {
            webSocket.add(AppI18n.tFormat('rss_source_not_exists_arg', [tag]));
            unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
          }
        } catch (e) {
          webSocket.add(AppI18n.tFormat('debug_error', [e]));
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
          unawaited(webSocket.close(1000, AppI18n.t('debug_end')));
        }
      }
    } catch (e) {
      AppLog().put('发送调试日志失败', error: e);
    }
  }
}
