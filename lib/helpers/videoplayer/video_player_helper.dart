/// 视频播放器辅助类
///
/// 基于 video_player_media_kit，提供统一的视频/音频播放接口
/// 对应原项目的 help/exoplayer/ExoPlayerHelper.kt
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:video_player/video_player.dart';

/// 视频播放器辅助类
class VideoPlayerHelper {
  /// 创建视频播放器控制器
  ///
  /// [url] 视频URL或本地文件路径
  /// [headers] HTTP请求头（可选）
  ///
  /// 返回: VideoPlayerController实例
  static Future<VideoPlayerController> createController(
    String url, {
    Map<String, String>? headers,
  }) async {
    late VideoPlayerController controller;

    // iOS 必须用 platformView 渲染：系统画中画只能接管真实的 AVPlayerLayer，
    // 而 texture 模式没有 AVPlayerLayer（见 video_pip.dart 的说明）。
    final viewType = (!kIsWeb && Platform.isIOS)
        ? VideoViewType.platformView
        : VideoViewType.textureView;

    if (url.startsWith('http://') || url.startsWith('https://')) {
      // 网络视频
      controller = VideoPlayerController.networkUrl(
        Uri.parse(url),
        httpHeaders: headers ?? {},
        viewType: viewType,
      );
    } else if (url.startsWith('file://')) {
      // 本地文件（file://协议）
      final filePath = Uri.parse(url).toFilePath();
      controller = VideoPlayerController.file(
        File(filePath),
        viewType: viewType,
      );
    } else {
      // 本地文件（直接路径）
      controller = VideoPlayerController.file(File(url), viewType: viewType);
    }

    // 初始化播放器
    await controller.initialize();

    return controller;
  }

  /// 创建音频播放器控制器
  ///
  /// [url] 音频URL或本地文件路径
  ///
  /// 返回: VideoPlayerController实例（用于播放音频）
  static Future<VideoPlayerController> createAudioController(String url) async {
    late VideoPlayerController controller;

    if (url.startsWith('http://') || url.startsWith('https://')) {
      controller = VideoPlayerController.networkUrl(Uri.parse(url));
    } else if (url.startsWith('file://')) {
      final filePath = Uri.parse(url).toFilePath();
      controller = VideoPlayerController.file(File(filePath));
    } else {
      controller = VideoPlayerController.file(File(url));
    }

    await controller.initialize();
    return controller;
  }

  /// 释放播放器资源
  ///
  /// [controller] 要释放的控制器
  static void disposeController(VideoPlayerController controller) {
    unawaited(controller.dispose());
  }

  /// 批量释放多个播放器资源
  ///
  /// [controllers] 控制器列表
  static void disposeControllers(List<VideoPlayerController> controllers) {
    for (final controller in controllers) {
      unawaited(controller.dispose());
    }
  }

  /// 获取视频时长（秒）
  ///
  /// [controller] 播放器控制器
  ///
  /// 返回: 视频时长（秒），如果未初始化返回0
  static double getDuration(VideoPlayerController controller) {
    return controller.value.duration.inSeconds.toDouble();
  }

  /// 获取当前播放位置（秒）
  ///
  /// [controller] 播放器控制器
  ///
  /// 返回: 当前播放位置（秒）
  static double getPosition(VideoPlayerController controller) {
    return controller.value.position.inSeconds.toDouble();
  }

  /// 跳转到指定位置
  ///
  /// [controller] 播放器控制器
  /// [seconds] 目标位置（秒）
  static Future<void> seekTo(
    VideoPlayerController controller,
    double seconds,
  ) async {
    await controller.seekTo(Duration(seconds: seconds.toInt()));
  }

  /// 设置播放速度
  ///
  /// [controller] 播放器控制器
  /// [speed] 播放速度（0.5 - 2.0）
  static Future<void> setPlaybackSpeed(
    VideoPlayerController controller,
    double speed,
  ) async {
    // 限制速度范围
    final clampedSpeed = speed.clamp(0.5, 2.0);
    await controller.setPlaybackSpeed(clampedSpeed);
  }

  /// 设置音量
  ///
  /// [controller] 播放器控制器
  /// [volume] 音量（0.0 - 1.0）
  static Future<void> setVolume(
    VideoPlayerController controller,
    double volume,
  ) async {
    // 限制音量范围
    final clampedVolume = volume.clamp(0.0, 1.0);
    await controller.setVolume(clampedVolume);
  }

  /// 检查是否正在播放
  ///
  /// [controller] 播放器控制器
  ///
  /// 返回: 是否正在播放
  static bool isPlaying(VideoPlayerController controller) {
    return controller.value.isPlaying;
  }

  /// 检查是否已初始化
  ///
  /// [controller] 播放器控制器
  ///
  /// 返回: 是否已初始化
  static bool isInitialized(VideoPlayerController controller) {
    return controller.value.isInitialized;
  }

  /// 获取视频宽高比
  ///
  /// [controller] 播放器控制器
  ///
  /// 返回: 宽高比，如果未初始化返回16/9
  static double getAspectRatio(VideoPlayerController controller) {
    if (!controller.value.isInitialized) {
      return 16 / 9;
    }
    return controller.value.aspectRatio;
  }

  /// 获取视频尺寸
  ///
  /// [controller] 播放器控制器
  ///
  /// 返回: {width: 宽度, height: 高度}
  static Map<String, int> getVideoSize(VideoPlayerController controller) {
    if (!controller.value.isInitialized) {
      return {'width': 0, 'height': 0};
    }

    final aspectRatio = controller.value.aspectRatio;
    // 假设高度为720，计算宽度
    const height = 720;
    final width = (height * aspectRatio).round();

    return {'width': width, 'height': height};
  }
}
