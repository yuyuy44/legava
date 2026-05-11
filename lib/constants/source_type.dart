/// 源类型常量 - 对应原 Android 项目的 SourceType.kt
class SourceType {
  /// 书源
  static const int book = 0;

  /// RSS源
  static const int rss = 1;

  /// 获取源类型名称
  static String getTypeName(int type) {
    switch (type) {
      case book:
        return '书源';
      case rss:
        return 'RSS源';
      default:
        return '未知类型';
    }
  }

  /// 从字符串转换为源类型
  static int fromString(String value) {
    switch (value.toLowerCase()) {
      case 'book':
      case '0':
        return book;
      case 'rss':
      case '1':
        return rss;
      default:
        return book;
    }
  }
}
