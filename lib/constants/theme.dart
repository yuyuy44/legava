/// 主题枚举 - 对应原 Android 项目的 Theme.kt
library;

import 'package:legava_flutter/utils/app_i18n.dart';

enum AppTheme {
  /// 深色主题
  dark,
  
  /// 浅色主题
  light,
  
  /// 自动（跟随系统）
  auto,
  
  /// 透明主题
  transparent,
  
  /// 墨水屏主题
  eInk;

  /// 获取主题名称
  String get name {
    switch (this) {
      case AppTheme.dark:
        return AppI18n.t('theme_dark');
      case AppTheme.light:
        return AppI18n.t('theme_light');
      case AppTheme.auto:
        return AppI18n.t('theme_auto');
      case AppTheme.transparent:
        return AppI18n.t('theme_transparent');
      case AppTheme.eInk:
        return AppI18n.t('theme_e_ink');
    }
  }

  /// 是否为深色主题
  bool get isDark => this == AppTheme.dark;

  /// 是否为浅色主题
  bool get isLight => this == AppTheme.light;

  /// 是否为自动主题
  bool get isAuto => this == AppTheme.auto;

  /// 是否为墨水屏主题
  bool get isEInk => this == AppTheme.eInk;

  /// 从字符串解析主题
  static AppTheme fromString(String value) {
    switch (value.toLowerCase()) {
      case 'dark':
        return AppTheme.dark;
      case 'light':
        return AppTheme.light;
      case 'auto':
        return AppTheme.auto;
      case 'transparent':
        return AppTheme.transparent;
      case 'eink':
        return AppTheme.eInk;
      default:
        return AppTheme.auto;
    }
  }

  /// 转换为字符串
  String toValue() {
    switch (this) {
      case AppTheme.dark:
        return 'dark';
      case AppTheme.light:
        return 'light';
      case AppTheme.auto:
        return 'auto';
      case AppTheme.transparent:
        return 'transparent';
      case AppTheme.eInk:
        return 'eink';
    }
  }
}
