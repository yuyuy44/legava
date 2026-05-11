/// 主题配置管理
///
/// 对应原项目: io.legado.app.help.config.ThemeConfig
///
/// 管理应用的主题颜色和样式
library;

import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_config.dart';

/// 主题配置管理器（单例）
class ThemeConfig {
  /// 配置文件名（对应原项目的 const val configFileName）
  static const String configFileName = 'themeConfig.json';

  /// 配置文件路径（对应原项目的 val configFilePath）
  static String? _configFilePath;
  static Future<String> get configFilePath async {
    if (_configFilePath == null) {
      final appDocDir = await getApplicationDocumentsDirectory();
      _configFilePath = path.join(
        appDocDir.path,
        'legado',
        'config',
        configFileName,
      );
    }
    return _configFilePath!;
  }

  /// 配置列表（对应原项目的 val configList）
  static final List<Config> configList = [];

  static ThemeConfig? _instance;
  static ThemeConfig get instance => _instance ??= ThemeConfig._();
  factory ThemeConfig() => instance;

  ThemeConfig._();

  SharedPreferences get _prefs => AppConfig.instance.prefs;

  // ==================== 主题色 ====================

  /// 主色调
  int get primaryColor => _prefs.getInt('primaryColor') ?? 0xFF2196F3;
  set primaryColor(int value) => _prefs.setInt('primaryColor', value);

  /// 强调色
  int get accentColor => _prefs.getInt('accentColor') ?? 0xFFFF4081;
  set accentColor(int value) => _prefs.setInt('accentColor', value);

  // ==================== 浅色主题 ====================

  /// 浅色主题背景色
  int get lightBackgroundColor =>
      _prefs.getInt('lightBackgroundColor') ?? 0xFFFFFFFF;
  set lightBackgroundColor(int value) =>
      _prefs.setInt('lightBackgroundColor', value);

  /// 浅色主题文字颜色
  int get lightTextColor => _prefs.getInt('lightTextColor') ?? 0xFF000000;
  set lightTextColor(int value) => _prefs.setInt('lightTextColor', value);

  /// 浅色主题次要文字颜色
  int get lightTextSecondaryColor =>
      _prefs.getInt('lightTextSecondaryColor') ?? 0xFF757575;
  set lightTextSecondaryColor(int value) =>
      _prefs.setInt('lightTextSecondaryColor', value);

  // ==================== 深色主题 ====================

  /// 深色主题背景色
  int get darkBackgroundColor =>
      _prefs.getInt('darkBackgroundColor') ?? 0xFF121212;
  set darkBackgroundColor(int value) =>
      _prefs.setInt('darkBackgroundColor', value);

  /// 深色主题文字颜色
  int get darkTextColor => _prefs.getInt('darkTextColor') ?? 0xFFFFFFFF;
  set darkTextColor(int value) => _prefs.setInt('darkTextColor', value);

  /// 深色主题次要文字颜色
  int get darkTextSecondaryColor =>
      _prefs.getInt('darkTextSecondaryColor') ?? 0xFFB0B0B0;
  set darkTextSecondaryColor(int value) =>
      _prefs.setInt('darkTextSecondaryColor', value);

  // ==================== 墨水屏主题 ====================

  /// 墨水屏背景色
  int get eInkBackgroundColor =>
      _prefs.getInt('eInkBackgroundColor') ?? 0xFFFFFFFF;
  set eInkBackgroundColor(int value) =>
      _prefs.setInt('eInkBackgroundColor', value);

  /// 墨水屏文字颜色
  int get eInkTextColor => _prefs.getInt('eInkTextColor') ?? 0xFF000000;
  set eInkTextColor(int value) => _prefs.setInt('eInkTextColor', value);

  // ==================== 阅读背景预设 ====================

  /// 当前使用的阅读背景索引
  int get readBackgroundIndex => _prefs.getInt('readBackgroundIndex') ?? 0;
  set readBackgroundIndex(int value) =>
      _prefs.setInt('readBackgroundIndex', value);

  /// 阅读背景列表（颜色或图片路径）
  List<String> get readBackgrounds {
    final list = _prefs.getStringList('readBackgrounds');
    if (list != null && list.isNotEmpty) {
      return list;
    }
    // 默认背景
    return [
      '#FFFFFF', // 白色
      '#F5F5DC', // 米色
      '#E8F5E9', // 浅绿
      '#FFF8E1', // 浅黄
      '#E3F2FD', // 浅蓝
      '#FCE4EC', // 浅粉
    ];
  }

  set readBackgrounds(List<String> value) {
    _prefs.setStringList('readBackgrounds', value);
  }

  // ==================== 图标主题 ====================

  /// 是否使用彩色图标
  bool get useColoredIcons => _prefs.getBool('useColoredIcons') ?? true;
  set useColoredIcons(bool value) => _prefs.setBool('useColoredIcons', value);

  /// 图标大小倍数
  double get iconSizeMultiplier =>
      _prefs.getDouble('iconSizeMultiplier') ?? 1.0;
  set iconSizeMultiplier(double value) =>
      _prefs.setDouble('iconSizeMultiplier', value);

  // ==================== 工具方法 ====================

  /// 根据主题模式获取背景色
  int getBackgroundColor(String themeMode) {
    switch (themeMode) {
      case '1': // 浅色
        return lightBackgroundColor;
      case '2': // 深色
        return darkBackgroundColor;
      case '3': // 墨水屏
        return eInkBackgroundColor;
      default: // 跟随系统或其他
        return AppConfig.instance.isNightTheme
            ? darkBackgroundColor
            : lightBackgroundColor;
    }
  }

  /// 根据主题模式获取文字颜色
  int getTextColor(String themeMode) {
    switch (themeMode) {
      case '1': // 浅色
        return lightTextColor;
      case '2': // 深色
        return darkTextColor;
      case '3': // 墨水屏
        return eInkTextColor;
      default: // 跟随系统或其他
        return AppConfig.instance.isNightTheme ? darkTextColor : lightTextColor;
    }
  }

  /// 根据主题模式获取次要文字颜色
  int getTextSecondaryColor(String themeMode) {
    switch (themeMode) {
      case '1': // 浅色
        return lightTextSecondaryColor;
      case '2': // 深色
        return darkTextSecondaryColor;
      case '3': // 墨水屏
        return eInkTextColor.withOpacity(0.7);
      default: // 跟随系统或其他
        return AppConfig.instance.isNightTheme
            ? darkTextSecondaryColor
            : lightTextSecondaryColor;
    }
  }

  /// 重置为默认主题
  Future<void> resetToDefaults() async {
    await _prefs.remove('primaryColor');
    await _prefs.remove('accentColor');
    await _prefs.remove('lightBackgroundColor');
    await _prefs.remove('lightTextColor');
    await _prefs.remove('lightTextSecondaryColor');
    await _prefs.remove('darkBackgroundColor');
    await _prefs.remove('darkTextColor');
    await _prefs.remove('darkTextSecondaryColor');
    await _prefs.remove('eInkBackgroundColor');
    await _prefs.remove('eInkTextColor');
    await _prefs.remove('readBackgroundIndex');
    await _prefs.remove('readBackgrounds');
    await _prefs.remove('useColoredIcons');
    await _prefs.remove('iconSizeMultiplier');
  }

  // ==================== 配置文件管理（对应原项目的 upConfig）====================

  /// 更新配置（对应原项目的 fun upConfig()）
  ///
  /// 从配置文件加载所有主题配置并添加到列表中
  static Future<void> upConfig() async {
    try {
      final configPath = await configFilePath;
      final configFile = File(configPath);

      if (await configFile.exists()) {
        final json = await configFile.readAsString();
        final list = jsonDecode(json) as List;

        for (final item in list) {
          final config = Config.fromJson(item as Map<String, dynamic>);
          addConfig(config);
        }

        print('ThemeConfig.upConfig - 已加载 ${configList.length} 个主题配置');
      } else {
        print('ThemeConfig.upConfig - 配置文件不存在');
      }
    } catch (e) {
      print('ThemeConfig.upConfig - 加载配置出错: $e');
    }
  }

  /// 添加配置（对应原项目的 fun addConfig(newConfig: Config)）
  static void addConfig(Config newConfig) {
    // 检查是否已存在同名配置
    for (var i = 0; i < configList.length; i++) {
      if (configList[i].themeName == newConfig.themeName) {
        // 替换现有配置
        configList[i] = newConfig;
        return;
      }
    }
    // 添加新配置
    configList.add(newConfig);
  }

  /// 清除主题背景图片（对应原项目 ThemeConfig.clearBg Line 297-310）
  ///
  /// 功能：
  /// 1. 获取当前使用的日间/夜间背景图片路径
  /// 2. 删除其他未使用的背景图片
  static Future<void> clearBg() async {
    try {
      final appDocDir = await getApplicationDocumentsDirectory();

      // 1. 清理日间模式背景图片（对应原项目 Line 298-303）
      final bgImagePath = AppConfig.instance.prefs.getString('bgImage');
      final bgImageDir = Directory('${appDocDir.path}/legado/bgImage');

      if (await bgImageDir.exists()) {
        final bgFiles = await bgImageDir.list().toList();
        for (final bgFile in bgFiles) {
          if (bgFile is File && bgFile.path != bgImagePath) {
            await bgFile.delete();
            print('ThemeConfig.clearBg - 删除未使用日间背景: ${bgFile.path}');
          }
        }
      }

      // 2. 清理夜间模式背景图片（对应原项目 Line 304-309）
      final bgImageNPath = AppConfig.instance.prefs.getString('bgImageN');
      final bgImageNDir = Directory('${appDocDir.path}/legado/bgImageN');

      if (await bgImageNDir.exists()) {
        final bgFiles = await bgImageNDir.list().toList();
        for (final bgFile in bgFiles) {
          if (bgFile is File && bgFile.path != bgImageNPath) {
            await bgFile.delete();
            print('ThemeConfig.clearBg - 删除未使用夜间背景: ${bgFile.path}');
          }
        }
      }

      print('ThemeConfig.clearBg - 清理完成');
    } catch (e) {
      print('ThemeConfig.clearBg - 清理失败: $e');
    }
  }
}

/// 主题配置数据类 - 对应原项目 ThemeConfig.Config (L313-339)
///
/// 存储单个主题的完整信息
class Config {
  /// 主题名称
  String themeName;

  /// 是否为夜间主题
  bool isNightTheme;

  /// 主色调（十六进制字符串）
  String primaryColor;

  /// 强调色（十六进制字符串）
  String accentColor;

  /// 背景色（十六进制字符串）
  String backgroundColor;

  /// 底部背景色（十六进制字符串）
  String bottomBackground;

  /// 构造函数
  Config({
    required this.themeName,
    required this.isNightTheme,
    required this.primaryColor,
    required this.accentColor,
    required this.backgroundColor,
    required this.bottomBackground,
  });

  /// 从 JSON 创建实例
  factory Config.fromJson(Map<String, dynamic> json) {
    return Config(
      themeName: json['themeName'] as String? ?? '',
      isNightTheme: json['isNightTheme'] as bool? ?? false,
      primaryColor: json['primaryColor'] as String? ?? '#FF2196F3',
      accentColor: json['accentColor'] as String? ?? '#FFFF4081',
      backgroundColor: json['backgroundColor'] as String? ?? '#FFFFFFFF',
      bottomBackground: json['bottomBackground'] as String? ?? '#FFF5F5F5',
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'themeName': themeName,
      'isNightTheme': isNightTheme,
      'primaryColor': primaryColor,
      'accentColor': accentColor,
      'backgroundColor': backgroundColor,
      'bottomBackground': bottomBackground,
    };
  }

  @override
  int get hashCode {
    return toString().hashCode;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Config) return false;
    return other.themeName == themeName &&
        other.isNightTheme == isNightTheme &&
        other.primaryColor == primaryColor &&
        other.accentColor == accentColor &&
        other.backgroundColor == backgroundColor &&
        other.bottomBackground == bottomBackground;
  }

  @override
  String toString() {
    return 'Config{themeName: $themeName, isNightTheme: $isNightTheme}';
  }
}

/// 扩展方法：颜色透明度
extension ColorOpacity on int {
  /// 设置颜色透明度
  int withOpacity(double opacity) {
    final alpha = (opacity * 255).round().clamp(0, 255);
    return (this & 0x00FFFFFF) | (alpha << 24);
  }
}
