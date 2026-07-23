/// 状态常量 - 对应原 Android 项目的 Status.kt
///
/// 用于播放、朗读等状态管理
library;

import 'package:legava_flutter/utils/app_i18n.dart';

class Status {
  // 停止
  static const int stop = 0;
  
  // 播放
  static const int play = 1;
  
  // 暂停
  static const int pause = 3;

  /// 获取状态描述
  static String getStatusName(int status) {
    switch (status) {
      case stop:
        return AppI18n.t('stop');
      case play:
        return AppI18n.t('audio_play');
      case pause:
        return AppI18n.t('pause');
      default:
        return AppI18n.t('unknown_value');
    }
  }

  /// 检查是否为播放状态
  static bool isPlaying(int status) {
    return status == play;
  }

  /// 检查是否为暂停状态
  static bool isPaused(int status) {
    return status == pause;
  }

  /// 检查是否为停止状态
  static bool isStopped(int status) {
    return status == stop;
  }
}
