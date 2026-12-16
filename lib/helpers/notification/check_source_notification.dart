import 'dart:io';

import 'package:legava/generated/i18n_keys.dart';
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../services/check_source_service.dart';

import '../../constants/app_const.dart';
import '../../constants/notification_id.dart';
import '../../utils/app_i18n.dart';

/// 书源校验通知（对应原项目 CheckSourceService 的通知栏进度）
///
/// 校验跑在 Service 层，页面可以离开；通知栏是唯一的持续反馈：
/// 开始时显示进度条，完成后更新为结果并允许划走。
///
/// 平台差异：Android 有渠道与进度条；iOS 走 `DarwinNotificationDetails`；
/// 其余平台（Windows 等）插件可能不支持，[show] 抛错时静默降级。
class CheckSourceNotification {
  CheckSourceNotification._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  /// 上游校验通知是 Android 前台服务；Windows 没有对应机制。
  /// flutter_local_notifications 在 Windows 上初始化/展示容易触发原生异常，
  /// 因此桌面端完全禁用本地通知，只保留页面内 Snackbar 进度。
  static bool get _supported => Platform.isAndroid || Platform.isIOS;
  static int? _sessionId;

  /// 中间进度通知节流：上游前台服务每次只改 notificationMsg，
  /// Flutter 插件每次 show 都走平台通道，大规模校验时开销明显。
  static DateTime? _lastProgressUpdate;
  static const Duration _progressThrottle = Duration(milliseconds: 300);
  static const String _categoryId = 'check_source';
  static const String _cancelActionId = 'check_source_cancel';

  /// 页面在 initState 注册点击通知后的跳转，避免 helper 反向依赖 UI。
  static VoidCallback? onOpenPage;

  static void _onResponse(NotificationResponse response) {
    if (response.actionId == _cancelActionId) {
      final service = CheckSourceService();
      // 旧通知的取消按钮不能停掉新会话。
      if (_sessionId != null && service.sessionId != _sessionId) return;
      service.stop();
      return;
    }
    onOpenPage?.call();
  }

  /// 惰性初始化：只在真正要发通知时才初始化插件
  static Future<void> _ensureReady() async {
    if (!_supported) return;
    if (_initialized) return;
    try {
      await _plugin.initialize(
        settings: InitializationSettings(
          android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            // 不在校验时弹权限框，等用户主动开启通知即可
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
            notificationCategories: [
              DarwinNotificationCategory(
                _categoryId,
                actions: [
                  DarwinNotificationAction.plain(
                    _cancelActionId,
                    AppI18n.t('cancel'),
                  ),
                ],
              ),
            ],
          ),
        ),
        onDidReceiveNotificationResponse: _onResponse,
      );
      _initialized = true;
    } catch (_) {
      // 通知不可用（平台不支持 / 无权限）：后续 show 也会失败并静默
      return;
    }

    // 上游 BaseService 启动前台服务时会申请 POST_NOTIFICATIONS；
    // 这里只申请 Android 权限，iOS 仍不在校验期间主动弹权限框。
    try {
      if (Platform.isAndroid) await Permission.notification.request();
    } catch (_) {}
  }

  static NotificationDetails _details({
    required bool ongoing,
    int? progress,
    int? max,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        AppConst.channelIdCheckSource,
        AppI18n.t('check_book_source'),
        channelDescription: AppI18n.t('check_source_service'),
        importance: Importance.low,
        priority: Priority.low,
        playSound: false,
        enableVibration: false,
        // 校验中常驻（不可划走），结束后允许清除
        ongoing: ongoing,
        autoCancel: !ongoing,
        onlyAlertOnce: true,
        showProgress: progress != null && max != null,
        progress: progress ?? 0,
        maxProgress: max ?? 100,
        indeterminate: progress == null,
        visibility: NotificationVisibility.public,
        actions: ongoing
            ? [
                AndroidNotificationAction(
                  _cancelActionId,
                  AppI18n.t('cancel'),
                  cancelNotification: false,
                ),
              ]
            : null,
      ),
      // iOS 只更新常驻通知，不弹 banner：页面内 Snackbar 已同步显示进度，
      // 校验 3830 个源时逐条 presentAlert 会被用户感知为重复通知轰炸。
      iOS: const DarwinNotificationDetails(
        presentAlert: false,
        presentBadge: false,
        presentSound: false,
        categoryIdentifier: _categoryId,
      ),
    );
  }

  /// 一次性通知（供自动任务等非校验场景复用同一个插件实例与回调）。
  static Future<void> showOneShot({
    required int id,
    required String title,
    required String body,
    required NotificationDetails details,
  }) async {
    if (!_supported) return;
    await _ensureReady();
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

  /// 开始校验：显示 0/total
  static Future<void> start(int total, {int? sessionId}) async {
    if (!_supported) return;
    _sessionId = sessionId;
    _lastProgressUpdate = null;
    await _ensureReady();
    try {
      await _plugin.show(
        id: NotificationId.checkSourceService,
        title: AppI18n.t('check_book_source'),
        body: I18nFmt.checkSourceCheckingProgressArg('0/$total'),
        notificationDetails: _details(ongoing: true, progress: 0, max: total),
      );
    } catch (_) {
      // 忽略：通知失败不影响校验
    }
  }

  /// 更新进度
  static Future<void> update(int completed, int total) async {
    if (!_supported) return;
    final now = DateTime.now();
    final isFinal = total > 0 && completed >= total;
    final last = _lastProgressUpdate;
    if (!isFinal && last != null && now.difference(last) < _progressThrottle) {
      return;
    }
    _lastProgressUpdate = now;
    await _ensureReady();
    try {
      await _plugin.show(
        id: NotificationId.checkSourceService,
        title: AppI18n.t('check_book_source'),
        body: I18nFmt.checkSourceCheckingProgressArg('$completed/$total'),
        notificationDetails: _details(
          ongoing: true,
          progress: completed,
          max: total,
        ),
      );
    } catch (_) {
      // 忽略
    }
  }

  /// 结束校验：更新为结果，允许划走
  static Future<void> finish({
    required int passed,
    required int total,
    String? message,
    int? sessionId,
  }) async {
    if (!_supported) return;
    if (sessionId != null && _sessionId != sessionId) return;
    await _ensureReady();
    try {
      await _plugin.show(
        id: NotificationId.checkSourceService,
        title: AppI18n.t('check_book_source'),
        // 上游完成时不重写通知，保留最后一条「源名 进度 N/N」；
        // 没有进度记录（异常收尾）才回退到通过数汇总。
        body: message ?? '${AppI18n.t('check_complete')} · $passed/$total',
        notificationDetails: _details(
          ongoing: false,
          progress: total,
          max: total,
        ),
      );
    } catch (_) {
      // 忽略
    }
  }

  /// 取消通知（手动停止校验，或会话被放弃）
  static Future<void> cancel() async {
    if (!_supported) return;
    _sessionId = null;
    _lastProgressUpdate = null;
    try {
      await _plugin.cancel(id: NotificationId.checkSourceService);
    } catch (_) {
      // 忽略
    }
  }
}
