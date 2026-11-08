/// 主题自定义颜色的读写映射
///
/// 原项目 `ThemeConfigFragment` 的日/夜间各有 4 个颜色入口：主色调、强调色、
/// 背景色、底部操作栏颜色。此前本端用 `(isPrimary, isBackground)` 两个 bool
/// 组合表达，只有 3 个分支，导致「强调色」和「主色调」都落到 colorPrimary，
/// `colorAccent` / `colorAccentNight` 永远无法通过 UI 修改。
///
/// 改为显式枚举 + 纯函数：UI 只负责传目标，读写与文案映射集中在这里，
/// 既能单元测试 8 种组合，也不会再出现组合歧义。
library;

import 'package:legava/helpers/config/app_config.dart';

/// 可自定义的主题颜色目标
enum ThemeColorTarget {
  primary,
  accent,
  background,
  bottomBar,
}

/// 读取指定目标在当前日/夜间模式下的颜色值
int readThemeColor(ThemeColorTarget target, {required bool isNight}) {
  final config = AppConfig.instance;
  if (isNight) {
    switch (target) {
      case ThemeColorTarget.primary:
        return config.colorPrimaryNight;
      case ThemeColorTarget.accent:
        return config.colorAccentNight;
      case ThemeColorTarget.background:
        return config.colorBackgroundNight;
      case ThemeColorTarget.bottomBar:
        return config.colorBottomBackgroundNight;
    }
  }
  switch (target) {
    case ThemeColorTarget.primary:
      return config.colorPrimary;
    case ThemeColorTarget.accent:
      return config.colorAccent;
    case ThemeColorTarget.background:
      return config.colorBackground;
    case ThemeColorTarget.bottomBar:
      return config.colorBottomBackground;
  }
}

/// 保存指定目标在当前日/夜间模式下的颜色值
void saveThemeColor(
  ThemeColorTarget target, {
  required bool isNight,
  required int value,
}) {
  final config = AppConfig.instance;
  if (isNight) {
    switch (target) {
      case ThemeColorTarget.primary:
        config.colorPrimaryNight = value;
        break;
      case ThemeColorTarget.accent:
        config.colorAccentNight = value;
        break;
      case ThemeColorTarget.background:
        config.colorBackgroundNight = value;
        break;
      case ThemeColorTarget.bottomBar:
        config.colorBottomBackgroundNight = value;
        break;
    }
    return;
  }
  switch (target) {
    case ThemeColorTarget.primary:
      config.colorPrimary = value;
      break;
    case ThemeColorTarget.accent:
      config.colorAccent = value;
      break;
    case ThemeColorTarget.background:
      config.colorBackground = value;
      break;
    case ThemeColorTarget.bottomBar:
      config.colorBottomBackground = value;
      break;
  }
}

/// 颜色选择器对话框标题对应的 i18n key
String themeColorTitleKey(ThemeColorTarget target, {required bool isNight}) {
  switch (target) {
    case ThemeColorTarget.primary:
      return isNight ? 'night_primary_color' : 'day_primary_color';
    case ThemeColorTarget.accent:
      return isNight ? 'night_accent_color' : 'day_accent_color';
    case ThemeColorTarget.background:
      return isNight ? 'night_background_color' : 'day_background_color';
    case ThemeColorTarget.bottomBar:
      return isNight ? 'night_bottom_bar_color' : 'day_bottom_bar_color';
  }
}
