/// 主题适配器 - 将 ThemeConfig 集成到 Flutter Material 主题
///
/// 对应原项目：io.legado.app.help.config.ThemeConfig
///
/// 功能：
/// - 根据 AppConfig 配置生成 ThemeData
/// - 支持亮色/暗色模式
/// - 支持自定义主色调、强调色、背景色、底部背景色
library;

import 'package:flutter/material.dart';
import '../helpers/config/app_config.dart'; // AppConfig

/// 主题适配器
class ThemeAdapter {
  /// 根据 AppConfig 生成亮色主题（对应原项目 ThemeConfig.applyTheme 日间模式）
  static ThemeData get lightTheme {
    final config = AppConfig.instance;
    final primaryColor = Color(config.colorPrimary);
    final accentColor = Color(config.colorAccent);
    final backgroundColor = Color(config.colorBackground);
    final bottomBackground = Color(config.colorBottomBackground);

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: Brightness.light,
        primary: primaryColor,
        secondary: accentColor,
        surface: backgroundColor,
      ),
      scaffoldBackgroundColor: backgroundColor,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: bottomBackground,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: bottomBackground,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
    );
  }

  /// 根据 AppConfig 生成暗色主题（对应原项目 ThemeConfig.applyTheme 夜间模式）
  static ThemeData get darkTheme {
    final config = AppConfig.instance;
    final primaryColor = Color(config.colorPrimaryNight);
    final accentColor = Color(config.colorAccentNight);
    final backgroundColor = Color(config.colorBackgroundNight);
    final bottomBackground = Color(config.colorBottomBackgroundNight);

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: Brightness.dark,
        primary: primaryColor,
        secondary: accentColor,
        surface: backgroundColor,
      ),
      scaffoldBackgroundColor: backgroundColor,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: bottomBackground,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: bottomBackground,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
    );
  }

  /// 获取主题模式（对应原项目 AppConfig.themeMode Line 39 + isNightTheme Line 100-115）
  ///
  /// 返回值：
  /// - ThemeMode.light: 浅色模式（"1"）或墨水屏（"3"）
  /// - ThemeMode.dark: 深色模式（"2"）
  /// - ThemeMode.system: 跟随系统（"0"）
  static ThemeMode get themeMode {
    final mode = AppConfig.instance.themeMode;
    switch (mode) {
      case '0':
        return ThemeMode.system; // 跟随系统
      case '1':
        return ThemeMode.light; // 浅色模式
      case '2':
        return ThemeMode.dark; // 深色模式
      case '3':
        return ThemeMode.light; // 墨水屏（使用浅色背景）
      default:
        return ThemeMode.system; // 默认跟随系统
    }
  }
}
