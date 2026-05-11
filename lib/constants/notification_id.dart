/// 通知ID常量 - 对应原 Android 项目的 NotificationId.kt
///
/// 通知ID不能重复，统一规划通知ID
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

  /// 下载
  static const int download = 10000;

  /// 导出书籍
  static const int exportBook = 201;

  /// 获取通知ID名称
  static String getIdName(int id) {
    switch (id) {
      case readAloudService:
        return '朗读服务';
      case audioPlayService:
        return '音频播放服务';
      case cacheBookService:
        return '缓存书籍服务';
      case exportBookService:
        return '导出书籍服务';
      case webService:
        return 'Web服务';
      case downloadService:
        return '下载服务';
      case checkSourceService:
        return '校验书源服务';
      case download:
        return '下载';
      case exportBook:
        return '导出书籍';
      default:
        return '未知通知';
    }
  }
}
