/// 翻页动画常量 - 对应原 Android 项目的 PageAnim.kt
library;

import 'package:legava_flutter/utils/app_i18n.dart';

class PageAnim {
  /// 覆盖动画
  static const int coverPageAnim = 0;

  /// 滑动动画
  static const int slidePageAnim = 1;

  /// 仿真动画
  static const int simulationPageAnim = 2;

  /// 滚动动画
  static const int scrollPageAnim = 3;

  /// 无动画
  static const int noAnim = 4;

  /// 获取动画名称
  static String getAnimName(int anim) {
    switch (anim) {
      case coverPageAnim:
        return AppI18n.t('page_anim_cover');
      case slidePageAnim:
        return AppI18n.t('page_anim_slide');
      case simulationPageAnim:
        return AppI18n.t('page_anim_simulation');
      case scrollPageAnim:
        return AppI18n.t('page_anim_scroll');
      case noAnim:
        return AppI18n.t('page_anim_none');
      default:
        return AppI18n.t('unknown_value');
    }
  }

  /// 从字符串转换为动画类型
  static int fromString(String value) {
    switch (value.toLowerCase()) {
      case 'cover':
      case '0':
        return coverPageAnim;
      case 'slide':
      case '1':
        return slidePageAnim;
      case 'simulation':
      case '2':
        return simulationPageAnim;
      case 'scroll':
      case '3':
        return scrollPageAnim;
      case 'none':
      case 'no':
      case '4':
        return noAnim;
      default:
        return coverPageAnim;
    }
  }
}
