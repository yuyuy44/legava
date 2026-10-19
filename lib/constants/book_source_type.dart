/// 书源类型常量 - 对应原 Android 项目的 BookSourceType.kt
library;

import 'package:legava/utils/app_i18n.dart';

class BookSourceType {
  // 0 文本
  static const int defaultType = 0;
  
  // 1 音频
  static const int audio = 1;
  
  // 2 图片
  static const int image = 2;
  
  // 3 文件（只提供下载服务的网站）
  static const int file = 3;

  // 4 视频（对应上游 BookSourceType.video）
  static const int video = 4;

  /// 获取类型描述
  static String getTypeName(int type) {
    switch (type) {
      case defaultType:
        return AppI18n.t('text_type');
      case audio:
        return AppI18n.t('audio');
      case image:
        return AppI18n.t('image_type');
      case file:
        return AppI18n.t('file_type');
      case video:
        return AppI18n.t('video_type');
      default:
        return AppI18n.t('unknown_value');
    }
  }

  /// 检查类型是否有效
  static bool isValidType(int type) {
    return type >= defaultType && type <= video;
  }
}
