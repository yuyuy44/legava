
/// 系统息屏时间助手 - 对应原项目 ContextExtensions.sysScreenOffTime
///
/// 跨平台设计：
/// - Android: 通过 MethodChannel 调用 Settings.System.SCREEN_OFF_TIMEOUT 获取系统息屏时间
/// - iOS/Windows: 无对应系统概念，返回 0
///
/// 对应原项目 ContextExtensions.kt L227-234:
/// ```kotlin
/// val Context.sysScreenOffTime: Int
///     get() {
///         return kotlin.runCatching {
///             Settings.System.getInt(contentResolver, Settings.System.SCREEN_OFF_TIMEOUT)
///         }.onFailure {
///             it.printOnDebug()
///         }.getOrDefault(0)
///     }
/// ```
library;

import 'dart:io';

import 'package:flutter/services.dart';

/// 系统息屏时间助手
///
/// 在 Android 平台通过 [MethodChannel] 获取系统息屏时间（毫秒），
/// 用于 ReadBookActivity.screenOffTimerStart 中 `val t = screenTimeOut - sysScreenOffTime` 的计算。
///
/// iOS/Windows 平台无对应系统概念，返回 0（平台限制）。
class ScreenOffTimeHelper {
  ScreenOffTimeHelper._();

  /// 平台方法通道（与 MainActivity.kt 的 CHANNEL 一致）
  static const MethodChannel _channel =
      MethodChannel('com.legado.flutter/platform');

  /// 缓存的系统息屏时间（毫秒）
  static int? _cachedValue;

  /// 是否已完成查询
  static bool _queried = false;

  /// 获取系统息屏时间（毫秒）
  ///
  /// 对应原项目: `Context.sysScreenOffTime`
  ///
  /// - Android: 调用平台代码读取 Settings.System.SCREEN_OFF_TIMEOUT
  /// - iOS/Windows: 返回 0（平台限制，无对应系统概念）
  static Future<int> get sysScreenOffTime async {
    if (_queried) return _cachedValue ?? 0;
    _queried = true;

    if (!Platform.isAndroid) {
      _cachedValue = 0;
      return 0;
    }

    try {
      _cachedValue = await _channel.invokeMethod<int>('getScreenOffTimeout');
    } on PlatformException {
      _cachedValue = 0;
    } on MissingPluginException {
      _cachedValue = 0;
    }
    return _cachedValue ?? 0;
  }

  /// 重置缓存（用于系统设置变更后强制重新查询）
  @pragma('vm:entry-point')
  static void resetCache() {
    _cachedValue = null;
    _queried = false;
  }
}
