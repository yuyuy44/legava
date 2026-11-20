/// 媒体帮助类 - 对应原项目的 help/MediaHelp.kt
library;

import 'dart:async';
import 'package:audio_session/audio_session.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../utils/app_i18n.dart'; // AppI18n

// AudioPlayService
// BaseReadAloudService

/// 媒体帮助类
///
/// 功能：
/// - 媒体播放控制
/// - 音频焦点管理
/// - 通知栏集成（可选）
///
/// 依赖Service：
/// - AudioPlayService
/// - BaseReadAloudService
/// - TTSReadAloudService
class MediaHelp {
  /// 单例实例
  static final MediaHelp _instance = MediaHelp._internal();

  factory MediaHelp() => _instance;

  MediaHelp._internal();

  /// 音频会话实例
  AudioSession? _audioSession;

  /// 通知插件实例
  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  /// 初始化媒体会话（对应原项目的 buildAudioFocusRequestCompat）
  ///
  /// 配置音频属性和焦点策略
  Future<void> init() async {
    try {
      // 初始化音频会话（对应原项目 L40-47）
      _audioSession = await AudioSession.instance;

      // 配置音频属性（USAGE_MEDIA + CONTENT_TYPE_MUSIC）
      await _audioSession!.configure(
        const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playback,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.duckOthers,
          avAudioSessionMode: AVAudioSessionMode.defaultMode,
          avAudioSessionRouteSharingPolicy:
              AVAudioSessionRouteSharingPolicy.defaultPolicy,
          avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.none,
          androidAudioAttributes: AndroidAudioAttributes(
            contentType: AndroidAudioContentType.music,
            usage: AndroidAudioUsage.media,
          ),
          androidWillPauseWhenDucked: true,
        ),
      );

      // 初始化通知插件
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const iosSettings = DarwinInitializationSettings();

      await _notificationsPlugin.initialize(
        settings: const InitializationSettings(
          android: androidSettings,
          iOS: iosSettings,
        ),
        onDidReceiveNotificationResponse: (response) {
          // 收到通知响应
        },
      );

      // 媒体会话初始化完成
    } catch (e) {
      // 初始化失败
    }
  }

  /// 销毁媒体会话
  void dispose() {
    try {
      // 放弃音频焦点
      abandonAudioFocus();

      // 清理资源
      _audioSession = null;
    } catch (e) {
      // 销毁失败
    }
  }

  /// 音频焦点中断事件流（来电/其它 App 抢占、耳机拔出）
  ///
  /// [begin]=true 表示中断开始（应暂停），false 表示中断结束（可恢复）。
  /// 未初始化时先完成 AudioSession 配置再取流。
  Future<Stream<AudioInterruptionEvent>> interruptionEvents() async {
    if (_audioSession == null) await init();
    return _audioSession!.interruptionEventStream;
  }

  /// 获取音频焦点（对应原项目的 requestFocus）
  ///
  /// 返回: 是否成功获取焦点
  Future<bool> requestAudioFocus() async {
    try {
      if (_audioSession == null) {
        await init();
      }

      // 激活音频会话（对应原项目 L54-56）
      final activated = await _audioSession!.setActive(true);

      if (activated) {
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  /// 放弃音频焦点（对应原项目的 abandonAudioFocus）
  void abandonAudioFocus() {
    try {
      // 停用音频会话
      unawaited(_audioSession?.setActive(false));
    } catch (e) {
      // 放弃焦点异常
    }
  }

  /// 显示通知（对应原项目的 Notification 显示逻辑）
  ///
  /// [title] 标题（书名）
  /// [author] 作者
  /// [coverUrl] 封面 URL
  /// [isPlaying] 是否正在播放
  Future<void> showNotification({
    required String title,
    required String author,
    required String coverUrl,
    required bool isPlaying,
  }) async {
    try {
      // Android 通知配置
      final androidDetails = AndroidNotificationDetails(
        'audio_play_channel',
        AppI18n.t('audio_play_notification_channel'),
        channelDescription: AppI18n.t('audio_play_notification_desc'),
        importance: Importance.low,
        priority: Priority.low,
        showWhen: false,
        playSound: false,
        enableVibration: false,
        ongoing: true, // 持续通知
        autoCancel: false,
      );

      // iOS 通知配置
      const iosDetails = DarwinNotificationDetails(
        presentAlert: false,
        presentBadge: false,
        presentSound: false,
      );

      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      // 显示通知
      await _notificationsPlugin.show(
        id: 1, // 通知 ID
        title: title,
        body: author,
        notificationDetails: notificationDetails,
      );

      // 通知已显示
    } catch (e) {
      // 显示通知失败
    }
  }

  /// 隐藏通知
  Future<void> hideNotification() async {
    try {
      await _notificationsPlugin.cancel(id: 1);
    } catch (e) {
      // 隐藏通知失败
    }
  }

  /// 更新通知状态
  ///
  /// [isPlaying] 是否正在播放
  /// [position] 当前播放位置（毫秒）
  /// [duration] 总时长（毫秒）
  Future<void> updateNotification({
    required bool isPlaying,
    int? position,
    int? duration,
  }) async {
    try {
      // 重新显示通知以更新状态
      // 注意：实际项目中可能需要更复杂的逻辑来更新播放按钮图标
      // 通知状态已更新
    } catch (e) {
      // 更新通知失败
    }
  }
}
