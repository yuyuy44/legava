/// 通知ID常量 - 对应原 Android 项目的 NotificationId.kt
///
/// 通知ID不能重复，统一规划通知ID
library;

import 'package:legava/utils/app_i18n.dart';

class NotificationId {
  /// 朗读服务
  static const int readAloudService = 101;

  /// 音频播放服务
  static const int audioPlayService = 102;

  /// 缓存书籍服务
  static const int cacheBookService = 103;

  /// 导出书籍服务
  static const int exportBookService = 104;

  /// Web服务
  static const int webService = 105;

  /// 下载服务
  static const int downloadService = 106;

  /// 校验书源服务
  static const int checkSourceService = 107;

  /// 定时任务通知
  static const int autoTask = 108;

  /// 下载
  static const int download = 10000;

  /// 导出书籍
  static const int exportBook = 201;

  /// 获取通知ID名称
  static String getIdName(int id) {
    switch (id) {
      case readAloudService:
        return AppI18n.t('read_aloud_service');
      case audioPlayService:
        return AppI18n.t('audio_play_service');
      case cacheBookService:
        return AppI18n.t('cache_book_service');
      case exportBookService:
        return AppI18n.t('export_book_service');
      case webService:
        return AppI18n.t('web_service');
      case downloadService:
        return AppI18n.t('download_service');
      case checkSourceService:
        return AppI18n.t('check_source_service');
      case autoTask:
        return AppI18n.t('auto_task_service');
      case download:
        return AppI18n.t('action_download');
      case exportBook:
        return AppI18n.t('export_book');
      default:
        return AppI18n.t('unknown_notification');
    }
  }
}
