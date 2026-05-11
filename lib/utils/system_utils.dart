import 'dart:io';
import 'package:flutter/foundation.dart';

/// 系统信息工具类 - 对应原 Android 项目的 SystemUtils.kt
///
/// 提供平台、设备、系统版本等信息
class SystemUtils {
  /// 获取当前平台名称
  static String get platformName {
    if (kIsWeb) return 'Web';
    if (Platform.isWindows) return 'Windows';
    if (Platform.isMacOS) return 'macOS';
    if (Platform.isLinux) return 'Linux';
    if (Platform.isAndroid) return 'Android';
    if (Platform.isIOS) return 'iOS';
    return 'Unknown';
  }

  /// 是否为移动平台
  static bool get isMobile {
    return Platform.isAndroid || Platform.isIOS;
  }

  /// 是否为桌面平台
  static bool get isDesktop {
    return Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  }

  /// 是否为 Web 平台
  static bool get isWeb => kIsWeb;

  /// 获取操作系统版本
  static String get osVersion {
    try {
      return Platform.operatingSystemVersion;
    } catch (e) {
      return 'Unknown';
    }
  }

  /// 获取本地化信息
  static String get locale {
    try {
      return Platform.localeName;
    } catch (e) {
      return 'en_US';
    }
  }

  /// 获取环境变量
  static String? getEnv(String key) {
    try {
      return Platform.environment[key];
    } catch (e) {
      return null;
    }
  }

  /// 获取用户主目录
  static String? get homeDirectory {
    try {
      return Platform.environment['HOME'] ??
          Platform.environment['USERPROFILE'];
    } catch (e) {
      return null;
    }
  }

  /// 获取临时目录
  static String? get tempDirectory {
    try {
      if (Platform.isWindows) {
        return Platform.environment['TEMP'];
      } else {
        return '/tmp';
      }
    } catch (e) {
      return null;
    }
  }

  /// 检查网络连接
  static Future<bool> hasInternetConnection() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// 获取内存使用情况（简化版）
  static Map<String, int> getMemoryInfo() {
    // Dart VM 内存信息
    return {
      'used': 0, // 需要更复杂的实现
      'total': 0,
    };
  }

  /// 检查是否为调试模式
  static bool get isDebugMode => kDebugMode;

  /// 检查是否为发布模式
  static bool get isReleaseMode => kReleaseMode;

  /// 检查是否为 Profile 模式
  static bool get isProfileMode => kProfileMode;

  /// 获取应用启动时间戳
  static DateTime get appStartTime => DateTime.now();

  /// 获取屏幕密度信息（需要 Flutter context）
  static String getScreenDensityDescription(double devicePixelRatio) {
    if (devicePixelRatio <= 1.0) return 'ldpi';
    if (devicePixelRatio <= 1.5) return 'mdpi';
    if (devicePixelRatio <= 2.0) return 'hdpi';
    if (devicePixelRatio <= 3.0) return 'xhdpi';
    if (devicePixelRatio <= 4.0) return 'xxhdpi';
    return 'xxxhdpi';
  }

  /// 检查是否为平板设备（对应原项目 Context.isPad Line 396）
  ///
  /// Android 使用 SCREENLAYOUT_SIZE_LARGE 判断（最小宽度 >= 600dp）
  /// Flutter 中通过屏幕宽度（逻辑像素）判断
  ///
  /// [width] 屏幕宽度（逻辑像素）
  /// [height] 屏幕高度（逻辑像素）
  static bool isTablet(double width, double height) {
    // 通常平板的最小宽度为 600dp
    // 这里使用 600 逻辑像素作为阈值
    final shortestSide = width < height ? width : height;
    return shortestSide >= 600;
  }
}
