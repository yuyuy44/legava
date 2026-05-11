/// 书源类型常量 - 对应原 Android 项目的 BookSourceType.kt
class BookSourceType {
  // 0 文本
  static const int defaultType = 0;
  
  // 1 音频
  static const int audio = 1;
  
  // 2 图片
  static const int image = 2;
  
  // 3 文件（只提供下载服务的网站）
  static const int file = 3;

  /// 获取类型描述
  static String getTypeName(int type) {
    switch (type) {
      case defaultType:
        return '文本';
      case audio:
        return '音频';
      case image:
        return '图片';
      case file:
        return '文件';
      default:
        return '未知';
    }
  }

  /// 检查类型是否有效
  static bool isValidType(int type) {
    return type >= defaultType && type <= file;
  }
}
