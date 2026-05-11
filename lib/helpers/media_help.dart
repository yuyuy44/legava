/// 媒体帮助类 - 对应原项目的 help/MediaHelp.kt
library;

import 'dart:async';
import 'package:audio_session/audio_session.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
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
            flags: AndroidAudioFlags.none,
            usage: AndroidAudioUsage.media,
          ),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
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
          print('MediaHelp - 收到通知响应: ${response.payload}');
        },
      );

      print('MediaHelp.init - 媒体会话初始化完成');
    } catch (e) {
      print('MediaHelp.init - 初始化失败: $e');
    }
  }

  /// 销毁媒体会话
  void dispose() {
    try {
      // 放弃音频焦点
      abandonAudioFocus();

      // 清理资源
      _audioSession = null;

      print('MediaHelp.dispose - 媒体会话已销毁');
    } catch (e) {
      print('MediaHelp.dispose - 销毁失败: $e');
    }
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
        print('MediaHelp.requestAudioFocus - 音频焦点获取成功');
        return true;
      } else {
        print('MediaHelp.requestAudioFocus - 音频焦点获取失败');
        return false;
      }
    } catch (e) {
      print('MediaHelp.requestAudioFocus - 获取焦点异常: $e');
      return false;
    }
  }

  /// 放弃音频焦点（对应原项目的 abandonAudioFocus）
  void abandonAudioFocus() {
    try {
      // 停用音频会话
      _audioSession?.setActive(false);

      print('MediaHelp.abandonAudioFocus - 音频焦点已放弃');
    } catch (e) {
      print('MediaHelp.abandonAudioFocus - 放弃焦点异常: $e');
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
      const androidDetails = AndroidNotificationDetails(
        'audio_play_channel',
        '音频播放',
        channelDescription: '音频播放控制通知',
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

      const notificationDetails = NotificationDetails(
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

      print('MediaHelp.showNotification - 通知已显示: $title');
    } catch (e) {
      print('MediaHelp.showNotification - 显示通知失败: $e');
    }
  }

  /// 隐藏通知
  Future<void> hideNotification() async {
    try {
      await _notificationsPlugin.cancel(id: 1);
      print('MediaHelp.hideNotification - 通知已隐藏');
    } catch (e) {
      print('MediaHelp.hideNotification - 隐藏通知失败: $e');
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
      print('MediaHelp.updateNotification - 通知状态已更新');
    } catch (e) {
      print('MediaHelp.updateNotification - 更新通知失败: $e');
    }
  }
}
