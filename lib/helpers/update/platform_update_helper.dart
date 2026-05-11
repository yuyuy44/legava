/// 平台更新助手
///
/// 根据不同平台执行不同的更新操作
library;

import 'dart:io';

import '../update/app_update.dart';
import 'android_update_helper.dart';
import 'ios_update_helper.dart';
import 'windows_update_helper.dart';

/// 平台更新助手
class PlatformUpdateHelper {
  /// 处理更新操作
  ///
  /// 根据当前平台执行不同的更新逻辑：
  /// - Android: 下载 APK 并触发安装
  /// - iOS: 跳转到 App Store
  /// - Windows: 下载 EXE/MSI 并提示用户手动安装
  static Future<void> handleUpdate(UpdateInfo updateInfo) async {
    if (Platform.isAndroid) {
      await _handleAndroidUpdate(updateInfo);
    } else if (Platform.isIOS) {
      await _handleIOSUpdate(updateInfo);
    } else if (Platform.isWindows) {
      await _handleWindowsUpdate(updateInfo);
    } else {
      throw Exception('不支持的平台');
    }
  }

  /// Android 更新处理
  static Future<void> _handleAndroidUpdate(UpdateInfo updateInfo) async {
    await AndroidUpdateHelper.downloadAndInstallApk(
      updateInfo.downloadUrl,
      updateInfo.fileName,
    );
  }

  /// iOS 更新处理
  static Future<void> _handleIOSUpdate(UpdateInfo updateInfo) async {
    await IOSUpdateHelper.openAppStore(updateInfo);
  }

  /// Windows 更新处理
  static Future<void> _handleWindowsUpdate(UpdateInfo updateInfo) async {
    await WindowsUpdateHelper.downloadAndGuideInstall(
      updateInfo.downloadUrl,
      updateInfo.fileName,
    );
  }
}
