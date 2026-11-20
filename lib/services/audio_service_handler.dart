/// 媒体按钮处理器 - 集成 audio_service 支持物理媒体按钮
///
/// 对应原项目 BaseReadAloudService.kt 和 AudioPlayService.kt 的 MediaSession 功能
///
/// 功能：
/// 1. 监听耳机按键等物理媒体按钮
/// 2. 处理播放/暂停、上一曲/下一曲事件
/// 3. 显示系统通知栏控件
/// 4. 与 MediaButtonReceiver 桥接
library;

import 'package:audio_service/audio_service.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/utils/app_i18n.dart';

import '../receivers/media_button_receiver.dart';
import 'dart:async';
// ReadAloudNotifier
import '../services/tts_read_aloud_service.dart'; // TtsReadAloudService

// ReadBookNotifier

/// 音频服务处理器
class LegavaAudioHandler extends BaseAudioHandler {
  /// ReadBookNotifier 引用（用于跳转功能）
  static dynamic _readBookNotifier;

  /// 设置 ReadBookNotifier 引用
  ///
  /// 在应用初始化后调用，用于实现 seek() 跳转功能
  static void setReadBookNotifier(dynamic notifier) {
    _readBookNotifier = notifier;
    AppLog().put('ReadBookNotifier 引用已设置');
  }

  /// 已初始化的单例（供视频页等模块更新通知，无需重复 init）
  static LegavaAudioHandler? _instance;
  static LegavaAudioHandler? get instance => _instance;

  /// 初始化音频服务
  static Future<LegavaAudioHandler> init() async {
    final handler = await AudioService.init(
      builder: () => LegavaAudioHandler(),
      config: AudioServiceConfig(
        androidNotificationChannelId: 'xy.legava.reader.channel.audio',
        androidNotificationChannelName: AppI18n.t('audio_read_aloud_channel'),
        androidShowNotificationBadge: true,
        // iOS 配置
        androidStopForegroundOnPause: false, // 暂停时保持前台服务
      ),
    );
    _instance = handler;
    return handler;
  }

  @override
  Future<void> play() async {
    AppLog().put('play() - 播放');

    // 更新播放状态
    updatePlaybackState(isPlaying: true);

    // 视频播放中：分派给视频页恢复播放（而不是触发朗读）
    if (MediaButtonReceiver.isVideoPlaying?.call() ?? false) {
      await MediaButtonReceiver.onVideoPlayPause?.call();
      return;
    }

    // 调用 MediaButtonReceiver 处理播放逻辑
    await MediaButtonReceiver.readAloud(isMediaKey: false);
  }

  @override
  Future<void> pause() async {
    AppLog().put('pause() - 暂停');

    // 更新播放状态
    updatePlaybackState();

    // 通过 MediaButtonReceiver 处理暂停逻辑
    await MediaButtonReceiver.handleMediaButton(MediaButtonType.playPause);
  }

  @override
  Future<void> skipToNext() async {
    AppLog().put('skipToNext() - 下一曲');

    // 通过 MediaButtonReceiver 处理下一曲逻辑
    await MediaButtonReceiver.handleMediaButton(MediaButtonType.next);
  }

  @override
  Future<void> skipToPrevious() async {
    AppLog().put('skipToPrevious() - 上一曲');

    // 通过 MediaButtonReceiver 处理上一曲逻辑
    await MediaButtonReceiver.handleMediaButton(MediaButtonType.previous);
  }

  @override
  Future<void> stop() async {
    AppLog().put('stop() - 停止');

    // 更新播放状态
    updatePlaybackState();

    // 视频播放中：退出视频播放（不误停 TTS）
    if (MediaButtonReceiver.isVideoPlaying?.call() ?? false) {
      await MediaButtonReceiver.onVideoStop?.call();
      await super.stop();
      return;
    }

    // 停止 TTS 朗读服务（对应原项目 stopSelf()）
    final ttsService = TtsReadAloudService();
    await ttsService.stopTts();

    AppLog().put('TTS 朗读服务已停止');

    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    AppLog().put('seek() - 跳转到 $position');

    // 检查 ReadBookNotifier 是否已设置
    if (_readBookNotifier == null) {
      AppLog().put('seek() - ReadBookNotifier 未设置，无法跳转');
      playbackState.add(playbackState.value.copyWith(updatePosition: position));
      await super.seek(position);
      return;
    }

    try {
      // 估算每段语音时长（假设正常语速下每秒朗读 3.5 个字符，每页平均 500 字符）
      const charsPerPage = 500;
      const charsPerSecond = 3.5;

      // 获取当前语速（默认为 1.0）
      final currentSpeed = playbackState.value.speed;

      // 计算目标页面索引
      final seconds = position.inSeconds;
      final estimatedPageIndex =
          (seconds * charsPerSecond * currentSpeed / charsPerPage).round();

      AppLog().put(
        'seek() - 估算页面索引: $estimatedPageIndex (时长: ${seconds}s, 语速: $currentSpeed)',
      );

      // 调用 ReadBookNotifier.skipToPage()
      // 使用 dynamic 类型，在运行时调用方法
      _readBookNotifier.skipToPage(
        estimatedPageIndex,
        success: () {
          AppLog().put('seek() - 跳转成功');
        },
      );

      // 更新播放状态
      playbackState.add(playbackState.value.copyWith(updatePosition: position));
    } catch (e) {
      AppLog().put('seek() - 跳转失败', error: e);
      playbackState.add(playbackState.value.copyWith(updatePosition: position));
    }

    await super.seek(position);
  }

  @override
  Future<void> setSpeed(double speed) async {
    AppLog().put('setSpeed() - 设置速度 $speed');

    // 调整 TTS 语速（对应原项目 upSpeechRate()）
    final ttsService = TtsReadAloudService();
    await ttsService.setSpeechRate(speed);

    AppLog().put('TTS 语速已调整为 $speed');

    playbackState.add(playbackState.value.copyWith(speed: speed));

    await super.setSpeed(speed);
  }

  /// 更新播放状态（对应原项目 upMediaSessionPlaybackState）
  void updatePlaybackState({
    bool isPlaying = false,
    Duration position = Duration.zero,
    Duration bufferedPosition = Duration.zero,
    double speed = 1.0,
  }) {
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (isPlaying) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: AudioProcessingState.ready,
        playing: isPlaying,
        updatePosition: position,
        bufferedPosition: bufferedPosition,
        speed: speed,
        queueIndex: 0,
      ),
    );
  }

  /// 更新媒体项（显示在通知栏，对应原项目 upMediaMetadata）
  @override
  Future<void> updateMediaItem(MediaItem item) async {
    mediaItem.add(item);
  }

  /// 便捷方法：更新朗读通知（对应原项目 upReadAloudNotification）
  void updateReadAloudNotification({
    required String bookName,
    required String chapterTitle,
    bool isPlaying = false,
    Duration position = Duration.zero,
  }) {
    // 更新媒体项
    unawaited(
      updateMediaItem(
        MediaItem(
          id: 'read_aloud',
          title: chapterTitle,
          artist: bookName,
          album: AppI18n.t('audio_read_aloud_album'),
        ),
      ),
    );

    // 更新播放状态
    updatePlaybackState(isPlaying: isPlaying, position: position);
  }

  /// 便捷方法：更新音频播放通知（对应原项目 upAudioPlayNotification）
  void updateAudioPlayNotification({
    required String bookName,
    required String audioTitle,
    bool isPlaying = false,
    Duration position = Duration.zero,
    Duration duration = Duration.zero,
  }) {
    // 更新媒体项
    unawaited(
      updateMediaItem(
        MediaItem(
          id: 'audio_play',
          title: audioTitle,
          artist: bookName,
          album: AppI18n.t('audio_play_album'),
          duration: duration.inMilliseconds > 0 ? duration : null,
        ),
      ),
    );

    // 更新播放状态
    updatePlaybackState(isPlaying: isPlaying, position: position);
  }

  /// 更新视频播放通知（对应上游 VideoPlayService 的 MediaSession/通知栏）
  ///
  /// 复用同一个 audio_service 前台服务：视频播放时媒体按钮会由
  /// MediaButtonReceiver 分派给视频页，不会误触发朗读。
  void updateVideoNotification({
    required String title,
    String? artist,
    bool isPlaying = false,
    Duration position = Duration.zero,
    Duration duration = Duration.zero,
  }) {
    unawaited(
      updateMediaItem(
        MediaItem(
          id: 'video_play',
          title: title,
          artist: artist ?? '',
          album: AppI18n.t('video_play'),
          duration: duration.inMilliseconds > 0 ? duration : null,
        ),
      ),
    );
    updatePlaybackState(
      isPlaying: isPlaying,
      position: position,
      bufferedPosition: duration,
    );
  }
}
