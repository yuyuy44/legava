/// Intent 帮助类 - 对应原 Android 项目的 help/IntentHelp.kt
///
/// 提供跨平台的 Intent/URL 打开功能，支持：
/// - 打开浏览器（所有平台）
/// - 打开 TTS 设置（仅 Android）
/// - 打开未知来源安装设置（仅 Android）
///
/// **注意**: iOS 和 Windows 不支持系统设置跳转功能
library;

import 'dart:io' show Platform;
import 'package:url_launcher/url_launcher.dart';

// Android 平台专用
import 'package:android_intent_plus/android_intent.dart';

/// Intent 帮助类
class IntentHelp {
  /// 私有构造函数（单例模式）
  IntentHelp._();

  /// 单例实例
  static final IntentHelp instance = IntentHelp._();

  // ==================== 浏览器打开功能 ====================

  /// 打开浏览器访问指定 URL
  ///
  /// 对应原项目: IntentHelp.getBrowserIntent() L13-25
  ///
  /// [url] 要访问的 URL
  /// 返回: 是否成功打开
  static Future<bool> openBrowser(String url) async {
    try {
      final uri = Uri.parse(url);

      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication, // 使用外部浏览器
        );
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // ==================== TTS 设置跳转 ====================

  /// 打开 TTS 设置页面
  ///
  /// 对应原项目: IntentHelp.openTTSSetting() L27-37
  ///
  /// **平台支持**:
  /// - ✅ Android: 支持
  /// - ❌ iOS: 不支持（无 TTS 设置页面）
  /// - ❌ Windows: 不支持（无 TTS 设置页面）
  ///
  /// 返回: 是否成功打开
  static Future<bool> openTtsSetting() async {
    if (!Platform.isAndroid) {
      return false;
    }

    try {
      const intent = AndroidIntent(action: 'com.android.settings.TTS_SETTINGS');
      await intent.launch();
      return true;
    } catch (e) {
      return false;
    }
  }

  // ==================== 未知来源安装设置跳转 ====================

  /// 打开未知来源应用安装设置页面
  ///
  /// 对应原项目: IntentHelp.toInstallUnknown() L39-48
  ///
  /// **平台支持**:
  /// - ✅ Android: 支持
  /// - ❌ iOS: 不支持（无此概念）
  /// - ❌ Windows: 不支持（无此概念）
  ///
  /// 返回: 是否成功打开
  static Future<bool> openInstallUnknownSetting() async {
    if (!Platform.isAndroid) {
      return false;
    }

    try {
      const intent = AndroidIntent(
        action: 'android.settings.MANAGE_UNKNOWN_APP_SOURCES',
      );
      await intent.launch();
      return true;
    } catch (e) {
      return false;
    }
  }
}
