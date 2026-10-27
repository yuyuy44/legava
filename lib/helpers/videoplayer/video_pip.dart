/// 系统级悬浮窗（画中画）
///
/// 两端的实现路径不同：
///
/// | 平台 | 方案 | 要求 |
/// |---|---|---|
/// | Android | 原生 `PictureInPictureParams` + `enterPictureInPictureMode`（本项目 `MainActivity`，通道 `legava/pip`） | API 26+，`android:supportsPictureInPicture="true"` |
/// | iOS | 三方包 [pip_kit]：把屏幕上真实的 `AVPlayerLayer` 交给系统 | iOS 15+，`UIBackgroundModes: audio`，且播放器必须用 `VideoViewType.platformView` 渲染 |
///
/// 为什么 iOS 必须用 platformView：iOS 只允许把 **AVPlayerLayer** 放进画中画窗口，
/// 而 `video_player` 默认用 Flutter texture 渲染（没有 AVPlayerLayer）。
///
/// 其它平台（Windows / macOS / Linux）一律返回 false，页面退回**页内小窗**。
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:pip_kit/pip_kit.dart';

/// 画中画（系统级悬浮窗）
class VideoPip {
  const VideoPip._();

  static const MethodChannel _channel = MethodChannel('legava/pip');
  static const EventChannel _eventChannel = EventChannel('legava/pip/events');

  static bool? _cachedSupported;
  static StreamController<bool>? _iosStateController;

  /// 是否 iOS（只有 iOS 走 pip_kit）
  static bool get _isIos => !kIsWeb && Platform.isIOS;

  /// 当前平台是否支持系统级浮窗
  ///
  /// 通道缺失 / 平台不支持时返回 false，调用方退回页内小窗，不抛异常。
  static Future<bool> isSupported() async {
    if (_isIos) {
      try {
        return await PipController.instance.isSupported();
      } catch (_) {
        return false;
      }
    }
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
    if (_isIos) {
      try {
        return PipController.instance.isOpen;
      } catch (_) {
        return false;
      }
    }
    try {
      return await _channel.invokeMethod<bool>('isInPip') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 进入画中画
  ///
  /// [builder]：iOS 上 `pip_kit` 要求传入**正在屏幕上显示**的播放器 widget
  /// （它会把该 widget 里的 AVPlayerLayer 交给系统），Android 不需要。
  /// [contentSize]：用于计算窗口宽高比。
  ///
  /// 返回是否成功进入；不支持或系统拒绝时返回 false，调用方退回页内小窗。
  static Future<bool> enter({
    WidgetBuilder? builder,
    Size? contentSize,
    int width = 16,
    int height = 9,
  }) async {
    if (_isIos) {
      if (builder == null) return false;
      final pip = PipController.instance;
      if (!await pip.isSupported()) return false;
      try {
        await pip.enter(
          content: PipContent.video(builder),
          options: PipOptions(
            aspectRatio: PipAspectRatio.fromSize(contentSize ?? const Size(16, 9)),
          ),
        );
        return pip.isOpen;
      } catch (_) {
        return false;
      }
    }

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

  /// 退出画中画（iOS 可主动关闭；Android 的系统 PiP 只能由用户关闭）
  static Future<void> exit() async {
    if (!_isIos) return;
    try {
      await PipController.instance.disarm();
    } catch (_) {
      // 忽略：未进入或平台不支持
    }
  }

  /// 画中画状态流（进入 = true，退出 = false）
  static Stream<bool> get stateStream {
    if (_isIos) {
      final existing = _iosStateController;
      if (existing != null) return existing.stream;
      final controller = StreamController<bool>.broadcast();
      _iosStateController = controller;
      PipController.instance.status.addListener(() {
        if (!controller.isClosed) {
          controller.add(PipController.instance.isOpen);
        }
      });
      return controller.stream;
    }
    return _eventChannel.receiveBroadcastStream().map((event) => event == true);
  }

  /// 仅测试用：重置支持性缓存
  static void resetForTest() {
    _cachedSupported = null;
  }
}
