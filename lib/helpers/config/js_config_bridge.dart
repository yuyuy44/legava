/// JS 侧读取本端配置的纯函数（对应上游 `JsExtensions.kt`）
///
/// 上游是 Kotlin 方法直接暴露给 JS：
/// ```
/// @JavascriptInterface fun getReadBookConfig(): String =
///     GSON.toJson(ReadBookConfig.durConfig)
/// @JavascriptInterface fun getThemeMode(): String = AppConfig.themeMode ?: "0"
/// @JavascriptInterface fun getThemeConfig(): String =
///     GSON.toJson(ThemeConfig.getDurConfig(appCtx))
/// ```
/// 本端把这些取值做成可单测的纯函数，再由 `AnalyzeRule` 注册成
/// `javaGetReadBookConfig` / `javaGetThemeMode` / `javaGetThemeConfig`。
///
/// 三者都必须返回**字符串**，与上游一致（JS 拿到后自行 JSON.parse）。
library;

import 'dart:convert';

import 'app_config.dart';
import 'read_book_config.dart';
import 'theme_config.dart';

/// 阅读界面配置（JSON 字符串，对应 `ReadBookConfig.durConfig`）
String jsReadBookConfigJson() {
  try {
    return jsonEncode(ReadBookConfig.durConfig.toJson());
  } catch (_) {
    return '{}';
  }
}

/// 主题模式（"0" 跟随系统 / "1" 日间 / "2" 夜间，对应 `AppConfig.themeMode`）
String jsThemeMode() => AppConfig.instance.themeMode;

/// 主题配置（JSON 字符串）
///
/// 上游返回 `GSON.toJson(ThemeConfig.getDurConfig())`，其 `toMap()` 固定
/// 9 个键：`themeName / isNightTheme / primaryColor / accentColor /
/// backgroundColor / bottomBackground / transparentNavBar /
/// backgroundImgPath / backgroundImgBlur`（后两个可空）。
///
/// 之前这里只给了 3 个自造键，导致 `java.getThemeConfig().primaryColor`
/// 与 `getThemeConfigMap().primaryColor` 都是 undefined，与上游不等价。
/// 颜色取自 AppConfig 当前日夜模式的实际配置，转成上游的 #RRGGBB 形式。
String jsThemeConfigJson() {
  String hex(int argb) =>
      '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  final app = AppConfig.instance;

  // 逐字段兜底：prefs 未初始化（测试、启动早期）时也要返回完整的 9 键，
  // 不能整段 catch 成 '{}' 让书源拿到一个空 Map。
  int color(int Function() read, int fallback) {
    try {
      return read();
    } catch (_) {
      return fallback;
    }
  }

  bool night = false;
  String themeName = 'default';
  try {
    themeName = ThemeConfig.getTheme().name;
    night = ThemeConfig.isDarkTheme();
  } catch (_) {
    // 使用上面的默认值
  }

  return jsonEncode(<String, Object?>{
    'themeName': themeName,
    'isNightTheme': night,
    'primaryColor': hex(color(() => app.colorPrimary, 0xFF795548)),
    'accentColor': hex(color(() => app.colorAccent, 0xFFE53935)),
    'backgroundColor': hex(color(() => app.curBackgroundColor, 0xFFF5F5F5)),
    'bottomBackground':
        hex(color(() => app.curBottomBackgroundColor, 0xFFEEEEEE)),
    'transparentNavBar': false,
    'backgroundImgPath': null,
    'backgroundImgBlur': null,
  });
}
