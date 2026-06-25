/// 主题配置管理
///
/// 对应原项目: io.legado.app.help.config.ThemeConfig
///
/// 管理应用的主题颜色和样式
library;

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/constants/event_bus.dart';
import 'package:legado_flutter/constants/prefer_key.dart';
import 'package:legado_flutter/constants/theme.dart' as theme_const;
import 'package:legado_flutter/models/book_cover.dart';
import 'app_config.dart';

/// 主题配置管理器（单例）
class ThemeConfig {
  /// 配置文件名（对应原项目的 const val configFileName）
  static const String configFileName = 'themeConfig.json';

  /// 获取配置文件基础目录
  ///
  /// 桌面平台（Windows/Linux/macOS）：使用可执行文件所在目录下的 config 子目录
  /// 移动平台（Android/iOS）：使用应用文档目录下的 legado/config 子目录
  static Future<String> get _configBaseDir async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final executablePath = Platform.resolvedExecutable;
      return path.join(path.dirname(executablePath), 'config');
    } else {
      final appDocDir = await getApplicationDocumentsDirectory();
      return path.join(appDocDir.path, 'legado', 'config');
    }
  }

  /// 配置文件路径（对应原项目的 val configFilePath）
  static String? _configFilePath;
  static Future<String> get configFilePath async {
    if (_configFilePath == null) {
      final baseDir = await _configBaseDir;
      _configFilePath = path.join(baseDir, configFileName);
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

  /// 主色调（对应原项目 md_brown_500 #795548）
  int get primaryColor => _prefs.getInt('primaryColor') ?? 0xFF795548;
  set primaryColor(int value) => _prefs.setInt('primaryColor', value);

  /// 强调色（对应原项目 md_red_600 #E53935）
  int get accentColor => _prefs.getInt('accentColor') ?? 0xFFE53935;
  set accentColor(int value) => _prefs.setInt('accentColor', value);

  // ==================== 浅色主题 ====================

  /// 浅色主题背景色（对应原项目 md_grey_100 #F5F5F5）
  int get lightBackgroundColor =>
      _prefs.getInt('lightBackgroundColor') ?? 0xFFF5F5F5;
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

  /// 深色主题背景色（对应原项目 md_grey_900 #212121）
  int get darkBackgroundColor =>
      _prefs.getInt('darkBackgroundColor') ?? 0xFF212121;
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

  /// 初始化主题配置（对应原项目 ThemeConfig 的 lazy 初始化）
  static Future<void> initConfigs() async {
    try {
      final configPath = await configFilePath;
      final configFile = File(configPath);

      if (await configFile.exists()) {
        final json = await configFile.readAsString();
        final list = jsonDecode(json) as List;
        configList.clear();
        configList.addAll(
          list.map((item) => Config.fromJson(item as Map<String, dynamic>)),
        );
      } else {
        // 使用默认配置（对应原项目 themeConfig.json 中的"默认"主题）
        configList.clear();
        configList.add(Config(
          themeName: '默认',
          isNightTheme: false,
          primaryColor: '#795548',
          accentColor: '#E53935',
          backgroundColor: '#F5F5F5',
          bottomBackground: '#EEEEEE',
        ));
      }
    } catch (_) {
      configList.clear();
      configList.add(Config(
        themeName: '默认',
        isNightTheme: false,
        primaryColor: '#795548',
        accentColor: '#E53935',
        backgroundColor: '#F5F5F5',
        bottomBackground: '#EEEEEE',
      ));
    }
  }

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
      } else {}
    } catch (_) {}
  }

  /// 添加配置（对应原项目 ThemeConfig.addConfig Line 130-142）
  ///
  /// 若配置名称已存在则替换，否则新增并保存
  static void addConfig(Config newConfig) {
    if (!validateConfig(newConfig)) {
      return;
    }
    // 检查是否已存在同名配置
    for (var i = 0; i < configList.length; i++) {
      if (configList[i].themeName == newConfig.themeName) {
        // 替换现有配置（对应原项目 return，不调用 save）
        configList[i] = newConfig;
        return;
      }
    }
    // 添加新配置并保存（对应原项目 configList.add(newConfig); save();）
    configList.add(newConfig);
    save();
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
          }
        }
      }
    } catch (_) {}
  }

  // ==================== 主题应用（对应原项目的 applyDayNight）====================

  /// 获取当前主题（对应原项目 ThemeConfig.getTheme Line 47-51）
  ///
  /// 根据 isEInkMode/isNightTheme 返回对应的主题枚举
  static theme_const.AppTheme getTheme() {
    if (AppConfig.instance.isEInkMode) {
      return theme_const.AppTheme.eInk;
    } else if (AppConfig.instance.isNightTheme) {
      return theme_const.AppTheme.dark;
    } else {
      return theme_const.AppTheme.light;
    }
  }

  /// 判断当前是否为深色主题（对应原项目 ThemeConfig.isDarkTheme Line 53-55）
  static bool isDarkTheme() {
    return getTheme() == theme_const.AppTheme.dark;
  }

  /// 应用日夜主题切换（对应原项目 ThemeConfig.applyDayNight Line 57-62）
  ///
  /// 功能：
  /// 1. 应用主题配置
  /// 2. 初始化夜间模式
  /// 3. 更新默认封面
  /// 4. 发送重建事件
  static void applyDayNight(BuildContext context) {
    // 1. 应用主题配置（对应原项目 Line 58）
    applyTheme(context);

    // 2. 初始化夜间模式（对应原项目 Line 59）
    initNightMode();

    // 3. 更新默认封面（对应原项目 Line 60）
    BookCover.updateDefaultCover(null);

    // 4. 发送重建事件（对应原项目 Line 61）
    postEvent('RECREATE', '');
  }

  /// 初始化时应用主题（对应原项目 ThemeConfig.applyDayNightInit Line 64-67）
  ///
  /// 与 applyDayNight 不同，不发送 RECREATE 事件，不更新封面
  static void applyDayNightInit(BuildContext context) {
    applyTheme(context);
    initNightMode();
  }

  /// 初始化夜间模式（对应原项目 ThemeConfig.initNightMode Line 69-77）
  ///
  /// 对应原项目 AppCompatDelegate.setDefaultNightMode
  /// Flutter 中通过 SystemChrome 设置系统 UI 样式
  static void initNightMode() {
    final isNight = AppConfig.instance.isNightTheme;
    // 对应原项目: AppCompatDelegate.setDefaultNightMode(targetMode)
    // Flutter 等效方案: 通过 SystemChrome 设置系统 UI overlay 样式
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            isNight ? Brightness.light : Brightness.dark,
        systemNavigationBarIconBrightness:
            isNight ? Brightness.light : Brightness.dark,
      ),
    );
  }

  /// 应用主题配置（对应原项目 ThemeConfig.applyTheme Line 242-295）
  ///
  /// 根据 EInk/Night/Day 模式设置主题色，并验证背景色亮度。
  ///
  /// **Flutter 适配说明**：原项目通过 `ThemeStore.editTheme(this).primaryColor(...).apply()`
  /// 将主题色写入 ThemeStore（运行时主题存储）。Flutter 中由 `AppConfig` 担任此角色，
  /// 因此通过 `AppConfig.instance.colorXxx = ...` 写入对应字段。
  static void applyTheme(BuildContext context) {
    if (AppConfig.instance.isEInkMode) {
      // EInk 模式：白色背景，黑色强调色（对应原项目 Line 244-251）
      AppConfig.instance.colorPrimary = 0xFFFFFFFF; // Color.WHITE
      AppConfig.instance.colorAccent = 0xFF000000; // Color.BLACK
      AppConfig.instance.colorBackground = 0xFFFFFFFF; // Color.WHITE
      AppConfig.instance.colorBottomBackground = 0xFFFFFFFF; // Color.WHITE
    } else if (AppConfig.instance.isNightTheme) {
      // 夜间模式（对应原项目 Line 253-272）
      var background = AppConfig.instance.colorBackgroundNight;
      // 对应原项目: if (ColorUtils.isColorLight(background)) { background = default; putPrefInt }
      if (_isColorLight(background)) {
        background = 0xFF212121; // md_grey_900
        AppConfig.instance.colorBackgroundNight = background;
      }
      // primary/accent/bBackground 直接读取（对应原项目 getPrefInt 部分）
      // Flutter 中 AppConfig.instance.colorXxxNight 已经从 prefs 读取，无需额外操作
    } else {
      // 日间模式（对应原项目 Line 274-293）
      var background = AppConfig.instance.colorBackground;
      // 对应原项目: if (!ColorUtils.isColorLight(background)) { background = default; putPrefInt }
      if (!_isColorLight(background)) {
        background = 0xFFF5F5F5; // md_grey_100
        AppConfig.instance.colorBackground = background;
      }
      // primary/accent/bBackground 直接读取（对应原项目 getPrefInt 部分）
      // Flutter 中 AppConfig.instance.colorXxx 已经从 prefs 读取，无需额外操作
    }
  }

  /// 获取背景图片并应用模糊处理（对应原项目 ThemeConfig.getBgImage Line 79-100）
  ///
  /// [context] BuildContext
  /// [metrics] 屏幕尺寸（对应原项目的 DisplayMetrics）
  ///
  /// 返回处理后的 ImageProvider，如果未设置背景图则返回 null
  static Future<ImageProvider?> getBgImage(
    BuildContext context,
    Size metrics,
  ) async {
    // 对应原项目: val bgCfg = when (getTheme()) { ... }
    String? bgImagePath;
    int blurring = 0;

    switch (getTheme()) {
      case theme_const.AppTheme.light:
        bgImagePath = AppConfig.instance.prefs.getString(PreferKey.bgImage);
        blurring =
            AppConfig.instance.prefs.getInt(PreferKey.bgImageBlurring) ?? 0;
        break;
      case theme_const.AppTheme.dark:
        bgImagePath = AppConfig.instance.prefs.getString(PreferKey.bgImageN);
        blurring =
            AppConfig.instance.prefs.getInt(PreferKey.bgImageNBlurring) ?? 0;
        break;
      default:
        // EInk 模式不使用背景图片（对应原项目 else -> null）
        return null;
    }

    // 对应原项目: if (bgCfg.first.isNullOrBlank()) return null
    if (bgImagePath == null || bgImagePath.isEmpty) return null;

    final file = File(bgImagePath);
    if (!await file.exists()) return null;

    final bytes = await file.readAsBytes();

    // 对应原项目: if (bgCfg.second == 0) { return bgImage }
    if (blurring == 0) {
      return MemoryImage(bytes);
    }

    // 对应原项目: return bgImage?.stackBlur(bgCfg.second)
    try {
      final image = img.decodeImage(bytes);
      if (image == null) return MemoryImage(bytes);
      // image 4.x 无 stackBlur，使用 gaussianBlur 替代
      final blurred = img.gaussianBlur(image, radius: blurring);
      final blurredBytes = Uint8List.fromList(img.encodePng(blurred));
      return MemoryImage(blurredBytes);
    } catch (e) {
      // 模糊处理失败，返回原图
      return MemoryImage(bytes);
    }
  }

  /// 保存当前日间主题配置（对应原项目 ThemeConfig.saveDayTheme Line 193-211）
  ///
  /// 从偏好读取当前日间主题颜色，保存到 configList
  static void saveDayTheme(BuildContext context, String name) {
    // 对应原项目: context.getPrefInt(PreferKey.cPrimary, default)
    final primary = AppConfig.instance.colorPrimary;
    final accent = AppConfig.instance.colorAccent;
    final background = AppConfig.instance.colorBackground;
    final bBackground = AppConfig.instance.colorBottomBackground;

    final config = Config(
      themeName: name,
      isNightTheme: false,
      // 对应原项目: primaryColor = "#${primary.hexString}"
      primaryColor: _intToHex(primary),
      accentColor: _intToHex(accent),
      backgroundColor: _intToHex(background),
      bottomBackground: _intToHex(bBackground),
    );
    addConfig(config);
  }

  /// 保存当前夜间主题配置（对应原项目 ThemeConfig.saveNightTheme Line 213-237）
  ///
  /// 从偏好读取当前夜间主题颜色，保存到 configList
  static void saveNightTheme(BuildContext context, String name) {
    // 对应原项目: context.getPrefInt(PreferKey.cNPrimary, default)
    final primary = AppConfig.instance.colorPrimaryNight;
    final accent = AppConfig.instance.colorAccentNight;
    final background = AppConfig.instance.colorBackgroundNight;
    final bBackground = AppConfig.instance.colorBottomBackgroundNight;

    final config = Config(
      themeName: name,
      isNightTheme: true,
      // 对应原项目: primaryColor = "#${primary.hexString}"
      primaryColor: _intToHex(primary),
      accentColor: _intToHex(accent),
      backgroundColor: _intToHex(background),
      bottomBackground: _intToHex(bBackground),
    );
    addConfig(config);
  }

  /// 判断颜色是否为浅色（对应原项目 ColorUtils.isColorLight）
  static bool _isColorLight(int color) {
    final r = (color >> 16) & 0xFF;
    final g = (color >> 8) & 0xFF;
    final b = color & 0xFF;
    // 使用相对亮度公式（与 Android ColorUtils 一致）
    final luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    return luminance > 0.5;
  }

  /// 将整数颜色转换为十六进制字符串（对应原项目 Int.hexString）
  ///
  /// 输入: 0xFF795548
  /// 输出: "#795548"
  static String _intToHex(int color) {
    final rgb = color & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  // ==================== 配置文件管理（对应原项目的 save/delConfig/applyConfig）====================

  /// 保存配置到文件（对应原项目 ThemeConfig.save Line 108-112）
  static Future<void> save() async {
    try {
      final configPath = await configFilePath;
      final configFile = File(configPath);

      // 确保父目录存在
      final configDir = path.dirname(configPath);
      if (!Directory(configDir).existsSync()) {
        Directory(configDir).createSync(recursive: true);
      }

      // 删除旧文件
      if (await configFile.exists()) {
        await configFile.delete();
      }

      // 创建新文件并写入 JSON
      final json = jsonEncode(
        configList.map((config) => config.toJson()).toList(),
      );
      await configFile.writeAsString(json);
    } catch (_) {}
  }

  /// 删除配置（对应原项目 ThemeConfig.delConfig Line 114-117）
  static void delConfig(int index) {
    configList.removeAt(index);
    save();
  }

  /// 添加配置（从 JSON 字符串）（对应原项目 ThemeConfig.addConfig Line 119-128）
  static bool addConfigFromJson(String json) {
    try {
      final trimmed = json.trim();
      final data = jsonDecode(trimmed) as Map<String, dynamic>;
      final config = Config.fromJson(data);

      if (validateConfig(config)) {
        addConfig(config);
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// 验证配置（对应原项目 ThemeConfig.validateConfig Line 144-154）
  ///
  /// 仅验证 4 个颜色字段（primaryColor/accentColor/backgroundColor/bottomBackground）。
  /// 对应原项目:
  /// ```kotlin
  /// try {
  ///     config.primaryColor.toColorInt()
  ///     config.accentColor.toColorInt()
  ///     config.backgroundColor.toColorInt()
  ///     config.bottomBackground.toColorInt()
  ///     return true
  /// } catch (_: Exception) {
  ///     return false
  /// }
  /// ```
  static bool validateConfig(Config config) {
    try {
      int.parse(config.primaryColor.replaceAll('#', '0x'));
      int.parse(config.accentColor.replaceAll('#', '0x'));
      int.parse(config.backgroundColor.replaceAll('#', '0x'));
      int.parse(config.bottomBackground.replaceAll('#', '0x'));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 应用配置（对应原项目 ThemeConfig.applyConfig Line 169-191）
  static void applyConfig(BuildContext context, Config config) {
    try {
      // 解析颜色
      final primary = int.parse(config.primaryColor.replaceAll('#', '0xFF'));
      final accent = int.parse(config.accentColor.replaceAll('#', '0xFF'));
      final background = int.parse(
        config.backgroundColor.replaceAll('#', '0xFF'),
      );
      final bottomBackground = int.parse(
        config.bottomBackground.replaceAll('#', '0xFF'),
      );

      if (config.isNightTheme) {
        // 夜间模式
        AppConfig.instance.colorPrimaryNight = primary;
        AppConfig.instance.colorAccentNight = accent;
        AppConfig.instance.colorBackgroundNight = background;
        AppConfig.instance.colorBottomBackgroundNight = bottomBackground;
      } else {
        // 日间模式
        AppConfig.instance.colorPrimary = primary;
        AppConfig.instance.colorAccent = accent;
        AppConfig.instance.colorBackground = background;
        AppConfig.instance.colorBottomBackground = bottomBackground;
      }

      // 设置夜间模式状态
      AppConfig.instance.isNightTheme = config.isNightTheme;

      // 应用主题变更
      applyDayNight(context);
    } catch (e) {
      AppLog().put('设置主题出错', error: e, toast: true);
    }
  }
}

/// 主题配置数据类 - 对应原项目 ThemeConfig.Config (L313-339)
///
/// 存储单个主题的完整信息。
///
/// **字段对齐**: 仅包含原项目定义的 6 个字段（themeName/isNightTheme/primaryColor/
/// accentColor/backgroundColor/bottomBackground）。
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
      primaryColor: json['primaryColor'] as String? ?? '#795548',
      accentColor: json['accentColor'] as String? ?? '#E53935',
      backgroundColor: json['backgroundColor'] as String? ?? '#F5F5F5',
      bottomBackground: json['bottomBackground'] as String? ?? '#EEEEEE',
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

  /// 对应原项目 hashCode(): GSON.toJson(this).hashCode()
  ///
  /// 原项目使用 JSON 序列化的 hashCode，Flutter 中等效实现为字段拼接的 hashCode。
  @override
  int get hashCode {
    return Object.hash(
      themeName,
      isNightTheme,
      primaryColor,
      accentColor,
      backgroundColor,
      bottomBackground,
    );
  }

  /// 对应原项目 equals(): 仅比较 6 个字段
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
    return 'Config{themeName: $themeName, isNightTheme: $isNightTheme, '
        'primaryColor: $primaryColor, accentColor: $accentColor, '
        'backgroundColor: $backgroundColor, bottomBackground: $bottomBackground}';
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
