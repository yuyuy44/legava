/// 其它 App 音频检测
///
/// 用途：iOS 的系统画中画（pip_kit）会激活 `.playback` 音频会话，
/// 这会**打断**用户正在听的音乐/播客；进入前先探测一下，必要时提示用户。
///
/// 各平台能力：
/// - iOS：`AVAudioSession.sharedInstance().isOtherAudioPlaying`（系统公开 API）
///   → 原生通道 `legava/audio`，见 ios/Runner/AppDelegate.swift
/// - Android：`AudioManager.isMusicActive`
///   → 复用已有平台通道 `com.legava.flutter/platform`，见 MainActivity.kt
/// - 其它平台 / 通道缺失：返回 false（不打扰用户，也不阻塞流程）
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';

/// 其它 App 音频守卫
class OtherAudioGuard {
  const OtherAudioGuard._();

  static const MethodChannel androidChannel = MethodChannel(
    'com.legava.flutter/platform',
  );
  static const MethodChannel iosChannel = MethodChannel('legava/audio');

  /// 测试用：强制认为当前是移动端（单测跑在 Windows 上，Platform 判定不可用）
  @visibleForTesting
  static bool debugForceMobile = false;

  /// 测试用：替换实际使用的通道
  @visibleForTesting
  static MethodChannel? debugChannel;

  /// 其它 App 是否正在播放音频
  static Future<bool> isOtherAudioPlaying() async {
    final isMobile =
        debugForceMobile ||
        (!kIsWeb && (Platform.isAndroid || Platform.isIOS));
    if (!isMobile) return false;

    final channel =
        debugChannel ??
        ((!kIsWeb && Platform.isIOS) ? iosChannel : androidChannel);
    try {
      return await channel.invokeMethod<bool>('isOtherAudioPlaying') ?? false;
    } catch (_) {
      // 通道缺失（旧版本/未实现）时按「没有其它音频」处理
      return false;
    }
  }
}
