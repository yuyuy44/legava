/// iOS 外部文件接收器
///
/// iOS 把「文件」App / 其它 App 的「用…打开」以 **file URL** 形式交给
/// `AppDelegate.application(_:open:options:)`，不会走 app_links 的
/// uriLinkStream，所以 [SharedReceiverActivity] 收不到。
///
/// 通道设计（避免冷启动竞态）：
/// - 原生侧只缓存路径并广播 `onFilesAvailable` 信号
/// - Dart 侧收到信号或启动时主动调 `getPendingFiles` 取走并清空
/// - 拿到路径后走 `/sharedFiles?uris=...` 统一接收窗口，
///   与 Android 分享接收行为一致（可保存/按类型导入）
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../constants/app_log.dart';
import '../utils/app_i18n.dart';
import '../utils/app_toast.dart';
import '../ui/app_router.dart';

class IosFileReceiver {
  IosFileReceiver._();

  static const MethodChannel _channel = MethodChannel('legava/ios_file_open');

  /// 已取到但还没来得及导航的路径（Navigator 尚未挂载）
  static final List<String> _pending = [];

  static Timer? _waitTimer;
  static int _waitAttempts = 0;
  static int _drainRetries = 0;
  static bool _registered = false;

  /// 在 `main()` 里、runApp 之前调用一次（与 SharedReceiverActivity 并列）
  static void register() {
    if (!Platform.isIOS || _registered) return;
    _registered = true;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onFilesAvailable') {
        await _drain();
        return null;
      }
      throw MissingPluginException('未实现的方法: ${call.method}');
    });

    unawaited(_drain());
  }

  /// 从原生侧取走待处理的文件路径
  static Future<void> _drain() async {
    try {
      final files = await _channel.invokeListMethod<String>('getPendingFiles');
      _drainRetries = 0;
      if (files == null || files.isEmpty) return;
      for (final path in files) {
        if (path.isNotEmpty) _pending.add(path);
      }
      _flush();
    } on MissingPluginException {
      // 引擎刚起来、原生 handler 还没注册完：稍后重试
      if (_drainRetries++ < 5) {
        Timer(const Duration(milliseconds: 500), () => unawaited(_drain()));
      }
    } catch (e) {
      AppLog().put('读取外部文件失败', error: e);
    }
  }

  /// Navigator 就绪后统一导航；冷启动未就绪时轮询等待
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
          AppLog().put('等待 Navigator context 超时，外部文件已丢弃');
          AppToast.showMessage(AppI18n.t('shared_file_timeout'));
        }
      });
      return;
    }

    final paths = List<String>.from(_pending);
    _pending.clear();
    // 与 Android 分享接收统一走 /sharedFiles：可自定义保存位置、
    // 按类型导入源/书/字体。多文件也只弹一个接收窗口。
    final location = Uri(
      path: '/sharedFiles',
      queryParameters: {'uris': paths.join('\n'), 'temp': '1'},
    ).toString();
    unawaited(appRouter.push<void>(location));
  }
}
