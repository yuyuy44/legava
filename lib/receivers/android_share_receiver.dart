/// Android 外部文件分享接收器
///
/// 其它 App 通过 ACTION_SEND / SEND_MULTIPLE 分享文件给本应用时，
/// MainActivity 把 content:// URI 缓存起来并广播 onSharedFiles；
/// Dart 侧取走 URI 后走 `/sharedFiles` 路由弹接收窗口。
/// 冷启动时 sink 未注册，靠 register() 主动 getPendingSharedFiles 兜底。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../constants/app_log.dart';
import '../utils/app_i18n.dart';
import '../utils/app_toast.dart';
import '../ui/app_router.dart';

class AndroidShareReceiver {
  AndroidShareReceiver._();

  static const MethodChannel _channel = MethodChannel('legava/share_receive');
  static const EventChannel _eventChannel =
      EventChannel('legava/share_receive/events');

  static final List<String> _pending = [];
  static Timer? _waitTimer;
  static int _waitAttempts = 0;
  static int _drainRetries = 0;
  static bool _registered = false;

  static void register() {
    if (!Platform.isAndroid || _registered) return;
    _registered = true;

    _eventChannel.receiveBroadcastStream().listen(
      (_) => unawaited(_drain()),
      onError: (e) => AppLog().put('分享事件监听失败', error: e),
    );
    unawaited(_drain());
  }

  static Future<void> _drain() async {
    try {
      final uris = await _channel.invokeListMethod<String>('getPendingSharedFiles');
      _drainRetries = 0;
      if (uris == null || uris.isEmpty) return;
      _pending.addAll(uris.where((u) => u.isNotEmpty));
      _flush();
    } on MissingPluginException {
      if (_drainRetries++ < 5) {
        Timer(const Duration(milliseconds: 500), () => unawaited(_drain()));
      }
    } catch (e) {
      AppLog().put('读取分享文件失败', error: e);
    }
  }

  static void _flush() {
    if (_pending.isEmpty) return;
    if (navigatorKey.currentContext == null) {
      _waitTimer ??= Timer.periodic(const Duration(milliseconds: 200), (_) {
        _waitAttempts++;
        if (navigatorKey.currentContext != null) {
          _waitTimer?.cancel();
          _waitTimer = null;
          _waitAttempts = 0;
          _flush();
        } else if (_waitAttempts >= 50) {
          _waitTimer?.cancel();
          _waitTimer = null;
          _waitAttempts = 0;
          _pending.clear();
          AppLog().put('等待 Navigator 超时，分享文件已丢弃');
          AppToast.showMessage(AppI18n.t('shared_file_timeout'));
        }
      });
      return;
    }
    final uris = List<String>.from(_pending);
    _pending.clear();
    final location = Uri(
      path: '/sharedFiles',
      queryParameters: {'uris': uris.join('\n')},
    ).toString();
    unawaited(appRouter.push<void>(location));
  }
}
