/// 书籍类型常量 - 对应原 Android 项目的 BookType.kt
///
/// 以二进制位来区分，可能一本书籍包含多个类型
/// 每一位代表一个类型，数值为2的n次方
/// 数值>=8和老版本类型区分开
library;

import 'package:legava/utils/app_i18n.dart';

class BookType {
  /// 4 视频（对应上游 BookType.video）
  static const int video = 4;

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
  static const int allBookType = video | text | image | audio | webFile;

  /// 所有本地书籍类型
  static const int allBookTypeLocal =
      video | text | image | audio | webFile | local;

  /// 书单导入中（上游 BookType.importing = 2048）
  static const int importing = 2048;

  /// 书单导入失败（上游 BookType.importFailed = 4096）
  static const int importFailed = 4096;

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
      case video:
        return AppI18n.t('video_type');
      case text:
        return AppI18n.t('text_type');
      case updateError:
        return AppI18n.t('update_book_fail');
      case audio:
        return AppI18n.t('audio');
      case image:
        return AppI18n.t('image_type');
      case webFile:
        return AppI18n.t('network_file');
      case local:
        return AppI18n.t('local');
      case archive:
        return AppI18n.t('archive');
      case notShelf:
        return AppI18n.t('temp_book');
      default:
        return AppI18n.t('unknown_type');
    }
  }
}
