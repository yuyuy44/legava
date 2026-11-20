/// 媒体按钮监听器 - 对应原项目 MediaButtonReceiver.kt
///
/// Flutter 中使用 audio_service 包处理媒体按钮事件
///
/// 注意：此功能主要适用于 Android/iOS 平台
/// Windows 平台不支持物理媒体按钮
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../helpers/config/app_config.dart';
import '../constants/event_bus.dart';
import '../helpers/lifecycle_help.dart';

/// 媒体按钮事件类型（对应原项目 KeyEvent）
enum MediaButtonType {
  previous, // KEYCODE_MEDIA_PREVIOUS - 上一曲/上一章/上一段
  next, // KEYCODE_MEDIA_NEXT - 下一曲/下一章/下一段
  playPause, // 其他按键 - 播放/暂停朗读
}

/// 媒体按钮监听器
class MediaButtonReceiver {
  static const String tag = 'MediaButtonReceiver';

  /// 媒体按钮事件回调
  static Function(MediaButtonType)? onMediaButtonPressed;

  /// ReadAloud pause 回调（由外部注入）
  static Future<void> Function()? onReadAloudPause;

  /// ReadAloud resume 回调（由外部注入）
  static Future<void> Function()? onReadAloudResume;

  /// AudioPlay pause 回调（由外部注入）
  static Future<void> Function()? onAudioPlayPause;

  /// AudioPlay resume 回调（由外部注入）
  static Future<void> Function()? onAudioPlayResume;

  /// ReadAloud prevParagraph 回调（由外部注入）
  static Future<void> Function()? onReadAloudPrevParagraph;

  /// ReadAloud nextParagraph 回调（由外部注入）
  static Future<void> Function()? onReadAloudNextParagraph;

  /// ReadBook moveToPrevChapter 回调（由外部注入）
  static Future<void> Function(bool)? onReadBookMoveToPrevChapter;

  /// ReadBook moveToNextChapter 回调（由外部注入）
  static Future<void> Function(bool)? onReadBookMoveToNextChapter;

  /// ReadBook readAloud 回调（由外部注入）
  static Future<void> Function()? onReadBookReadAloud;

  /// ReadAloud upReadAloudClass 回调（由外部注入）
  static Future<void> Function()? onReadAloudUpReadAloudClass;

  /// 获取最后阅读书籍的回调（由外部注入）
  static Future<dynamic> Function()? onGetLastReadBook;

  /// ReadBook resetData 回调（由外部注入）
  static Future<void> Function(dynamic)? onReadBookResetData;

  /// ReadBook clearTextChapter 回调（由外部注入）
  static Future<void> Function()? onReadBookClearTextChapter;

  /// ReadBook loadContent 回调（由外部注入）
  static Future<void> Function(bool, VoidCallback)? onReadBookLoadContent;

  /// 检查朗读服务是否正在运行（由外部注入）
  static bool Function()? isReadAloudRunning;

  /// 检查音频播放是否正在运行（由外部注入）
  static bool Function()? isAudioPlayRunning;

  /// 视频播放中（媒体按钮优先分派给视频页）
  static bool Function()? isVideoPlaying;
  /// 视频播放/暂停切换
  static Future<void> Function()? onVideoPlayPause;
  /// 视频上一集/下一集
  static Future<void> Function()? onVideoPrevious;
  static Future<void> Function()? onVideoNext;
  /// 视频停止（退出播放）
  static Future<void> Function()? onVideoStop;

  /// 检查朗读服务是否正在播放（由外部注入）
  static bool Function()? isReadAloudPlaying;

  /// 检查音频播放是否正在播放（由外部注入）
  static bool Function()? isAudioPlayPlaying;

  /// 检查是否有当前书籍（由外部注入）
  static bool Function()? hasCurrentBook;

  /// 处理媒体按钮事件（对应原项目 handleIntent Line 39-71）
  static Future<bool> handleMediaButton(MediaButtonType type) async {
    // 视频播放时媒体按钮优先分派给视频页（避免误触发朗读）
    final inVideo = isVideoPlaying?.call() ?? false;
    if (inVideo) {
      switch (type) {
        case MediaButtonType.previous:
          await onVideoPrevious?.call();
          break;
        case MediaButtonType.next:
          await onVideoNext?.call();
          break;
        case MediaButtonType.playPause:
          await onVideoPlayPause?.call();
          break;
      }
      return true;
    }

    switch (type) {
      case MediaButtonType.previous:
        await _handlePreviousButton();
        break;

      case MediaButtonType.next:
        await _handleNextButton();
        break;

      case MediaButtonType.playPause:
        await readAloud();
        break;
    }

    return true;
  }

  /// 处理上一曲按钮（对应原项目 Line 50-56）
  ///
  /// 对应原项目:
  ///   if (context.getPrefBoolean("mediaButtonPerNext", false)) {
  ///       ReadBook.moveToPrevChapter(true)
  ///   } else {
  ///       ReadAloud.prevParagraph(context)
  ///   }
  ///
  /// 回调未注册时静默返回（避免空指针崩溃）
  static Future<void> _handlePreviousButton() async {
    final config = AppConfig();

    if (config.mediaButtonPerNext) {
      // 切换到上一章（对应原项目 ReadBook.moveToPrevChapter(true)）
      if (onReadBookMoveToPrevChapter != null) {
        await onReadBookMoveToPrevChapter!(true);
      }
    } else {
      // 上一段（对应原项目 ReadAloud.prevParagraph(context)）
      if (onReadAloudPrevParagraph != null) {
        await onReadAloudPrevParagraph!();
      }
    }
  }

  /// 处理下一曲按钮（对应原项目 Line 58-64）
  ///
  /// 回调未注册时静默返回（避免空指针崩溃）
  static Future<void> _handleNextButton() async {
    final config = AppConfig();

    if (config.mediaButtonPerNext) {
      // 切换到下一章（对应原项目 ReadBook.moveToNextChapter(true)）
      if (onReadBookMoveToNextChapter != null) {
        await onReadBookMoveToNextChapter!(true);
      }
    } else {
      // 下一段（对应原项目 ReadAloud.nextParagraph(context)）
      if (onReadAloudNextParagraph != null) {
        await onReadAloudNextParagraph!();
      }
    }
  }

  /// 处理朗读逻辑（对应原项目 readAloud Line 73-118）
  static Future<void> readAloud({bool isMediaKey = true}) async {
    final config = AppConfig();

    // 检查朗读服务是否正在运行
    final isReadAloudRun = isReadAloudRunning?.call() ?? false;
    final isAudioPlayRun = isAudioPlayRunning?.call() ?? false;
    final isReadAloudPlay = isReadAloudPlaying?.call() ?? false;
    final isAudioPlayPlay = isAudioPlayPlaying?.call() ?? false;

    // 1. 检查朗读服务是否正在运行
    if (isReadAloudRun || isAudioPlayRun) {
      // 2. 如果正在播放，则暂停
      if (isReadAloudPlay || isAudioPlayPlay) {
        await _pauseAll();
      } else {
        // 3. 如果已暂停，则恢复
        await _resumeAll();
      }
      return;
    }

    // 4. 如果是媒体键且配置不允许通过媒体键触发朗读，则退出
    if (isMediaKey && !config.readAloudByMediaButton) {
      return;
    }

    // 5. 检查是否有阅读界面或音频播放界面存在
    // 使用 LifecycleHelp 检查活跃路由数量
    final hasAnyActivity = LifecycleHelp().routeSize > 0;

    if (hasAnyActivity) {
      // 6. 如果有界面存在，发送事件通知
      postEvent(EventBus.mediaButton, true);
      return;
    }

    // 7. 检查是否允许在退出时响应媒体键
    final activitySize = LifecycleHelp().routeSize;
    if (!config.mediaButtonOnExit && activitySize == 0 && isMediaKey) {
      return;
    }

    // 8. 启动朗读
    await _startReadAloud();
  }

  /// 暂停所有播放服务
  static Future<void> _pauseAll() async {
    if (onReadAloudPause != null) {
      await onReadAloudPause!();
    }
    if (onAudioPlayPause != null) {
      await onAudioPlayPause!();
    }
  }

  /// 恢复所有播放服务
  static Future<void> _resumeAll() async {
    if (onReadAloudResume != null) {
      await onReadAloudResume!();
    }
    if (onAudioPlayResume != null) {
      await onAudioPlayResume!();
    }
  }

  /// 启动朗读（对应原项目 Line 104-116）
  static Future<void> _startReadAloud() async {
    // 更新朗读引擎类
    if (onReadAloudUpReadAloudClass != null) {
      await onReadAloudUpReadAloudClass!();
    }

    // 检查是否有当前书籍
    final hasBook = hasCurrentBook?.call() ?? false;

    if (hasBook) {
      // 10. 如果有书籍，直接朗读
      if (onReadBookReadAloud != null) {
        await onReadBookReadAloud!();
      }
    } else {
      // 11. 如果没有书籍，加载最后阅读的书籍
      if (onGetLastReadBook != null) {
        final lastReadBook = await onGetLastReadBook!();

        if (lastReadBook != null) {
          // 重置数据
          if (onReadBookResetData != null) {
            await onReadBookResetData!(lastReadBook);
          }

          // 清除文本章节
          if (onReadBookClearTextChapter != null) {
            await onReadBookClearTextChapter!();
          }

          // 加载内容并开始朗读
          if (onReadBookLoadContent != null) {
            await onReadBookLoadContent!(false, () {
              // 加载完成后开始朗读
              if (onReadBookReadAloud != null) {
                unawaited(onReadBookReadAloud!());
              }
            });
          }
        }
      }
    }
  }
}
