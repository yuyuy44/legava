import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// 系统信息工具类 - 对应原 Android 项目的 SystemUtils.kt
///
/// 提供平台、设备、系统版本等信息
class SystemUtils {
  /// 平台通道名称（与 MainActivity.kt 中保持一致）
  static const MethodChannel _platformChannel = MethodChannel(
    'com.legava.flutter/platform',
  );

  /// Android SDK 版本号缓存（对应原项目 Build.VERSION.SDK_INT）
  ///
  /// 在 [initAndroidSdkInt] 中初始化，非 Android 平台为 null。
  static int? _androidSdkInt;

  /// 获取 Android SDK 版本号（对应原项目 Build.VERSION.SDK_INT）
  ///
  /// 需先调用 [initAndroidSdkInt] 初始化。非 Android 平台返回 null。
  static int? get androidSdkInt => _androidSdkInt;

  /// 初始化 Android SDK 版本号（应在 main 中调用）
  ///
  /// 对应原项目可直接同步访问 `Build.VERSION.SDK_INT`，
  /// Flutter 中需通过 `device_info_plus` 异步获取，因此缓存供后续同步访问。
  static Future<void> initAndroidSdkInt() async {
    if (!Platform.isAndroid) return;
    try {
      final deviceInfo = await DeviceInfoPlugin().androidInfo;
      _androidSdkInt = deviceInfo.version.sdkInt;
    } catch (e) {
      _androidSdkInt = null;
    }
  }

  /// 是否为 Android 8.x（API 26-27）
  ///
  /// 对应原项目: `Build.VERSION.SDK_INT in 26..27`
  /// 用于 Android 8.0/8.1 的特殊渲染 bug 处理（U+00A0 替换为空格）。
  static bool get isAndroid8 {
    final sdkInt = _androidSdkInt;
    return sdkInt != null && sdkInt >= 26 && sdkInt <= 27;
  }

  /// 获取当前平台名称
  static String get platformName {
    if (kIsWeb) return 'Web';
    if (Platform.isWindows) return 'Windows';
    if (Platform.isMacOS) return 'macOS';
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
    return Platform.isWindows || Platform.isMacOS;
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
  /// 大屏双栏策略（对应上游 AdaptivePanePolicy.kt：600×480dp，阅读正文保持全屏）
  static bool isTwoPane(bool enabled, double width, double height) =>
      enabled && width >= 600 && height >= 480;

  static bool isTablet(double width, double height) {
    // 通常平板的最小宽度为 600dp
    // 这里使用 600 逻辑像素作为阈值
    final shortestSide = width < height ? width : height;
    return shortestSide >= 600;
  }

  /// 请求加入电池优化白名单（对应原项目 SystemUtils.ignoreBatteryOptimization）
  ///
  /// 原项目通过 PowerManager.isIgnoringBatteryOptimizations 判断当前 APP
  /// 是否已加入电池优化白名单，若未加入则弹出系统设置对话框
  /// （Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS）。
  ///
  /// Flutter 中通过平台通道调用 Android 原生 API 实现。
  ///
  /// **平台差异**：
  /// - Android: 完整实现
  /// - iOS/Windows: 电池优化为 Android 特有功能，直接返回
  static Future<void> ignoreBatteryOptimization() async {
    if (!Platform.isAndroid) return;
    try {
      await _platformChannel.invokeMethod<bool>('ignoreBatteryOptimization');
    } catch (e) {
      // 调用失败时忽略，避免影响主流程
    }
  }

  /// 检测屏幕是否亮起（对应原项目 SystemUtils.isScreenOn）
  ///
  /// 原项目通过 DisplayManager 获取所有 Display，判断是否存在非 STATE_OFF 的屏幕。
  ///
  /// Flutter 中通过平台通道调用 Android 原生 API 实现。
  ///
  /// **平台差异**：
  /// - Android: 通过平台通道调用 DisplayManager 精确检测
  /// - iOS: 平台限制，无法直接获取屏幕开关状态，返回 true
  ///   平台限制：iOS 平台屏幕亮灭检测受系统限制，暂无可靠 API
  /// - Windows/Desktop: 桌面端应用运行时屏幕默认亮起，返回 true
  static Future<bool> isScreenOn() async {
    if (!Platform.isAndroid) {
      // 平台限制：iOS 平台屏幕亮灭检测受系统限制，暂无可靠 API；桌面端默认返回 true
      return true;
    }
    try {
      final result =
          await _platformChannel.invokeMethod<bool>('isScreenOn') ?? true;
      return result;
    } catch (e) {
      return true;
    }
  }

  /// 获取指定路径所在分区的可用空间（字节）
  ///
  /// 对应原项目 `File.usableSpace`。局域网备份必须在写文件**之前**确认空间
  /// 足够——等到写一半才失败时，明文备份可能已经落到磁盘上了。
  ///
  /// **平台差异**：
  /// - Android: 通过平台通道调用 StatFs（MainActivity.getFreeSpace）
  /// - 其它平台: 原生侧未实现，返回 null
  ///
  /// 返回 null 表示「查不到」。调用方必须**跳过检查**，绝不能当成 0 处理：
  /// 那会被判成空间不足，功能在这些平台上直接不可用。
  static Future<int?> freeSpaceBytes(String path) async {
    if (!Platform.isAndroid) return null;
    try {
      return await _platformChannel.invokeMethod<int>(
        'getFreeSpace',
        <String, Object?>{'path': path},
      );
    } catch (e) {
      // 原生侧未实现或调用失败
      return null;
    }
  }

  /// 屏幕像素宽度（对应原项目 SystemUtils.screenWidthPx）
  ///
  /// 原项目使用 appCtx.resources.displayMetrics.widthPixels 获取物理像素宽度。
  /// Flutter 中使用 MediaQuery 获取逻辑尺寸后乘以 devicePixelRatio 得到物理像素。
  ///
  /// [context] BuildContext，用于获取 MediaQuery 数据
  static double screenWidthPx(BuildContext context) {
    final mq = MediaQuery.of(context);
    return mq.size.width * mq.devicePixelRatio;
  }

  /// 屏幕像素高度（对应原项目 SystemUtils.screenHeightPx）
  ///
  /// 原项目使用 appCtx.resources.displayMetrics.heightPixels 获取物理像素高度。
  /// Flutter 中使用 MediaQuery 获取逻辑尺寸后乘以 devicePixelRatio 得到物理像素。
  ///
  /// [context] BuildContext，用于获取 MediaQuery 数据
  static double screenHeightPx(BuildContext context) {
    final mq = MediaQuery.of(context);
    return mq.size.height * mq.devicePixelRatio;
  }
}
