/// Android 更新助手
///
/// 对应原项目: DownloadService + openFileUri
library;

import 'dart:async';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';

/// Android 更新助手
class AndroidUpdateHelper {
  /// 下载进度流（用于通知 UI）
  static final StreamController<double> _progressController =
      StreamController<double>.broadcast();

  /// 获取下载进度流
  ///
  /// 返回: 0.0 - 1.0 的进度值
  static Stream<double> get progressStream => _progressController.stream;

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
      throw Exception('需要安装未知来源应用的权限');
    }

    // 步骤 2: 下载 APK
    final filePath = await _downloadApk(url, fileName);

    // 步骤 3: 触发安装
    await _installApk(filePath);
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
        throw Exception('无法获取存储目录');
      }

      final filePath = '${dir.path}/$fileName';

      // 使用 Dio 下载文件（对应原项目 downloadManager.enqueue）
      final dio = Dio();
      await dio.download(
        url,
        filePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            final progress = received / total;
            // 通过 Stream 通知 UI 更新进度
            _progressController.add(progress);
            print('下载进度: ${(progress * 100).toStringAsFixed(0)}%');
          }
        },
      );

      print('APK 下载完成: $filePath');
      return filePath;
    } catch (e) {
      throw Exception('APK 下载失败: $e');
    }
  }

  /// 安装 APK
  ///
  /// 对应原项目: openFileUri() + Intent.ACTION_VIEW
  static Future<void> _installApk(String filePath) async {
    try {
      // 使用 android_intent_plus 触发安装（对应原项目 openFileUri）
      final intent = AndroidIntent(
        action: 'action_view',
        data: Uri.file(filePath).toString(),
        type: 'application/vnd.android.package-archive', // APK MIME 类型
        flags: [Flag.FLAG_ACTIVITY_NEW_TASK],
      );

      await intent.launch();
    } catch (e) {
      throw Exception('APK 安装失败: $e');
    }
  }
}
