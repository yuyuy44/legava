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
/// 上游返回 `ThemeConfig.getDurConfig()`（按当前日夜模式取的那套主题）。
/// 本端主题配置是「按模式分档」的模型，这里给出与上游语义对齐的最小集合：
/// 当前主题名、是否深色、以及强调色/背景色，供书源自适应配色。
String jsThemeConfigJson() {
  try {
    return jsonEncode(<String, Object?>{
      'theme': ThemeConfig.getTheme().name,
      'isDarkTheme': ThemeConfig.isDarkTheme(),
      'isEInkMode': AppConfig.instance.isEInkMode,
    });
  } catch (_) {
    return '{}';
  }
}
