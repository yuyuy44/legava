/// 定时任务一次性通知。
///
/// 与 [CheckSourceNotification] 的常驻进度通知分开：自动任务通知允许滑走、
/// 可以弹 alert/sound，失败时静默降级为日志，不影响任务结果。
library;

import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../constants/app_const.dart';
import '../../constants/app_log.dart';
import '../../constants/notification_id.dart';
import '../../utils/app_i18n.dart';
import 'check_source_notification.dart';

class AutoTaskNotification {
  AutoTaskNotification._();

  static bool get _supported => Platform.isAndroid || Platform.isIOS;

  static Future<void> requestPermission() async {
    if (!_supported) return;
    try {
      if (Platform.isAndroid) {
        await Permission.notification.request();
        return;
      }
      final ios = FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await ios?.requestPermissions(alert: true, badge: false, sound: true);
    } catch (_) {}
  }

  static Future<void> show({
    required String title,
    required String content,
  }) async {
    if (!_supported) return;
    try {
      await CheckSourceNotification.showOneShot(
        id: NotificationId.autoTask,
        title: title,
        body: content,
        details: NotificationDetails(
          android: AndroidNotificationDetails(
            AppConst.channelIdAutoTask,
            AppI18n.t('auto_task_notify_title'),
            channelDescription: AppI18n.t('auto_task_service'),
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            autoCancel: true,
            onlyAlertOnce: false,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: false,
            presentSound: true,
          ),
        ),
      );
    } catch (e) {
      // 通知不可用时不能污染自动任务结果。
      AppLog().put('自动任务通知发送失败: $title', error: e);
    }
  }
}
