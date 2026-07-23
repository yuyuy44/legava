/// 源类型常量 - 对应原 Android 项目的 SourceType.kt
library;

import 'package:legava_flutter/utils/app_i18n.dart';

class SourceType {
  /// 书源
  static const int book = 0;

  /// 订阅源
  static const int rss = 1;

  /// 获取源类型名称
  static String getTypeName(int type) {
    switch (type) {
      case book:
        return AppI18n.t('book_source');
      case rss:
        return AppI18n.t('rss_source');
      default:
        return AppI18n.t('unknown_type');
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
