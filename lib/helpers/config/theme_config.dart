/// 主题配置管理
///
/// 对应原项目: io.legado.app.help.config.ThemeConfig
///
/// 管理应用的主题颜色和样式
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/constants/theme.dart' as theme_const;
import 'package:legava/models/book_cover.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/utils/app_paths.dart'; // AppPaths

import 'app_config.dart';

/// 主题配置管理器（单例）
class ThemeConfig {
  /// 配置文件名（对应原项目的 const val configFileName）
  static const String configFileName = 'themeConfig.json';

  /// 获取配置文件基础目录
  ///
  /// 全平台统一使用 [AppPaths.configDir]：
  /// 桌面端为 `%LOCALAPPDATA%\legava\config`，移动端为应用文档目录下的
  /// `legava\config` 子目录。
  ///
  /// 早期实现把桌面端配置写在可执行文件同级目录，安装到 Program Files 时不可写。
  static Future<String> get _configBaseDir async {
    return await AppPaths.configDir;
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

  // ==================== 主题色 ====================

  /// 获取当前主题的强调色（对应原项目 ThemeStore.accentColor()）
  ///
  /// 原项目通过 ThemeStore.accentColor() 读取当前生效的强调色（由 applyTheme 写入）。
  /// Flutter 中由 AppConfig 分别存储日间/夜间强调色，此方法根据当前主题返回对应值。
  static int getAccentColor() {
    if (AppConfig.instance.isEInkMode) {
      return 0xFF000000; // EInk 模式: 黑色（对应 applyTheme EInk 分支）
    }
    return AppConfig.instance.isNightTheme
        ? AppConfig.instance.colorAccentNight
        : AppConfig.instance.colorAccent;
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
        configList.add(
          Config(
            themeName: '默认',
            isNightTheme: false,
            primaryColor: '#795548',
            accentColor: '#E53935',
            backgroundColor: '#F5F5F5',
            bottomBackground: '#EEEEEE',
          ),
        );
      }
    } catch (_) {
      configList.clear();
      configList.add(
        Config(
          themeName: '默认',
          isNightTheme: false,
          primaryColor: '#795548',
          accentColor: '#E53935',
          backgroundColor: '#F5F5F5',
          bottomBackground: '#EEEEEE',
        ),
      );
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
    unawaited(save());
  }

  /// 清除主题背景图片（对应原项目 ThemeConfig.clearBg Line 297-310）
  ///
  /// 功能：
  /// 1. 获取当前使用的日间/夜间背景图片路径
  /// 2. 删除其他未使用的背景图片
  static Future<void> clearBg() async {
    try {
      // 1. 清理日间模式背景图片（对应原项目 Line 298-303）
      final bgImagePath = AppConfig.instance.prefs.getString('bgImage');
      final bgImageDir = Directory(await AppPaths.bgImageDir);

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
      final bgImageNDir = Directory(await AppPaths.bgImageNDir);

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

  /// 恢复默认主题：只重置本页的主题配置，不碰应用图标/底部皮肤/启动页 /
  /// 字体缩放等独立功能，也不删除用户的背景图片文件。
  ///
  /// 与 AppConfig 各 getter 的默认值保持一致；清掉 prefs 后读取即为默认。
  static Future<void> resetToDefault() async {
    final prefs = AppConfig.instance.prefs;
    // 主题模式：跟随系统（AppConfig.themeMode 默认值）
    await prefs.remove(PreferKey.themeMode);
    // 日间配色（对应 theme_config.json 的「默认」主题）
    await prefs.remove(PreferKey.cPrimary);
    await prefs.remove(PreferKey.cAccent);
    await prefs.remove(PreferKey.cBackground);
    await prefs.remove(PreferKey.cBBackground);
    // 夜间配色
    await prefs.remove(PreferKey.cNPrimary);
    await prefs.remove(PreferKey.cNAccent);
    await prefs.remove(PreferKey.cNBackground);
    await prefs.remove(PreferKey.cNBBackground);
    // 背景图片与模糊度（不清文件，只清配置）
    await prefs.remove(PreferKey.bgImage);
    await prefs.remove(PreferKey.bgImageBlurring);
    await prefs.remove(PreferKey.bgImageN);
    await prefs.remove(PreferKey.bgImageNBlurring);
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
    unawaited(BookCover.updateDefaultCover(null));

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
        statusBarIconBrightness: isNight ? Brightness.light : Brightness.dark,
        systemNavigationBarIconBrightness: isNight
            ? Brightness.light
            : Brightness.dark,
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
  ///
  /// **MaterialApp 重建**：方法末尾递增 `AppConfig.themeNotifier`，
  /// 通知 `LegavaApp` 重建 `MaterialApp`，使 `ThemeAdapter.lightTheme/darkTheme/themeMode`
  /// 重新求值。覆盖 `applyDayNight` 与 `theme_config_fragment._upTheme` 两条调用路径。
  static void applyTheme(BuildContext context) {
    // EInk 的黑白不写回用户配色：这些 setter 会落盘，一旦写入就永久
    // 覆盖日间强调色，切回浅色/跟随系统后封面文字与边框仍是黑色。
    // 上游用独立 ThemeStore 对象承载生效主题，不污染 PreferKey.cAccent；
    // 本端由 getAccentColor() 与 ThemeAdapter 的 isEInk 分支派生。
    if (AppConfig.instance.isNightTheme) {
      // 夜间模式（对应原项目 Line 253-272）
      var background = AppConfig.instance.colorBackgroundNight;
      // 对应原项目: if (ColorUtils.isColorLight(background)) { background = default; putPrefInt }
      // 使用 ColorUtils.isColorLight 对齐原项目 ColorUtils.calculateLuminance(color) >= 0.5
      if (ColorUtils.isColorLight(Color(background))) {
        background = 0xFF212121; // md_grey_900
        AppConfig.instance.colorBackgroundNight = background;
      }
      // primary/accent/bBackground 直接读取（对应原项目 getPrefInt 部分）
      // Flutter 中 AppConfig.instance.colorXxxNight 已经从 prefs 读取，无需额外操作
    } else {
      // 日间模式（对应原项目 Line 274-293）
      var background = AppConfig.instance.colorBackground;
      // 对应原项目: if (!ColorUtils.isColorLight(background)) { background = default; putPrefInt }
      // 使用 ColorUtils.isColorLight 对齐原项目 ColorUtils.calculateLuminance(color) >= 0.5
      if (!ColorUtils.isColorLight(Color(background))) {
        background = 0xFFF5F5F5; // md_grey_100
        AppConfig.instance.colorBackground = background;
      }
      // primary/accent/bBackground 直接读取（对应原项目 getPrefInt 部分）
      // Flutter 中 AppConfig.instance.colorXxx 已经从 prefs 读取，无需额外操作
    }
    // 通知 MaterialApp 重建以应用新主题色与主题模式
    // 对应原项目 postEvent(RECREATE) 触发 Activity.recreate() 的 Flutter 替代方案
    AppConfig.instance.themeNotifier.value++;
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

    // 计算目标解码宽度（物理像素），用于 ResizeImage 降采样
    // 对应原项目 Glide 自动降采样，Flutter MemoryImage 不降采样会全分辨率解码
    // 注意：须在 await 之前读取 context，避免 use_build_context_synchronously
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final targetWidth = (metrics.width * dpr).toInt();

    final file = File(bgImagePath);
    if (!await file.exists()) return null;

    final bytes = await file.readAsBytes();

    // 对应原项目: if (bgCfg.second == 0) { return bgImage }
    if (blurring == 0) {
      return ResizeImage(MemoryImage(bytes), width: targetWidth);
    }

    // 对应原项目: return bgImage?.stackBlur(bgCfg.second)
    try {
      final image = img.decodeImage(bytes);
      if (image == null) {
        return ResizeImage(MemoryImage(bytes), width: targetWidth);
      }
      // image 4.x 无 stackBlur，使用 gaussianBlur 替代
      final blurred = img.gaussianBlur(image, radius: blurring);
      final blurredBytes = Uint8List.fromList(img.encodePng(blurred));
      return ResizeImage(MemoryImage(blurredBytes), width: targetWidth);
    } catch (e) {
      // 模糊处理失败，返回原图
      return ResizeImage(MemoryImage(bytes), width: targetWidth);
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
    unawaited(save());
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

  /// 透明导航栏（上游 ThemeConfig.toMap() 的 9 键之一）
  bool transparentNavBar;

  /// 背景图片路径（可空）
  String? backgroundImgPath;

  /// 背景图片模糊度（可空）
  int? backgroundImgBlur;

  /// 构造函数
  Config({
    required this.themeName,
    required this.isNightTheme,
    required this.primaryColor,
    required this.accentColor,
    required this.backgroundColor,
    required this.bottomBackground,
    this.transparentNavBar = false,
    this.backgroundImgPath,
    this.backgroundImgBlur,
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
      transparentNavBar: json['transparentNavBar'] as bool? ?? false,
      backgroundImgPath: json['backgroundImgPath'] as String?,
      backgroundImgBlur: json['backgroundImgBlur'] as int?,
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
      'transparentNavBar': transparentNavBar,
      'backgroundImgPath': backgroundImgPath,
      'backgroundImgBlur': backgroundImgBlur,
    };
  }

  /// 严格对应上游 `ThemeConfig.getDurConfig().toMap()` 的 9 个键
  Map<String, dynamic> toMap() => toJson();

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
