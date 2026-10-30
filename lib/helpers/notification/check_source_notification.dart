import 'package:flutter_local_notifications/flutter_local_notifications.dart';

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

  /// 惰性初始化：只在真正要发通知时才初始化插件
  static Future<void> _ensureReady() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            // 不在校验时弹权限框，等用户主动开启通知即可
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
    } catch (_) {
      // 通知不可用（平台不支持 / 无权限）：后续 show 也会失败并静默
      return;
    }

    // 首次使用时申请权限：Android 13+ 需要 POST_NOTIFICATIONS，
    // iOS 需要 alert 授权。用户拒绝时 show 会静默失败，不影响校验本身。
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: false, sound: false);
    } catch (_) {
      // 忽略：权限申请失败也不阻断校验
    }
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
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: false,
        presentSound: false,
      ),
    );
  }

  /// 开始校验：显示 0/total
  static Future<void> start(int total) async {
    await _ensureReady();
    try {
      await _plugin.show(
        id: NotificationId.checkSourceService,
        title: AppI18n.t('check_book_source'),
        body: AppI18n.tFormat('check_source_checking_progress_arg', [
          '0/$total',
        ]),
        notificationDetails: _details(ongoing: true, progress: 0, max: total),
      );
    } catch (_) {
      // 忽略：通知失败不影响校验
    }
  }

  /// 更新进度
  static Future<void> update(int completed, int total) async {
    await _ensureReady();
    try {
      await _plugin.show(
        id: NotificationId.checkSourceService,
        title: AppI18n.t('check_book_source'),
        body: AppI18n.tFormat('check_source_checking_progress_arg', [
          '$completed/$total',
        ]),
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
  static Future<void> finish({required int passed, required int total}) async {
    await _ensureReady();
    try {
      await _plugin.show(
        id: NotificationId.checkSourceService,
        title: AppI18n.t('check_book_source'),
        // 形如「校验完成 · 8/10」
        body: '${AppI18n.t('check_complete')} · $passed/$total',
        notificationDetails: _details(ongoing: false),
      );
    } catch (_) {
      // 忽略
    }
  }

  /// 取消通知（手动停止校验，或会话被放弃）
  static Future<void> cancel() async {
    try {
      await _plugin.cancel(id: NotificationId.checkSourceService);
    } catch (_) {
      // 忽略
    }
  }
}
