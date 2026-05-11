/// 书籍类型常量 - 对应原 Android 项目的 BookType.kt
///
/// 以二进制位来区分，可能一本书籍包含多个类型
/// 每一位代表一个类型，数值为2的n次方
/// 数值>=8和老版本类型区分开
class BookType {
  /// 8 文本
  static const int text = 8;

  /// 16 更新失败
  static const int updateError = 16;

  /// 32 音频
  static const int audio = 32;

  /// 64 图片
  static const int image = 64;

  /// 128 只提供下载服务的网站
  static const int webFile = 128;

  /// 256 本地
  static const int local = 256;

  /// 512 压缩包 表明书籍文件是从压缩包内解压来的
  static const int archive = 512;

  /// 1024 未正式加入到书架的临时阅读书籍
  static const int notShelf = 1024;

  /// 所有可以从书源转换的书籍类型
  static const int allBookType = text | image | audio | webFile;

  /// 所有本地书籍类型
  static const int allBookTypeLocal = text | image | audio | webFile | local;

  /// 本地书籍书源标志
  static const String localTag = 'loc_book';

  /// 书源已webDav::开头的书籍，可以从webDav更新或重新下载
  static const String webDavTag = 'webDav::';

  /// 检查是否包含指定类型
  static bool hasType(int bookType, int targetType) {
    return (bookType & targetType) > 0;
  }

  /// 添加类型
  static int addType(int bookType, int targetType) {
    return bookType | targetType;
  }

  /// 移除类型
  static int removeType(int bookType, int targetType) {
    return bookType & ~targetType;
  }

  /// 获取类型名称
  static String getTypeName(int type) {
    switch (type) {
      case text:
        return '文本';
      case updateError:
        return '更新失败';
      case audio:
        return '音频';
      case image:
        return '图片';
      case webFile:
        return '网络文件';
      case local:
        return '本地';
      case archive:
        return '压缩包';
      case notShelf:
        return '临时书籍';
      default:
        return '未知类型';
    }
  }
}
