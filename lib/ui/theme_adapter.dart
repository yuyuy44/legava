/// 主题适配器 - 将 ThemeConfig 集成到 Flutter Material 主题
///
/// 对应原项目：io.legado.app.help.config.ThemeConfig
///
/// 功能：
/// - 根据 ThemeConfig 配置生成 ThemeData
/// - 支持亮色/暗色模式
/// - 支持自定义主色调
library;

import 'package:flutter/material.dart';
import '../helpers/config/theme_config.dart';

/// 主题适配器
class ThemeAdapter {
  /// 根据 ThemeConfig 生成亮色主题
  static ThemeData get lightTheme {
    final config = ThemeConfig.instance;
    final primaryColor = Color(config.primaryColor);

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: Brightness.light,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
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

  /// 根据 ThemeConfig 生成暗色主题
  static ThemeData get darkTheme {
    final config = ThemeConfig.instance;
    final primaryColor = Color(config.primaryColor);

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: Brightness.dark,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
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

  /// 获取主题模式（对应原项目的 themeMode）
  ///
  /// 返回值：
  /// - ThemeMode.light: 亮色模式
  /// - ThemeMode.dark: 暗色模式
  /// - ThemeMode.system: 跟随系统
  static ThemeMode get themeMode {
    // TODO: 根据 ThemeConfig.themeMode 返回对应的 ThemeMode
    // 当前 ThemeConfig 可能没有 themeMode 字段，需要检查
    return ThemeMode.system;
  }
}
