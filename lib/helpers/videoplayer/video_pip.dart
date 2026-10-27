/// 系统级悬浮窗（画中画）- 对应上游的浮窗播放能力
///
/// 平台能力差异：
/// - **Android**：原生 `PictureInPictureParams` + `enterPictureInPictureMode`，
///   效果就是「浮在其它 App 之上继续播放」，无需悬浮窗权限。
///   （上游 legado 用 Service + SYSTEM_ALERT_WINDOW 自绘浮窗；Flutter 的
///   video 纹理搬不进原生浮窗，PiP 是等价且更省事的方案。）
/// - **iOS**：系统 PiP 需要 `AVPictureInPictureController` + `AVPlayerLayer`，
///   `video_player` 不暴露该能力；pub 上的 `fl_pip` 作者自述 iOS 后台会黑屏。
///   因此 iOS / 桌面端统一退回**页内小窗**（见 video_mini_window.dart）。
///
/// 通道：
/// - MethodChannel `legava/pip`：`isSupported` / `isInPip` / `enter{width,height}`
/// - EventChannel `legava/pip/events`：进入/退出画中画时推 `bool`
library;

import 'dart:async';

import 'package:flutter/services.dart';

/// 画中画（系统级悬浮窗）
class VideoPip {
  const VideoPip._();

  static const MethodChannel _channel = MethodChannel('legava/pip');
  static const EventChannel _eventChannel = EventChannel('legava/pip/events');

  static bool? _cachedSupported;

  /// 当前平台是否支持系统级浮窗（仅在 Android 8.0+ 且设备声明该特性时为真）
  ///
  /// 通道缺失（iOS / 桌面 / 单测环境）视为不支持，不抛异常。
  static Future<bool> isSupported() async {
    final cached = _cachedSupported;
    if (cached != null) return cached;
    try {
      final result = await _channel.invokeMethod<bool>('isSupported');
      return _cachedSupported = result ?? false;
    } catch (_) {
      return _cachedSupported = false;
    }
  }

  /// 是否正处于画中画
  static Future<bool> isInPip() async {
    try {
      return await _channel.invokeMethod<bool>('isInPip') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 进入画中画（[width]/[height] 用于设置窗口宽高比）
  ///
  /// 返回是否成功进入；不支持或系统拒绝时返回 false，调用方可退回页内小窗。
  static Future<bool> enter({int width = 16, int height = 9}) async {
    if (!await isSupported()) return false;
    try {
      return await _channel.invokeMethod<bool>('enter', {
            'width': width <= 0 ? 16 : width,
            'height': height <= 0 ? 9 : height,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// 画中画状态流（进入 = true，退出 = false）
  static Stream<bool> get stateStream {
    return _eventChannel.receiveBroadcastStream().map((event) => event == true);
  }

  /// 仅测试用：重置支持性缓存
  static void resetForTest() {
    _cachedSupported = null;
  }
}
