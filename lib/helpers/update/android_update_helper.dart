/// Android 更新助手
///
/// 对应原项目: DownloadService + openFileUri
///
/// 功能：
/// - 下载 APK 文件
/// - 通过系统通知显示下载进度
/// - 下载完成后触发安装
/// - 支持取消下载
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../constants/app_const.dart';
import '../../constants/app_log.dart';
import '../../constants/notification_id.dart';
import '../../utils/app_i18n.dart';
import '../http/http_helper.dart';

/// Android 更新助手
///
/// 对应原项目 io.legado.app.service.DownloadService:
/// - 启动下载（Download.start）
/// - 通过系统通知显示下载进度（upDownloadNotification）
/// - 下载完成后自动触发安装（successDownload + openDownload + openFileUri）
/// - 支持取消下载（removeDownload）
class AndroidUpdateHelper {
  /// 下载进度流（用于通知 UI）
  static final StreamController<double> _progressController =
      StreamController<double>.broadcast();

  /// 获取下载进度流
  ///
  /// 返回: 0.0 - 1.0 的进度值
  static Stream<double> get progressStream => _progressController.stream;

  /// 当前下载的取消令牌（null 表示无下载进行中）
  ///
  /// 对应原项目 DownloadService.removeDownload 调用 downloadManager.remove(downloadId)
  static CancelToken? _cancelToken;

  /// 通知插件实例
  ///
  /// 对应原项目 splitties.systemservices.notificationManager
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  /// 通知插件是否已初始化
  static bool _notificationsInitialized = false;

  /// 上次通知进度（用于节流，避免频繁通知更新）
  static double _lastProgress = 0;

  /// 下载并安装 APK
  ///
  /// 对应原项目流程:
  /// 1. Download.start() - 启动下载
  /// 2. DownloadService - 后台下载
  /// 3. successDownload() - 下载成功
  /// 4. openDownload() - 打开文件
  /// 5. openFileUri() - 触发安装
  static Future<void> downloadAndInstallApk(String url, String fileName) async {
    // 步骤 1: 请求安装权限
    final hasPermission = await _requestInstallPermission();
    if (!hasPermission) {
      throw Exception(AppI18n.t('please_grant_storage_permission'));
    }

    // 步骤 2: 初始化通知插件
    await _initNotifications();

    // 步骤 3: 创建取消令牌（用于支持取消下载）
    _cancelToken = CancelToken();

    try {
      // 步骤 4: 下载 APK（同时更新系统通知进度）
      final filePath = await _downloadApk(url, fileName);

      // 步骤 5: 下载完成，更新通知
      await _showDownloadNotification(
        fileName: fileName,
        statusText: AppI18n.t('download_success'),
        progress: 1.0,
        indeterminate: false,
      );

      // 步骤 6: 触发安装
      await _installApk(filePath);

      // 步骤 7: 安装器已启动，取消通知
      await _cancelNotification();
    } catch (e) {
      // 下载失败或取消，更新通知显示错误状态
      await _showDownloadNotification(
        fileName: fileName,
        statusText: e is DioException && e.type == DioExceptionType.cancel
            ? AppI18n.t('cancel')
            : AppI18n.t('download_error'),
        progress: null,
        indeterminate: false,
      );
      rethrow;
    } finally {
      _cancelToken = null;
    }
  }

  /// 取消当前下载
  ///
  /// 对应原项目 DownloadService.removeDownload(downloadId):
  /// ```kotlin
  /// private fun removeDownload(downloadId: Long) {
  ///     if (!completeDownloads.contains(downloadId)) {
  ///         downloadManager.remove(downloadId)
  ///     }
  ///     downloads.remove(downloadId)
  ///     ...
  /// }
  /// ```
  static void cancelDownload() {
    _cancelToken?.cancel();
    _cancelToken = null;
  }

  /// 请求安装权限
  ///
  /// 对应原项目: AndroidManifest.xml 中的 REQUEST_INSTALL_PACKAGES 权限
  static Future<bool> _requestInstallPermission() async {
    final status = await Permission.requestInstallPackages.request();
    return status.isGranted;
  }

  /// 下载 APK
  ///
  /// 对应原项目: DownloadManager.Request + enqueue()
  static Future<String> _downloadApk(String url, String fileName) async {
    try {
      // 获取外部存储目录（对应原项目 Environment.DIRECTORY_DOWNLOADS）
      final dir = await getExternalStorageDirectory();
      if (dir == null) {
        throw Exception(AppI18n.t('non_update_url'));
      }

      final filePath = '${dir.path}/$fileName';

      // 显示初始下载通知（对应原项目 upDownloadNotification）
      await _showDownloadNotification(
        fileName: fileName,
        statusText: AppI18n.t('wait_download'),
        progress: 0,
        indeterminate: true,
      );

      // 使用 Dio 下载文件（对应原项目 downloadManager.enqueue）
      final dio = HttpHelper().dio;
      await dio.download(
        url,
        filePath,
        cancelToken: _cancelToken,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            final progress = received / total;
            // 通过 Stream 通知 UI 更新进度
            _progressController.add(progress);

            // 更新系统通知进度（对应原项目 upDownloadNotification 中的 setProgress）
            // 节流：避免过于频繁的通知更新（仅整数百分比变化时更新）
            final percent = (progress * 100).toInt();
            final lastPercent = (_lastProgress * 100).toInt();
            if (percent != lastPercent) {
              _lastProgress = progress;
              unawaited(
                _showDownloadNotification(
                  fileName: fileName,
                  statusText: AppI18n.t('downloading'),
                  progress: progress,
                  indeterminate: false,
                  receivedBytes: received,
                  totalBytes: total,
                ),
              );
            }
          }
        },
      );

      // 下载完成，重置进度缓存
      _lastProgress = 0;

      // APK 下载完成
      return filePath;
    } catch (e) {
      throw Exception('${AppI18n.t('download_error')}: $e');
    }
  }

  /// 安装 APK
  ///
  /// 对应原项目: openFileUri() + Intent.ACTION_VIEW
  ///
  /// Flutter 优化：使用 open_file 4.0.0 包自动处理 Android 7.0+ FileProvider content Uri，
  /// 替代原项目手动构造 Intent + Uri.file 的方式（在 Android 7.0+ 上 file scheme 会触发 FileUriExposedException）。
  /// open_file 内部注册了自己的 FileProvider（authority: ${applicationId}.fileProvider.com.crazecoder.openfile），
  /// 自动通过 FileProvider.getUriForFile() 获取 content Uri 并设置 Intent.FLAG_GRANT_READ_URI_PERMISSION。
  static Future<void> _installApk(String filePath) async {
    try {
      // 使用 open_file 触发安装（对应原项目 openFileUri + Intent.ACTION_VIEW）
      // open_file 会自动处理:
      // - Android 7.0+: 通过 FileProvider 获取 content Uri
      // - Android 7.0 以下: 使用 Uri.fromFile
      // - 设置 FLAG_ACTIVITY_NEW_TASK
      // - 设置 FLAG_GRANT_READ_URI_PERMISSION
      final result = await OpenFile.open(
        filePath,
        type: 'application/vnd.android.package-archive', // APK MIME 类型
      );

      // 检查打开结果（对应原项目 toastOnUi 错误提示）
      if (result.type != ResultType.done) {
        final errorMsg = result.message;
        AppLog().put(
          '${AppI18n.t('download_error')}: $errorMsg',
          error: Exception(errorMsg),
        );
        throw Exception('${AppI18n.t('download_error')}: $errorMsg');
      }
    } catch (e) {
      AppLog().put('${AppI18n.t('download_error')}: $e', error: e);
      throw Exception('${AppI18n.t('download_error')}: $e');
    }
  }

  /// 初始化通知插件
  ///
  /// 对应原项目: DownloadService 继承 BaseService，自动初始化通知渠道
  static Future<void> _initNotifications() async {
    if (_notificationsInitialized) return;

    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const iosSettings = DarwinInitializationSettings();

      await _notificationsPlugin.initialize(
        settings: const InitializationSettings(
          android: androidSettings,
          iOS: iosSettings,
        ),
      );

      // 创建下载通知渠道（对应原项目 AppConst.channelIdDownload）
      // flutter_local_notifications 22.x 自动创建渠道，无需手动 createNotificationChannel

      _notificationsInitialized = true;
    } catch (e) {
      // 初始化失败不影响下载流程，仅记录日志
      AppLog().put('下载通知初始化失败: $e');
    }
  }

  /// 显示/更新下载通知
  ///
  /// 对应原项目 DownloadService.upDownloadNotification:
  /// ```kotlin
  /// val notificationBuilder = NotificationCompat.Builder(this, AppConst.channelIdDownload)
  ///     .setSmallIcon(R.drawable.ic_download)
  ///     .setSubText(getString(R.string.action_download))
  ///     .setContentTitle(content)
  ///     .setOnlyAlertOnce(true)
  ///     .setProgress(max, progress, false)
  ///     .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
  ///     .setGroup(groupKey)
  ///     .setWhen(startTime)
  /// ```
  static Future<void> _showDownloadNotification({
    required String fileName,
    required String statusText,
    required double? progress,
    required bool indeterminate,
    int? receivedBytes,
    int? totalBytes,
  }) async {
    try {
      // 构造通知内容（对应原项目 "${downloadInfo.fileName} $status"）
      final contentTitle = '$fileName $statusText';

      // 构造进度文本（对应原项目 R.string.download_count = "已下载 %1$d/%2$d"）
      String? body;
      if (receivedBytes != null && totalBytes != null && totalBytes > 0) {
        body = I18nFmt.downloadCount(receivedBytes, totalBytes);
      }

      // 计算进度值（flutter_local_notifications 22.x 要求 progress/maxProgress 非空 int）
      int progressInt = 0;
      int maxInt = 100;
      bool showProgress = progress != null && !indeterminate;
      if (showProgress) {
        progressInt = (progress * 100).round();
      }

      final androidDetails = AndroidNotificationDetails(
        AppConst.channelIdDownload,
        AppI18n.t('action_download'),
        channelDescription: AppI18n.t('download'),
        importance: Importance.low,
        priority: Priority.low,
        showWhen: false,
        playSound: false,
        enableVibration: false,
        ongoing: true, // 持续通知（对应原项目 setOngoing）
        autoCancel: false,
        onlyAlertOnce: true, // 仅警告一次（对应原项目 setOnlyAlertOnce）
        visibility: NotificationVisibility
            .public, // 公开可见（对应原项目 setVisibility(VISIBILITY_PUBLIC)）
        indeterminate: indeterminate,
        progress: progressInt,
        maxProgress: maxInt,
        showProgress: showProgress || indeterminate,
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: false,
        presentBadge: false,
        presentSound: false,
      );

      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notificationsPlugin.show(
        id: NotificationId.download,
        title: contentTitle,
        body: body,
        notificationDetails: notificationDetails,
      );
    } catch (e) {
      // 通知更新失败不影响下载流程，仅记录日志
      AppLog().put('下载通知更新失败: $e');
    }
  }

  /// 取消下载通知
  ///
  /// 对应原项目 notificationManager.cancel(downloadId.toInt())
  static Future<void> _cancelNotification() async {
    try {
      await _notificationsPlugin.cancel(id: NotificationId.download);
    } catch (_) {
      // 静默处理
    }
  }
}
