/// 应用配置管理
///
/// : io.legado.app.help.config.AppConfig
///
/// 使用 SharedPreferences 存储应用级别的配置
library;

import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Brightness, Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart'
    show ValueNotifier, defaultTargetPlatform, TargetPlatform;
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/app_log.dart';
import '../../models/reader_menu_config.dart';
import '../../constants/prefer_key.dart';
import '../../data/app_database.dart';
import 'file_preferences.dart';

/// 应用配置管理器（单例）
class AppConfig {
  static AppConfig? _instance;
  static AppConfig get instance => _instance ??= AppConfig._();
  factory AppConfig() => instance;

  AppConfig._();

  SharedPreferences? _prefs;

  /// 初始化配置
  ///
  /// 桌面平台（Windows/macOS）使用 [FilePreferences]：数据写在可执行文件
  /// 所在目录的 config/prefs.json，与数据库（data/db）、书籍（book）一致地
  /// 随程序目录走。
  ///
  /// 若沿用 shared_preferences，它固定写入 %APPDATA%\<包名>（Windows），
  /// 路径只由包名决定、与 exe 位置无关，会导致调试版与发布版共享同一份
  /// 配置（表现为发布版里出现调试时的数据）。
  Future<void> init() async {
    _prefs = FilePreferences.shouldUse
        ? await FilePreferences.create()
        : await SharedPreferences.getInstance();
    keyboardRowsNotifier.value = keyboardRows;
  }

  /// 获取SharedPreferences实例
  SharedPreferences get prefs {
    if (_prefs == null) {
      throw StateError('AppConfig未初始化，请先调用init()');
    }
    return _prefs!;
  }

  // ==================== 主题相关 ====================

  /// 主题模式: "0"=跟随系统, "1"=浅色, "2"=深色, "3"=墨水屏
  String get themeMode => prefs.getString(PreferKey.themeMode) ?? '0';
  set themeMode(String value) => prefs.setString(PreferKey.themeMode, value);

  /// 是否为夜间模式（从 themeMode 派生，AppConfig.isNightTheme）
  ///
  /// themeMode="1" → false (日间)
  /// themeMode="2" → true (夜间)
  /// themeMode="3" → false (墨水屏，视为日间)
  /// themeMode="0"/其他 → 跟随系统
  bool get isNightTheme {
    switch (themeMode) {
      case '1':
        return false;
      case '2':
        return true;
      case '3':
        // AppConfig.kt 行 106: 墨水屏视为日间主题
        return false;
      default:
        return PlatformDispatcher.instance.platformBrightness ==
            Brightness.dark;
    }
  }

  set isNightTheme(bool value) {
    if (isNightTheme != value) {
      if (value) {
        unawaited(prefs.setString(PreferKey.themeMode, '2'));
      } else {
        unawaited(prefs.setString(PreferKey.themeMode, '1'));
      }
    }
  }

  /// 是否使用墨水屏模式
  bool get isEInkMode => themeMode == '3';

  /// 启动器图标（PreferKey.launcherIcon / LauncherIconHelp）
  String? get launcherIcon => prefs.getString(PreferKey.launcherIcon);
  set launcherIcon(String? value) {
    if (value == null || value.isEmpty || value == 'ic_launcher') {
      unawaited(prefs.remove(PreferKey.launcherIcon));
    } else {
      unawaited(prefs.setString(PreferKey.launcherIcon, value));
    }
  }

  // ==================== 界面显示设置 ====================

  // ==================== 日间模式颜色 ====================

  /// 日间主色调（AppConfig.colorPrimary）
  int get colorPrimary => prefs.getInt(PreferKey.cPrimary) ?? 0xFF795548;
  set colorPrimary(int value) => prefs.setInt(PreferKey.cPrimary, value);

  /// 日间强调色（AppConfig.colorAccent）
  /// 默认值 md_red_600 (#E53935)
  int get colorAccent => prefs.getInt(PreferKey.cAccent) ?? 0xFFE53935;
  set colorAccent(int value) => prefs.setInt(PreferKey.cAccent, value);

  /// 日间背景色（AppConfig.colorBackground）
  int get colorBackground => prefs.getInt(PreferKey.cBackground) ?? 0xFFF5F5F5;
  set colorBackground(int value) => prefs.setInt(PreferKey.cBackground, value);

  /// 日间导航栏颜色（AppConfig.colorBottomBackground）
  int get colorBottomBackground =>
      prefs.getInt(PreferKey.cBBackground) ?? 0xFFF5F5F5;
  set colorBottomBackground(int value) =>
      prefs.setInt(PreferKey.cBBackground, value);

  // ==================== 夜间模式颜色 ====================

  /// 当前主题下的背景色
  ///
  /// `ThemeConfig` 里的 `config.backgroundColor`（随日夜切换）。
  /// **不能直接读 [colorBackground]**：那是日间值，夜间模式下拿它当背景会出现
  /// 「浅色面板 + 白色文字」导致文字完全看不见（书籍详情页就是这个坑）。
  int get curBackgroundColor {
    // EInk 模式恒为白底：用生效主题对象承载，本端派生而非写回用户配色，
    // 否则切回浅色后用户原本的配色已被永久改成白色。
    if (isEInkMode) return 0xFFFFFFFF;
    return isNightTheme ? colorBackgroundNight : colorBackground;
  }

  /// 当前主题下的底部栏背景色（夜间取 [colorBottomBackgroundNight]）
  int get curBottomBackgroundColor {
    if (isEInkMode) return 0xFFFFFFFF;
    return isNightTheme ? colorBottomBackgroundNight : colorBottomBackground;
  }

  /// 当前主题下的主色调（EInk 派生为白色）
  ///
  /// 对齐`context.primaryColor`：EInk 时 ThemeStore 生效主题为白底，
  /// 对应文字色由亮度推导。widget 取当前主色一律走这里。
  int get curPrimaryColor {
    if (isEInkMode) return 0xFFFFFFFF;
    return isNightTheme ? colorPrimaryNight : colorPrimary;
  }

  /// 夜间主色调（AppConfig.colorPrimaryNight）
  int get colorPrimaryNight => prefs.getInt(PreferKey.cNPrimary) ?? 0xFF546E7A;
  set colorPrimaryNight(int value) => prefs.setInt(PreferKey.cNPrimary, value);

  /// 夜间强调色（AppConfig.colorAccentNight）
  /// 默认值 md_deep_orange_800 (#D84315)
  int get colorAccentNight => prefs.getInt(PreferKey.cNAccent) ?? 0xFFD84315;
  set colorAccentNight(int value) => prefs.setInt(PreferKey.cNAccent, value);

  /// 夜间背景色（AppConfig.colorBackgroundNight）
  int get colorBackgroundNight =>
      prefs.getInt(PreferKey.cNBackground) ?? 0xFF212121;
  set colorBackgroundNight(int value) =>
      prefs.setInt(PreferKey.cNBackground, value);

  /// 夜间导航栏颜色（AppConfig.colorBottomBackgroundNight）
  int get colorBottomBackgroundNight =>
      prefs.getInt(PreferKey.cNBBackground) ?? 0xFF212121;
  set colorBottomBackgroundNight(int value) =>
      prefs.setInt(PreferKey.cNBBackground, value);

  // ==================== WebDAV 相关 ====================

  /// 远程服务器 ID（用于 WebDAV 同步）
  int? get remoteServerId {
    final id = prefs.getInt(PreferKey.remoteServerId);
    return id;
  }

  set remoteServerId(int? value) {
    if (value == null) {
      unawaited(prefs.remove(PreferKey.remoteServerId));
    } else {
      unawaited(prefs.setInt(PreferKey.remoteServerId, value));
    }
  }

  // ==================== 阅读相关 ====================

  /// 段落阅读模式（AppConfig.paragraphReadMode Line 33）
  ///
  /// 为全局开关，默认关闭；开启后所有书籍都用原生列表按整段/整图
  /// 提供读屏焦点，不再使用分页阅读视图。
  bool get paragraphReadMode =>
      prefs.getBool(PreferKey.paragraphReadMode) ?? false;
  set paragraphReadMode(bool value) =>
      prefs.setBool(PreferKey.paragraphReadMode, value);

  /// 显示段落阅读控制按钮（AppConfig.paragraphReadControls Line 34）
  ///
  /// 默认开启；该开关 dependency 于 paragraphReadMode，主开关关闭时不生效。
  bool get paragraphReadControls =>
      prefs.getBool(PreferKey.paragraphReadControls) ?? true;
  set paragraphReadControls(bool value) =>
      prefs.setBool(PreferKey.paragraphReadControls, value);

  /// 显示段落阅读进度（AppConfig.paragraphReadProgress Line 35）
  ///
  /// 默认开启；显示的是沿用分页阅读的百分比，不是独立进度条。
  bool get paragraphReadProgress =>
      prefs.getBool(PreferKey.paragraphReadProgress) ?? true;
  set paragraphReadProgress(bool value) =>
      prefs.setBool(PreferKey.paragraphReadProgress, value);

  /// 是否在浏览器中打开章节URL（AppConfig.readUrlInBrowser Line 303-307）
  bool get readUrlInBrowser =>
      prefs.getBool(PreferKey.readUrlOpenInBrowser) ?? false;
  set readUrlInBrowser(bool value) =>
      prefs.setBool(PreferKey.readUrlOpenInBrowser, value);

  /// 隐藏状态栏（AppConfig.hideStatusBar）
  bool get hideStatusBar => prefs.getBool(PreferKey.hideStatusBar) ?? false;
  set hideStatusBar(bool value) =>
      prefs.setBool(PreferKey.hideStatusBar, value);

  /// 隐藏导航栏（AppConfig.hideNavigationBar）
  bool get hideNavigationBar =>
      prefs.getBool(PreferKey.hideNavigationBar) ?? false;
  set hideNavigationBar(bool value) =>
      prefs.setBool(PreferKey.hideNavigationBar, value);

  /// 全屏布局（AppConfig.readBodyToLh）
  bool get readBodyToLh => prefs.getBool(PreferKey.readBodyToLh) ?? true;
  set readBodyToLh(bool value) => prefs.setBool(PreferKey.readBodyToLh, value);

  /// 底部栏高度设置值（本端增强，没有该配置）
  ///
  /// <=0 表示自动（iOS 49 / 其他 56）；>0 为自定义高度（逻辑像素）。
  /// 兼容旧版 int 档位：1→48、2→56、3→64、0→自动。
  double get bottomBarHeightValue {
    // 新键优先（setDouble 专用，避免 int/double 类型歧义）
    final custom = prefs.getDouble(PreferKey.bottomBarHeightValue);
    if (custom != null) return custom;
    // 兼容旧版 int 档位键
    final legacy = prefs.getInt(PreferKey.bottomBarHeight);
    return legacy == null ? 0 : legacyBottomBarHeightMode(legacy);
  }

  set bottomBarHeightValue(double value) =>
      prefs.setDouble(PreferKey.bottomBarHeightValue, value);

  /// 旧档位换算成高度值（升级兼容，勿删）
  static double legacyBottomBarHeightMode(int mode) => switch (mode) {
    1 => 48,
    2 => 56,
    3 => 64,
    _ => 0,
  };

  /// 底部栏实际高度（逻辑像素）
  double get bottomBarHeight => resolveBottomBarHeight(
    bottomBarHeightValue,
    isIOS: defaultTargetPlatform == TargetPlatform.iOS,
  );

  /// 把设置值换算成具体高度（纯函数，便于测试）
  /// [value] <=0 走自动；>0 原样使用并夹到合法范围。
  static double resolveBottomBarHeight(double value, {required bool isIOS}) {
    if (value <= 0) {
      // 自动：iOS 原生 tab bar 图标区 49pt，Android BottomNavigationView 56dp
      return isIOS ? 49 : 56;
    }
    return value.clamp(minBottomBarHeight, maxBottomBarHeight);
  }

  /// 底部栏高度可调范围（设置页 Slider 与纯函数共用）
  static const double minBottomBarHeight = 40;
  static const double maxBottomBarHeight = 80;

  /// 底部栏图标大小（<=0 走默认 24）
  double get bottomBarIconSize {
    final value = prefs.getDouble(PreferKey.bottomBarIconSize);
    return resolveBottomBarIconSize(value ?? 0);
  }

  set bottomBarIconSize(double value) =>
      prefs.setDouble(PreferKey.bottomBarIconSize, value);

  static double resolveBottomBarIconSize(double value) =>
      value <= 0 ? 24 : value.clamp(minBottomBarIconSize, maxBottomBarIconSize);

  static const double minBottomBarIconSize = 16;
  static const double maxBottomBarIconSize = 36;

  /// 刘海屏适配（AppConfig.paddingDisplayCutouts）
  bool get paddingDisplayCutouts =>
      prefs.getBool(PreferKey.paddingDisplayCutouts) ?? false;
  set paddingDisplayCutouts(bool value) =>
      prefs.setBool(PreferKey.paddingDisplayCutouts, value);

  /// 中文排版（AppConfig.useZhLayout）
  bool get useZhLayout => prefs.getBool(PreferKey.useZhLayout) ?? false;
  set useZhLayout(bool value) => prefs.setBool(PreferKey.useZhLayout, value);

  /// 两端对齐（AppConfig.textFullJustify）
  bool get textFullJustify => prefs.getBool(PreferKey.textFullJustify) ?? true;
  set textFullJustify(bool value) =>
      prefs.setBool(PreferKey.textFullJustify, value);

  /// 底部对齐（AppConfig.textBottomJustify）
  bool get textBottomJustify =>
      prefs.getBool(PreferKey.textBottomJustify) ?? true;
  set textBottomJustify(bool value) =>
      prefs.setBool(PreferKey.textBottomJustify, value);

  /// 屏幕超时（AppConfig.keepLight）
  /// "0" = 默认, "1" = 常亮, "2" = 阅读时常亮
  String get keepLight => prefs.getString(PreferKey.keepLight) ?? '0';
  set keepLight(String value) => prefs.setString(PreferKey.keepLight, value);

  /// 显示亮度视图（AppConfig.showBrightnessView）
  bool get showBrightnessView =>
      prefs.getBool(PreferKey.showBrightnessView) ?? true;
  set showBrightnessView(bool value) =>
      prefs.setBool(PreferKey.showBrightnessView, value);

  /// 禁用返回键（AppConfig.disableReturnKey）
  bool get disableReturnKey =>
      prefs.getBool(PreferKey.disableReturnKey) ?? false;
  set disableReturnKey(bool value) =>
      prefs.setBool(PreferKey.disableReturnKey, value);

  /// 展开文字菜单（AppConfig.expandTextMenu）
  bool get expandTextMenu => prefs.getBool(PreferKey.expandTextMenu) ?? false;
  set expandTextMenu(bool value) =>
      prefs.setBool(PreferKey.expandTextMenu, value);

  /// 文本选择菜单配置 JSON（PreferKey.textSelectMenuConfig）
  ///
  /// 控制浮动条和「更多」分组的菜单项顺序。
  /// 为空时从 expandTextMenu 迁移：展开→全部在浮动条，否则用默认配置。
  String get textSelectMenuConfig =>
      prefs.getString(PreferKey.textSelectMenuConfig) ?? '';
  set textSelectMenuConfig(String value) =>
      prefs.setString(PreferKey.textSelectMenuConfig, value);

  // ==================== 读 aloud 浮动控件 ====================

  /// 读 aloud 浮动控件 X 位置（屏幕比例 0~1，PreferKey.readAloudControlsX）
  double get readAloudControlsX =>
      (prefs.getDouble(PreferKey.readAloudControlsX) ?? 0.5).clamp(0.0, 1.0);
  set readAloudControlsX(double value) =>
      prefs.setDouble(PreferKey.readAloudControlsX, value.clamp(0.0, 1.0));

  /// 读 aloud 浮动控件 Y 位置（屏幕比例 0~1，-1 表示底部，PreferKey.readAloudControlsY）
  double get readAloudControlsY =>
      prefs.getDouble(PreferKey.readAloudControlsY) ?? -1.0;
  set readAloudControlsY(double value) =>
      prefs.setDouble(PreferKey.readAloudControlsY, value);

  /// 读 aloud 浮动控件是否可拖动（PreferKey.readAloudControlsDrag）
  bool get readAloudControlsDrag =>
      prefs.getBool(PreferKey.readAloudControlsDrag) ?? false;
  set readAloudControlsDrag(bool value) =>
      prefs.setBool(PreferKey.readAloudControlsDrag, value);

  /// 读 aloud 浮动控件背景透明度（0~100，PreferKey.readAloudControlsOpacity）
  int get readAloudControlsOpacity =>
      (prefs.getInt(PreferKey.readAloudControlsOpacity) ?? 90).clamp(0, 100);
  set readAloudControlsOpacity(int value) =>
      prefs.setInt(PreferKey.readAloudControlsOpacity, value.clamp(0, 100));

  /// 读 aloud 浮动控件是否自动隐藏（PreferKey.readAloudControlsAutoHide）
  bool get readAloudControlsAutoHide =>
      prefs.getBool(PreferKey.readAloudControlsAutoHide) ?? false;
  set readAloudControlsAutoHide(bool value) =>
      prefs.setBool(PreferKey.readAloudControlsAutoHide, value);

  /// 读 aloud 浮动控件大小（48~72，PreferKey.readAloudControlsSize）
  int get readAloudControlsSize =>
      (prefs.getInt(PreferKey.readAloudControlsSize) ?? 48).clamp(48, 72);
  set readAloudControlsSize(int value) =>
      prefs.setInt(PreferKey.readAloudControlsSize, value.clamp(48, 72));

  /// 读 aloud 浮动控件宽度（85~432，PreferKey.readAloudControlsWidth）
  int get readAloudControlsWidth =>
      (prefs.getInt(PreferKey.readAloudControlsWidth) ?? 288).clamp(85, 432);
  set readAloudControlsWidth(int value) =>
      prefs.setInt(PreferKey.readAloudControlsWidth, value.clamp(85, 432));

  /// 读 aloud 浮动控件显示暂停按钮（PreferKey.readAloudControlsPause）
  bool get readAloudControlsPause =>
      prefs.getBool(PreferKey.readAloudControlsPause) ?? true;
  set readAloudControlsPause(bool value) =>
      prefs.setBool(PreferKey.readAloudControlsPause, value);

  /// 朗读时实时显示播放控件（对应PreferKey.readAloudControlsRealtime）
  ///
  /// 关闭后跟随朗读时不浮出播放控件，只保留朗读本身（少打扰）。
  bool get readAloudControlsRealtime =>
      prefs.getBool(PreferKey.readAloudControlsRealtime) ?? true;
  set readAloudControlsRealtime(bool value) =>
      prefs.setBool(PreferKey.readAloudControlsRealtime, value);

  /// 脱离跟随后显示「回到朗读位置 / 从本页朗读」操作条
  /// （对应PreferKey.readAloudControlsPosition）
  bool get readAloudControlsPosition =>
      prefs.getBool(PreferKey.readAloudControlsPosition) ?? true;
  set readAloudControlsPosition(bool value) =>
      prefs.setBool(PreferKey.readAloudControlsPosition, value);

  /// 段落间隔静音毫秒数（PreferKey.readAloudParagraphInterval）
  ///
  /// 0 表示不开启段落间隔静音。
  int get readAloudParagraphInterval =>
      (prefs.getInt(PreferKey.readAloudParagraphInterval) ?? 0).clamp(0, 5000);
  set readAloudParagraphInterval(int value) =>
      prefs.setInt(PreferKey.readAloudParagraphInterval, value.clamp(0, 5000));

  // ==================== 亮度调节 ====================

  /// 是否启用自动亮度（ReadMenu.kt Line 320-321）
  bool get brightnessAuto => prefs.getBool(PreferKey.brightnessAuto) ?? true;
  set brightnessAuto(bool value) =>
      prefs.setBool(PreferKey.brightnessAuto, value);

  /// 亮度条是否在左侧（PreferKey.brightnessVwPosLeft）
  bool get brightnessVwPosLeft =>
      prefs.getBool(PreferKey.brightnessVwPosLeft) ?? true;
  set brightnessVwPosLeft(bool value) =>
      prefs.setBool(PreferKey.brightnessVwPosLeft, value);

  // ==================== 阅读器点击动作 ====================

  /// 左上角点击动作 (0=无, 1=上一页, 2=下一页, 3=菜单...)
  int get clickActionTL => prefs.getInt(PreferKey.clickActionTL) ?? 2;
  set clickActionTL(int value) => prefs.setInt(PreferKey.clickActionTL, value);

  /// 横向双页模式（AppConfig.doublePageHorizontal Line 991）
  /// "0" = 禁用双页
  /// "1" = 强制双页
  /// "2" = 横屏时自动双页
  /// "3" = 横屏或平板时自动双页
  /// 默认值pref_config_read.xml:52（android:defaultValue="0" = 单页）
  String get doublePageHorizontal =>
      prefs.getString(PreferKey.doublePageHorizontal) ?? '0';
  set doublePageHorizontal(String value) =>
      prefs.setString(PreferKey.doublePageHorizontal, value);

  /// 中上角点击动作
  int get clickActionTC => prefs.getInt(PreferKey.clickActionTC) ?? 2;
  set clickActionTC(int value) => prefs.setInt(PreferKey.clickActionTC, value);

  /// 右上角点击动作
  int get clickActionTR => prefs.getInt(PreferKey.clickActionTR) ?? 1;
  set clickActionTR(int value) => prefs.setInt(PreferKey.clickActionTR, value);

  /// 左中点击动作
  int get clickActionML => prefs.getInt(PreferKey.clickActionML) ?? 2;
  set clickActionML(int value) => prefs.setInt(PreferKey.clickActionML, value);

  /// 中间点击动作
  int get clickActionMC => prefs.getInt(PreferKey.clickActionMC) ?? 0;
  set clickActionMC(int value) => prefs.setInt(PreferKey.clickActionMC, value);

  /// 右中点击动作
  int get clickActionMR => prefs.getInt(PreferKey.clickActionMR) ?? 1;
  set clickActionMR(int value) => prefs.setInt(PreferKey.clickActionMR, value);

  /// 左下角点击动作
  int get clickActionBL => prefs.getInt(PreferKey.clickActionBL) ?? 2;
  set clickActionBL(int value) => prefs.setInt(PreferKey.clickActionBL, value);

  /// 中下点击动作
  int get clickActionBC => prefs.getInt(PreferKey.clickActionBC) ?? 1;
  set clickActionBC(int value) => prefs.setInt(PreferKey.clickActionBC, value);

  /// 右下角点击动作
  int get clickActionBR => prefs.getInt(PreferKey.clickActionBR) ?? 1;
  set clickActionBR(int value) => prefs.setInt(PreferKey.clickActionBR, value);

  /// 检测点击区域配置（AppConfig.detectClickArea Line 605-613）
  ///
  /// 如果所有区域都没有配置菜单（值为0），则自动恢复中间区域为菜单，
  /// 并显示 toast 提示用户。
  void detectClickArea() {
    if (clickActionTL *
            clickActionTC *
            clickActionTR *
            clickActionML *
            clickActionMC *
            clickActionMR *
            clickActionBL *
            clickActionBC *
            clickActionBR !=
        0) {
      clickActionMC = 0;
      // : appCtx.toastOnUi("当前没有配置菜单区域,自动恢复中间区域为菜单.")
      AppLog().put('当前没有配置菜单区域,自动恢复中间区域为菜单.', toast: true);
    }
  }

  // ==================== 物理按键配置 ====================

  /// 音量键翻页（PreferKey.volumeKeyPage）
  bool get volumeKeyPage => prefs.getBool(PreferKey.volumeKeyPage) ?? true;
  set volumeKeyPage(bool value) =>
      prefs.setBool(PreferKey.volumeKeyPage, value);

  /// 朗读时音量键翻页（PreferKey.volumeKeyPageOnPlay）
  /// 默认值pref_config_read.xml:105（defaultValue="false"）
  bool get volumeKeyPageOnPlay =>
      prefs.getBool(PreferKey.volumeKeyPageOnPlay) ?? false;
  set volumeKeyPageOnPlay(bool value) =>
      prefs.setBool(PreferKey.volumeKeyPageOnPlay, value);

  /// 长按按键翻页（PreferKey.keyPageOnLongPress）
  bool get keyPageOnLongPress =>
      prefs.getBool(PreferKey.keyPageOnLongPress) ?? false;
  set keyPageOnLongPress(bool value) =>
      prefs.setBool(PreferKey.keyPageOnLongPress, value);

  /// 鼠标滚轮翻页（PreferKey.mouseWheelPage）
  bool get mouseWheelPage => prefs.getBool(PreferKey.mouseWheelPage) ?? true;
  set mouseWheelPage(bool value) =>
      prefs.setBool(PreferKey.mouseWheelPage, value);

  /// 鼠标滚轮滚动速度（AppConfig.mouseWheelScrollSpeed Line 818-819）
  ///
  /// 范围 10..400，默认 100。滚动阅读模式下：
  /// 滚动像素 = 滚轮增量 × 速度 / 2（与公式一致）；
  /// 翻页模式下不使用本项（固定翻一页）。
  int get mouseWheelScrollSpeed =>
      (prefs.getInt(PreferKey.mouseWheelScrollSpeed) ?? 100).clamp(10, 400);
  set mouseWheelScrollSpeed(int value) =>
      prefs.setInt(PreferKey.mouseWheelScrollSpeed, value.clamp(10, 400));

  /// 自定义上一页按键（PreferKey.prevKeys）
  /// 逗号分隔的 LogicalKeyboardKey.keyId 字符串
  String? get prevKeys => prefs.getString(PreferKey.prevKeys);
  set prevKeys(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.prevKeys));
    } else {
      unawaited(prefs.setString(PreferKey.prevKeys, value));
    }
  }

  /// 自定义下一页按键（PreferKey.nextKeys）
  /// 逗号分隔的 LogicalKeyboardKey.keyId 字符串
  String? get nextKeys => prefs.getString(PreferKey.nextKeys);
  set nextKeys(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.nextKeys));
    } else {
      unawaited(prefs.setString(PreferKey.nextKeys, value));
    }
  }

  /// 翻页触摸灵敏度（PreferKey.pageTouchSlop）
  int get pageTouchSlop => prefs.getInt(PreferKey.pageTouchSlop) ?? 0;
  set pageTouchSlop(int value) => prefs.setInt(PreferKey.pageTouchSlop, value);

  /// 正文边缘点击阈值（0-399，对应AppConfig.n）
  ///
  /// 左右九宫格向内收缩该像素，防止曲面屏误触。
  int get pageTouchClick => prefs.getInt(PreferKey.pageTouchClick) ?? 0;
  set pageTouchClick(int value) =>
      prefs.setInt(PreferKey.pageTouchClick, value);

  /// 滚动翻页无动画（PreferKey.noAnimScrollPage）
  bool get noAnimScrollPage =>
      prefs.getBool(PreferKey.noAnimScrollPage) ?? false;
  set noAnimScrollPage(bool value) =>
      prefs.setBool(PreferKey.noAnimScrollPage, value);

  // ==================== 网络相关 ====================

  /// User-Agent
  String get userAgent =>
      prefs.getString(PreferKey.userAgent) ?? _getDefaultUserAgent();
  set userAgent(String value) => prefs.setString(PreferKey.userAgent, value);

  /// 浏览器是否请求移动版网站（默认开，让页面适配 WebView 宽度）。
  /// 书源 HTTP 请求仍用 [userAgent]，不受此开关影响。
  bool get browserMobileSite =>
      prefs.getBool(PreferKey.browserMobileSite) ?? true;
  set browserMobileSite(bool value) =>
      prefs.setBool(PreferKey.browserMobileSite, value);

  /// 浏览器 WebView 实际使用的 UA。
  String get browserUserAgent => browserMobileSite
      ? 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
            'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 '
            'Mobile/15E148 Safari/604.1'
      : userAgent;

  // （已移除）Cronet 开关：Cronet 是 Android 的 Chromium 网络栈，
  // Flutter 端无对应实现，该设置项永不生效，故移除。

  /// 是否信任任意 HTTPS 证书（unsafeTrustManager）
  ///
  /// 开启时 `badCertificateCallback` 恒为 true，HTTPS 不再校验服务端证书，
  /// 存在中间人风险。默认开启是为了兼容大量使用自签名/过期证书的书源；
  /// 注重安全可在「其他设置」中关闭，但这类书源将访问失败。
  bool get allowInsecureHttps =>
      prefs.getBool(PreferKey.allowInsecureHttps) ?? true;
  set allowInsecureHttps(bool value) =>
      prefs.setBool(PreferKey.allowInsecureHttps, value);

  // （已移除）抗锯齿开关：Flutter 端无任何绘制代码读取该配置，
  // 属能改但永不生效的空开关，故移除。

  // ==================== 主界面设置 ====================

  /// 只更新在读的书（AppConfig.onlyUpdateRead）
  ///
  /// 是 [autoRefreshBook] 的子选项：仅在自动刷新开启时展示这个开关。
  ///
  /// 注意：只保存了这个配置，**没有接任何过滤逻辑**（开关存了但不影响
  /// 实际更新行为）。本端补全了过滤：开启后，自动更新只处理「有阅读进度」
  /// 的书（即打开过的），其余书架书籍不参与启动时的自动更新。
  bool get onlyUpdateRead => prefs.getBool(PreferKey.onlyUpdateRead) ?? false;
  set onlyUpdateRead(bool value) =>
      prefs.setBool(PreferKey.onlyUpdateRead, value);

  /// 自动检查软件更新（AppConfig.autoUpdateVariant）
  ///
  /// 默认 true，每 24 小时检查一次 GitHub 新版本并弹更新对话框。
  bool get autoUpdateVariant =>
      prefs.getBool(PreferKey.autoUpdateVariant) ?? true;
  set autoUpdateVariant(bool value) =>
      prefs.setBool(PreferKey.autoUpdateVariant, value);

  /// 导入书源时是否应用替换规则（importReplaceSource）
  ///
  /// 默认 false。开启后，导入对话框会用「作用域含书源」的启用规则
  /// 对书源 JSON 做替换，并可逐个源查看替换前后差异。
  bool get importReplaceSource =>
      prefs.getBool(PreferKey.importReplaceSource) ?? false;
  set importReplaceSource(bool value) =>
      prefs.setBool(PreferKey.importReplaceSource, value);

  /// 双指长按预览替换效果（twoFingerReplacePreview）
  ///
  /// 默认 false。开启后在阅读界面双指长按，对比原文与替换规则应用后的内容。
  bool get twoFingerReplacePreview =>
      prefs.getBool(PreferKey.twoFingerReplacePreview) ?? false;
  set twoFingerReplacePreview(bool value) =>
      prefs.setBool(PreferKey.twoFingerReplacePreview, value);

  /// 校验详情是否显示完整异常堆栈（本端增强，默认关闭）
  ///
  /// 错误消息用 `NoStackTraceException`，界面只有一句分组名拼接。
  /// 默认关闭即与之对齐；打开后详情里会带上 `#0 ... #1 ...` 调用链。
  bool get checkDetailFullMessage =>
      prefs.getBool(PreferKey.checkDetailFullMessage) ?? false;
  set checkDetailFullMessage(bool value) =>
      prefs.setBool(PreferKey.checkDetailFullMessage, value);

  /// 上次检查软件更新的时间（毫秒，0 = 从未检查）
  int get lastCheckUpdate => prefs.getInt(PreferKey.lastCheckUpdate) ?? 0;
  set lastCheckUpdate(int value) =>
      prefs.setInt(PreferKey.lastCheckUpdate, value);

  /// 自动刷新（AppConfig.autoRefreshBook）
  bool get autoRefreshBook => prefs.getBool(PreferKey.autoRefresh) ?? false;
  set autoRefreshBook(bool value) =>
      prefs.setBool(PreferKey.autoRefresh, value);

  /// 默认打开上次阅读（AppConfig.defaultToRead）
  bool get defaultToRead => prefs.getBool(PreferKey.defaultToRead) ?? false;
  set defaultToRead(bool value) =>
      prefs.setBool(PreferKey.defaultToRead, value);

  /// 显示发现页（AppConfig.showDiscovery）
  bool get showDiscovery => prefs.getBool(PreferKey.showDiscovery) ?? true;
  set showDiscovery(bool value) =>
      prefs.setBool(PreferKey.showDiscovery, value);

  /// 显示订阅源（AppConfig.showRSS）
  bool get showRSS => prefs.getBool(PreferKey.showRss) ?? true;
  set showRSS(bool value) => prefs.setBool(PreferKey.showRss, value);

  // ==================== 启动页设置 ====================

  /// 自定义启动页（AppConfig.customWelcome）
  bool get customWelcome => prefs.getBool(PreferKey.customWelcome) ?? false;
  set customWelcome(bool value) =>
      prefs.setBool(PreferKey.customWelcome, value);

  /// 日间模式启动页背景图片路径（AppConfig.welcomeImage）
  String? get welcomeImage => prefs.getString(PreferKey.welcomeImage);
  set welcomeImage(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.welcomeImage));
    } else {
      unawaited(prefs.setString(PreferKey.welcomeImage, value));
    }
  }

  /// 夜间模式启动页背景图片路径（AppConfig.welcomeImageDark）
  String? get welcomeImageDark => prefs.getString(PreferKey.welcomeImageDark);
  set welcomeImageDark(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.welcomeImageDark));
    } else {
      unawaited(prefs.setString(PreferKey.welcomeImageDark, value));
    }
  }

  /// 日间模式显示启动页文字（AppConfig.welcomeShowText）
  bool get welcomeShowText => prefs.getBool(PreferKey.welcomeShowText) ?? true;
  set welcomeShowText(bool value) =>
      prefs.setBool(PreferKey.welcomeShowText, value);

  /// 夜间模式显示启动页文字（AppConfig.welcomeShowTextDark）
  bool get welcomeShowTextDark =>
      prefs.getBool(PreferKey.welcomeShowTextDark) ?? true;
  set welcomeShowTextDark(bool value) =>
      prefs.setBool(PreferKey.welcomeShowTextDark, value);

  /// 日间模式显示图标（AppConfig.welcomeShowIcon）
  bool get welcomeShowIcon => prefs.getBool(PreferKey.welcomeShowIcon) ?? true;
  set welcomeShowIcon(bool value) =>
      prefs.setBool(PreferKey.welcomeShowIcon, value);

  /// 夜间模式显示图标（AppConfig.welcomeShowIconDark）
  bool get welcomeShowIconDark =>
      prefs.getBool(PreferKey.welcomeShowIconDark) ?? true;
  set welcomeShowIconDark(bool value) =>
      prefs.setBool(PreferKey.welcomeShowIconDark, value);

  // ==================== 显示相关 ====================

  /// 是否使用默认封面
  bool get useDefaultCover => prefs.getBool(PreferKey.useDefaultCover) ?? false;
  set useDefaultCover(bool value) =>
      prefs.setBool(PreferKey.useDefaultCover, value);

  /// 仅在 WiFi 下加载封面（AppConfig.loadCoverOnlyWifi）
  bool get loadCoverOnlyWifi =>
      prefs.getBool(PreferKey.loadCoverOnlyWifi) ?? false;
  set loadCoverOnlyWifi(bool value) =>
      prefs.setBool(PreferKey.loadCoverOnlyWifi, value);

  /// 日间模式默认封面路径（AppConfig.defaultCover）
  String? get defaultCover => prefs.getString(PreferKey.defaultCover);
  set defaultCover(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.defaultCover));
    } else {
      unawaited(prefs.setString(PreferKey.defaultCover, value));
    }
  }

  /// 夜间模式默认封面路径（AppConfig.defaultCoverDark）
  String? get defaultCoverDark => prefs.getString(PreferKey.defaultCoverDark);
  set defaultCoverDark(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.defaultCoverDark));
    } else {
      unawaited(prefs.setString(PreferKey.defaultCoverDark, value));
    }
  }

  /// 阅读记录统计卡片背景图（空串表示未设置）
  String get readRecordCover =>
      prefs.getString(PreferKey.readRecordCover) ?? '';
  set readRecordCover(String value) =>
      prefs.setString(PreferKey.readRecordCover, value);

  String get readRecordCoverDark =>
      prefs.getString(PreferKey.readRecordCoverDark) ?? '';
  set readRecordCoverDark(String value) =>
      prefs.setString(PreferKey.readRecordCoverDark, value);

  /// 日间模式显示书名（AppConfig.coverShowName）
  bool get coverShowName => prefs.getBool(PreferKey.coverShowName) ?? true;
  set coverShowName(bool value) =>
      prefs.setBool(PreferKey.coverShowName, value);

  /// 日间模式显示作者（AppConfig.coverShowAuthor）
  bool get coverShowAuthor => prefs.getBool(PreferKey.coverShowAuthor) ?? true;
  set coverShowAuthor(bool value) =>
      prefs.setBool(PreferKey.coverShowAuthor, value);

  /// 夜间模式显示书名（AppConfig.coverShowNameN）
  bool get coverShowNameN => prefs.getBool(PreferKey.coverShowNameN) ?? true;
  set coverShowNameN(bool value) =>
      prefs.setBool(PreferKey.coverShowNameN, value);

  /// 夜间模式显示作者（AppConfig.coverShowAuthorN）
  bool get coverShowAuthorN =>
      prefs.getBool(PreferKey.coverShowAuthorN) ?? true;
  set coverShowAuthorN(bool value) =>
      prefs.setBool(PreferKey.coverShowAuthorN, value);

  // ==================== 默认书名样式（CoverFontConfigFragment）====================
  // 默认值刻意让「不改动设置 = 保持本端原有封面外观」：
  // coverCustomFontSize 默认 false、coverHorizontal 默认 false，
  // 开启后才会走自定义字号/横排分支，避免升级后封面视觉突变。

  bool get coverHorizontal => prefs.getBool(PreferKey.coverHorizontal) ?? false;
  set coverHorizontal(bool value) =>
      prefs.setBool(PreferKey.coverHorizontal, value);

  bool get coverTitleAdaptive =>
      prefs.getBool(PreferKey.coverTitleAdaptive) ?? false;
  set coverTitleAdaptive(bool value) =>
      prefs.setBool(PreferKey.coverTitleAdaptive, value);

  /// 适配特殊样式（对应AppConfig.kt:77，默认 true）
  ///
  /// 关闭时正文里的 `<usehtml>` 段不再被占位保护，会随 HTML 净化一起
  /// 被处理；与ContentProcessor.kt:195 的分支一致。
  bool get adaptSpecialStyle =>
      prefs.getBool(PreferKey.adaptSpecialStyle) ?? true;
  set adaptSpecialStyle(bool value) =>
      prefs.setBool(PreferKey.adaptSpecialStyle, value);

  /// 阅读底部菜单显示备忘入口（对应PreferKey.showBookMemo，默认 false）
  bool get showBookMemo => prefs.getBool(PreferKey.showBookMemo) ?? false;
  set showBookMemo(bool value) => prefs.setBool(PreferKey.showBookMemo, value);

  /// 朗读悬浮控件贴靠左右边缘（对应PreferKey.readAloudControlsDock）
  bool get readAloudControlsDock =>
      prefs.getBool(PreferKey.readAloudControlsDock) ?? false;
  set readAloudControlsDock(bool value) =>
      prefs.setBool(PreferKey.readAloudControlsDock, value);

  /// 朗读悬浮控件自动隐藏阈值（每页=100，10..500，默认 100）
  int get readAloudControlsThreshold =>
      (prefs.getInt(PreferKey.readAloudControlsThreshold) ?? 100).clamp(
        10,
        500,
      );
  set readAloudControlsThreshold(int value) =>
      prefs.setInt(PreferKey.readAloudControlsThreshold, value.clamp(10, 500));

  /// 边距面板使用大号调节控件（对应AppConfig.readPaddingLargeControls）
  ///
  /// 默认 false，长按分区按钮切换；本端长按分区标题切换。
  bool get readPaddingLargeControls =>
      prefs.getBool(PreferKey.readPaddingLargeControls) ?? false;
  set readPaddingLargeControls(bool value) =>
      prefs.setBool(PreferKey.readPaddingLargeControls, value);

  /// 编辑器主题跟随应用日夜（对应AppConfig.editTemeAuto，默认 false）
  ///
  /// 默认 false：编辑器固定用亮色主题（`editTheme`），只有开启后
  /// 才在夜间用 `editThemeDark`。本端此前无条件跟随 `Theme.brightness`，
  /// 与默认行为不一致，故补齐该开关并照搬默认值。
  bool get editTemeAuto => prefs.getBool(PreferKey.editTemeAuto) ?? false;
  set editTemeAuto(bool value) => prefs.setBool(PreferKey.editTemeAuto, value);

  /// 全局跳过片头秒数（对应AppConfig.kt:835，默认 0，负数归零）
  int get audioSkipOpenCredits =>
      (prefs.getInt(PreferKey.audioSkipOpenCredits) ?? 0).clamp(0, 600);
  set audioSkipOpenCredits(int value) =>
      prefs.setInt(PreferKey.audioSkipOpenCredits, value.clamp(0, 600));

  /// 全局跳过片尾秒数（对应AppConfig.kt:839）
  int get audioSkipCloseCredits =>
      (prefs.getInt(PreferKey.audioSkipCloseCredits) ?? 0).clamp(0, 600);
  set audioSkipCloseCredits(int value) =>
      prefs.setInt(PreferKey.audioSkipCloseCredits, value.clamp(0, 600));

  /// 阅读页溢出菜单配置（对应PreferKey.readerMenuConfig）
  ///
  /// 存 GSON 字符串，本端同样存 JSON；缺失/损坏时回落到默认
  /// （全部动作在一级菜单），与 `loadReaderMenuConfig` 一致。
  ReaderMenuConfig get readerMenuConfig =>
      ReaderMenuConfig.fromJson(prefs.getString(PreferKey.readerMenuConfig));
  set readerMenuConfig(ReaderMenuConfig value) => prefs.setString(
    PreferKey.readerMenuConfig,
    value.normalized().toJsonString(),
  );

  /// 自定义封面字体文件绝对路径；空串表示使用系统默认字体
  String get coverFont => prefs.getString(PreferKey.coverFont) ?? '';
  set coverFont(String value) => prefs.setString(PreferKey.coverFont, value);

  bool get coverCustomFontSize =>
      prefs.getBool(PreferKey.coverCustomFontSize) ?? false;
  set coverCustomFontSize(bool value) =>
      prefs.setBool(PreferKey.coverCustomFontSize, value);

  int get coverTitleLargeSize =>
      prefs.getInt(PreferKey.coverTitleLargeSize) ?? 100;
  set coverTitleLargeSize(int value) =>
      prefs.setInt(PreferKey.coverTitleLargeSize, value);

  int get coverTitleSmallSize =>
      prefs.getInt(PreferKey.coverTitleSmallSize) ?? 100;
  set coverTitleSmallSize(int value) =>
      prefs.setInt(PreferKey.coverTitleSmallSize, value);

  int get coverAuthorLargeSize =>
      prefs.getInt(PreferKey.coverAuthorLargeSize) ?? 100;
  set coverAuthorLargeSize(int value) =>
      prefs.setInt(PreferKey.coverAuthorLargeSize, value);

  int get coverAuthorSmallSize =>
      prefs.getInt(PreferKey.coverAuthorSmallSize) ?? 100;
  set coverAuthorSmallSize(int value) =>
      prefs.setInt(PreferKey.coverAuthorSmallSize, value);

  // 两个开关默认 false；本端此前定时任务与 MCP 都随应用常驻，
  // 为保持升级后行为不变，这里默认 true，用户可单独关闭。
  bool get autoTaskServiceEnable =>
      prefs.getBool(PreferKey.autoTaskService) ?? true;
  set autoTaskServiceEnable(bool value) =>
      prefs.setBool(PreferKey.autoTaskService, value);

  bool get mcpServiceEnable => prefs.getBool(PreferKey.mcpService) ?? true;
  set mcpServiceEnable(bool value) =>
      prefs.setBool(PreferKey.mcpService, value);

  /// 欢迎页显示时长（ms，默认 500，0 = 跳过欢迎页）
  int get welcomeShowTime => prefs.getInt(PreferKey.welcomeShowTime) ?? 500;
  set welcomeShowTime(int value) =>
      prefs.setInt(PreferKey.welcomeShowTime, value);

  /// 是否优化渲染
  bool get optimizeRender => prefs.getBool(PreferKey.optimizeRender) ?? false;
  set optimizeRender(bool value) =>
      prefs.setBool(PreferKey.optimizeRender, value);

  // ==================== 日志相关 ====================

  /// 是否记录日志
  bool get recordLog => prefs.getBool(PreferKey.recordLog) ?? false;
  set recordLog(bool value) => prefs.setBool(PreferKey.recordLog, value);

  /// 是否记录堆转储
  bool get recordHeapDump => prefs.getBool(PreferKey.recordHeapDump) ?? false;
  set recordHeapDump(bool value) =>
      prefs.setBool(PreferKey.recordHeapDump, value);

  // ==================== 简繁转换相关 ====================

  /// 简繁转换类型: 0=不转换, 1=繁转简, 2=简转繁
  int get chineseConverterType =>
      prefs.getInt(PreferKey.chineseConverterType) ?? 0;
  set chineseConverterType(int value) =>
      prefs.setInt(PreferKey.chineseConverterType, value);

  // ==================== 备份相关 ====================

  /// 备份路径
  String? get backupPath => prefs.getString(PreferKey.backupPath);
  set backupPath(String? value) {
    // AppConfig.kt 行 198-206: if (value.isNullOrEmpty())
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.backupPath));
    } else {
      unawaited(prefs.setString(PreferKey.backupPath, value));
    }
  }

  /// 是否自动备份
  bool get autoBackup => prefs.getBool(PreferKey.autoBackup) ?? false;
  set autoBackup(bool value) => prefs.setBool(PreferKey.autoBackup, value);

  /// 高亮（标注/规则高亮）唤起方式（AppConfig.highlightActionTrigger）
  ///
  /// 取值见 [HighlightActionTrigger]：默认 click（单击）；longPress 走长按
  /// （不再占用单击）；doubleTap 需双击；off 关闭。
  String get highlightActionTrigger =>
      prefs.getString(PreferKey.highlightActionTrigger) ?? 'click';
  set highlightActionTrigger(String value) =>
      prefs.setString(PreferKey.highlightActionTrigger, value);

  /// 自动备份同时上传 WebDAV（AppConfig.autoBackupWebDav，默认 true）
  bool get autoBackupWebDav =>
      prefs.getBool(PreferKey.autoBackupWebDav) ?? true;
  set autoBackupWebDav(bool value) =>
      prefs.setBool(PreferKey.autoBackupWebDav, value);

  /// 自动备份间隔天数（AppConfig.autoBackupIntervalDays，默认 1，
  /// 至少 1 天）
  int get autoBackupIntervalDays {
    final days = prefs.getInt(PreferKey.autoBackupIntervalDays) ?? 1;
    return days < 1 ? 1 : days;
  }

  set autoBackupIntervalDays(int value) =>
      prefs.setInt(PreferKey.autoBackupIntervalDays, value < 1 ? 1 : value);

  /// 备份范围：'local' 仅本地，'local_webdav' 本地+WebDav（AppConfig.backupScope）
  String get backupScope =>
      prefs.getString(PreferKey.backupScope) ?? 'local_webdav';
  set backupScope(String value) =>
      prefs.setString(PreferKey.backupScope, value);

  // ==================== 工具方法 ====================

  /// 获取默认User-Agent
  String _getDefaultUserAgent() {
    return 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
  }

  /// 清除所有配置
  Future<void> clearAll() async {
    await prefs.clear();
  }

  /// 移除指定配置
  Future<void> remove(String key) async {
    await prefs.remove(key);
  }

  /// 检查是否包含某个键
  bool containsKey(String key) => prefs.containsKey(key);

  // ==================== 图片缓存 ====================

  /// Bitmap 缓存大小（MB），默认 50MB
  int get bitmapCacheSize => prefs.getInt(PreferKey.bitmapCacheSize) ?? 50;
  set bitmapCacheSize(int value) =>
      prefs.setInt(PreferKey.bitmapCacheSize, value);

  /// 图片保留数量（AppConfig.imageRetainNum）
  int get imageRetainNum => prefs.getInt(PreferKey.imageRetainNum) ?? 0;
  set imageRetainNum(int value) =>
      prefs.setInt(PreferKey.imageRetainNum, value);

  // ==================== WebDAV 相关 ====================

  /// WebDAV 服务器 URL（PreferKey.webDavUrl）
  String? get webDavUrl => prefs.getString(PreferKey.webDavUrl);
  set webDavUrl(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.webDavUrl));
    } else {
      unawaited(prefs.setString(PreferKey.webDavUrl, value));
    }
  }

  /// WebDAV 账号（PreferKey.webDavAccount）
  String? get webDavAccount => prefs.getString(PreferKey.webDavAccount);
  set webDavAccount(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.webDavAccount));
    } else {
      unawaited(prefs.setString(PreferKey.webDavAccount, value));
    }
  }

  /// WebDAV 密码（PreferKey.webDavPassword）
  String? get webDavPassword => prefs.getString(PreferKey.webDavPassword);
  set webDavPassword(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.webDavPassword));
    } else {
      unawaited(prefs.setString(PreferKey.webDavPassword, value));
    }
  }

  /// WebDAV 设备名称（用于备份文件名）
  String get webDavDeviceName =>
      prefs.getString(PreferKey.webDavDeviceName) ?? '';
  set webDavDeviceName(String value) =>
      prefs.setString(PreferKey.webDavDeviceName, value);

  /// WebDav 备份保留份数（默认 3，下限 1）
  ///
  /// 备份文件名带日期，每天自动备份会不断累积；上传成功后按份数清理旧文件。
  ///
  /// 上半句照搬：**0 表示不清理**，1 表示只保留最新一份。
  ///
  /// 默认值按本端既有选择保留 **3**（不跟的 0）：默认不清理，
  /// 历史备份会无限累积；本端默认清到 3 份，兼顾空间与可回滚。
  ///
  /// 此前下限写成 1，填 0 会被强制成 1——用户以为「不清理」，实际会把
  /// 历史备份删到只剩一份，与预期完全相反。这里改为允许 0（真的不清理）。
  int get webDavBackupKeepCount {
    final value = prefs.getInt(PreferKey.webDavBackupKeepCount) ?? 3;
    return value < 0 ? 0 : value;
  }

  set webDavBackupKeepCount(int value) {
    unawaited(
      prefs.setInt(PreferKey.webDavBackupKeepCount, value < 0 ? 0 : value),
    );
  }

  /// 恢复缺失的本地书（对应webDavBookAutoRestore，默认关闭）
  ///
  /// 开启后，本地书文件丢失且书籍本身没带 webDav:: 远程地址时，
  /// 会去默认 WebDAV 的 books 目录按相同文件名找回并重新绑定路径。
  /// 默认 false 与一致，也保持升级前「不自动联网找书」的行为。
  bool get webDavBookAutoRestore =>
      prefs.getBool(PreferKey.webDavBookAutoRestore) ?? false;
  set webDavBookAutoRestore(bool value) =>
      prefs.setBool(PreferKey.webDavBookAutoRestore, value);

  /// 当前启用的底栏图集名；空串表示使用内置 Material 图标。
  /// 默认空，保持升级前后底栏外观不变。
  String get bottomBarSkin => prefs.getString(PreferKey.bottomBarSkin) ?? '';
  set bottomBarSkin(String value) =>
      prefs.setString(PreferKey.bottomBarSkin, value);

  /// 自定义 Hosts：JSON 对象字符串，形如
  /// `{"example.com": "1.2.3.4"}` 或 `{"example.com": ["1.2.3.4", "5.6.7.8"]}`。
  /// 对应AppConfig.customHosts / addressCache。默认空 = 系统 DNS，
  /// 保持升级前后行为一致。
  String get customHosts => prefs.getString(PreferKey.customHosts) ?? '';
  set customHosts(String value) =>
      prefs.setString(PreferKey.customHosts, value);

  /// 本地导入书籍后自动上传到 WebDav（对应webDavBookAutoUpload，默认关闭）
  ///
  /// 与「恢复缺失的本地书」配套：开启后导入即上传，另一台设备恢复备份时
  /// 能自动取回文件。默认关闭，避免在用户不知情时把整本书传上去。
  bool get webDavBookAutoUpload =>
      prefs.getBool(PreferKey.webDavBookAutoUpload) ?? false;
  set webDavBookAutoUpload(bool value) {
    unawaited(prefs.setBool(PreferKey.webDavBookAutoUpload, value));
  }

  /// 全文搜索范围：0 全书 / 1 向下 / 2 向上（记住上次选择）
  int get contentSearchScope => prefs.getInt(PreferKey.contentSearchScope) ?? 0;
  set contentSearchScope(int value) {
    unawaited(prefs.setInt(PreferKey.contentSearchScope, value));
  }

  /// 全文搜索是否启用替换净化（默认关，与改造前一致）
  bool get contentSearchReplace =>
      prefs.getBool(PreferKey.contentSearchReplace) ?? false;
  set contentSearchReplace(bool value) {
    unawaited(prefs.setBool(PreferKey.contentSearchReplace, value));
  }

  /// 全文搜索是否按正则匹配（默认关）
  bool get contentSearchRegex =>
      prefs.getBool(PreferKey.contentSearchRegex) ?? false;
  set contentSearchRegex(bool value) {
    unawaited(prefs.setBool(PreferKey.contentSearchRegex, value));
  }

  /// 是否同步书籍进度（AppConfig.syncBookProgress）
  bool get syncBookProgress =>
      prefs.getBool(PreferKey.syncBookProgress) ?? true;
  set syncBookProgress(bool value) =>
      prefs.setBool(PreferKey.syncBookProgress, value);

  /// WebDAV 子目录（AppConfig.webDavDir）
  ///
  /// 默认值 "legava"（AppConfig.kt 行 474 的 "legado"）。
  ///
  /// 注意这是 WebDAV 服务端的目录名：改动只会影响之后写入的备份，
  /// 此前落在 "legado" 目录的历史备份不会随之移动，仍可在设置里
  /// 把本项改回 "legado" 读取它们。
  String? get webDavDir => prefs.getString(PreferKey.webDavDir) ?? 'legava';
  set webDavDir(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.webDavDir));
    } else {
      unawaited(prefs.setString(PreferKey.webDavDir, value));
    }
  }

  /// 增强同步（AppConfig.syncBookProgressPlus）
  bool get syncBookProgressPlus =>
      prefs.getBool(PreferKey.syncBookProgressPlus) ?? false;
  set syncBookProgressPlus(bool value) =>
      prefs.setBool(PreferKey.syncBookProgressPlus, value);

  /// 仅保留最新备份（AppConfig.onlyLatestBackup）
  bool get onlyLatestBackup =>
      prefs.getBool(PreferKey.onlyLatestBackup) ?? true;
  set onlyLatestBackup(bool value) =>
      prefs.setBool(PreferKey.onlyLatestBackup, value);

  /// 自动检查新备份（AppConfig.autoCheckNewBackup）
  bool get autoCheckNewBackup =>
      prefs.getBool(PreferKey.autoCheckNewBackup) ?? true;
  set autoCheckNewBackup(bool value) =>
      prefs.setBool(PreferKey.autoCheckNewBackup, value);

  // ==================== 替换规则相关 ====================

  /// 默认启用替换规则（AppConfig.replaceEnableDefault）
  bool get replaceEnableDefault =>
      prefs.getBool(PreferKey.replaceEnableDefault) ?? true;
  set replaceEnableDefault(bool value) =>
      prefs.setBool(PreferKey.replaceEnableDefault, value);

  /// 按书籍手动选择替换规则（AppConfig.manualReplaceRule）
  ///
  /// 开启后，书籍只应用 `ReadConfig.manualReplaceRuleIds` 里选中的替换规则
  /// （空列表 = 一本都不应用），忽略全局的自动匹配结果。
  bool get manualReplaceRule =>
      prefs.getBool(PreferKey.manualReplaceRule) ?? false;
  set manualReplaceRule(bool value) =>
      prefs.setBool(PreferKey.manualReplaceRule, value);

  // ==================== 更新相关 ====================

  /// 更新目标版本类型
  /// "default_version"=默认, "official_version"=官方,
  /// "beta_release_version"=Beta, "beta_releaseA_version"=BetaA
  ///
  /// : val updateToVariant get() = appCtx.getPrefString(PreferKey.updateToVariant, "default_version")
  String get updateToVariant =>
      prefs.getString(PreferKey.updateToVariant) ?? 'default_version';
  set updateToVariant(String value) =>
      prefs.setString(PreferKey.updateToVariant, value);

  // ==================== 媒体按钮相关 ====================

  /// 是否通过媒体按钮触发朗读（AppConfig.readAloudByMediaButton）
  bool get readAloudByMediaButton =>
      prefs.getBool(PreferKey.readAloudByMediaButton) ?? false;
  set readAloudByMediaButton(bool value) =>
      prefs.setBool(PreferKey.readAloudByMediaButton, value);

  /// 媒体按钮上一曲/下一曲是否切换章节（mediaButtonPerNext）
  bool get mediaButtonPerNext =>
      prefs.getBool(PreferKey.mediaButtonPerNext) ?? false;
  set mediaButtonPerNext(bool value) =>
      prefs.setBool(PreferKey.mediaButtonPerNext, value);

  /// 退出时是否响应媒体按钮（AppConfig.mediaButtonOnExit）
  bool get mediaButtonOnExit =>
      prefs.getBool(PreferKey.mediaButtonOnExit) ?? true;
  set mediaButtonOnExit(bool value) =>
      prefs.setBool(PreferKey.mediaButtonOnExit, value);

  /// 系统媒体控制兼容性变更（systemMediaControlCompatibilityChange）
  bool get systemMediaControlCompatibilityChange =>
      prefs.getBool(PreferKey.systemMediaControlCompatibilityChange) ?? false;
  set systemMediaControlCompatibilityChange(bool value) =>
      prefs.setBool(PreferKey.systemMediaControlCompatibilityChange, value);

  // ==================== TTS朗读 ====================

  /// TTS引擎类型（AppConfig.ttsEngine）
  ///
  /// 为 String? 类型，默认 null（表示使用系统 TTS）
  String? get ttsEngine => prefs.getString(PreferKey.ttsEngine);
  set ttsEngine(String? value) {
    if (value == null) {
      unawaited(prefs.remove(PreferKey.ttsEngine));
    } else {
      unawaited(prefs.setString(PreferKey.ttsEngine, value));
    }
  }

  /// HTTP TTS ID（AppConfig.httpTTSId）
  int get httpTTSId => prefs.getInt(PreferKey.httpTTSId) ?? -1;
  set httpTTSId(int value) => prefs.setInt(PreferKey.httpTTSId, value);

  // ==================== 朗读相关 ====================

  /// 忽略音频焦点（AppConfig.ignoreAudioFocus Line 60-62）
  bool get ignoreAudioFocus =>
      prefs.getBool(PreferKey.ignoreAudioFocus) ?? false;
  set ignoreAudioFocus(bool value) =>
      prefs.setBool(PreferKey.ignoreAudioFocus, value);

  /// 来电时暂停朗读（AppConfig.pauseReadAloudWhilePhoneCalls Line 64-66）
  bool get pauseReadAloudWhilePhoneCalls =>
      prefs.getBool(PreferKey.pauseReadAloudWhilePhoneCalls) ?? false;
  set pauseReadAloudWhilePhoneCalls(bool value) =>
      prefs.setBool(PreferKey.pauseReadAloudWhilePhoneCalls, value);

  /// 朗读时保持唤醒（AppConfig.readAloudWakeLock Line 68-70）
  /// 默认值pref_config_aloud.xml:24（defaultValue="false"）
  bool get readAloudWakeLock =>
      prefs.getBool(PreferKey.readAloudWakeLock) ?? false;
  set readAloudWakeLock(bool value) =>
      prefs.setBool(PreferKey.readAloudWakeLock, value);

  /// 音频播放时保持唤醒（AppConfig.audioPlayUseWakeLock）
  bool get audioPlayUseWakeLock =>
      prefs.getBool(PreferKey.audioPlayWakeLock) ?? false;
  set audioPlayUseWakeLock(bool value) =>
      prefs.setBool(PreferKey.audioPlayWakeLock, value);

  /// 按页朗读（AppConfig.readAloudByPage Line 72-74）
  bool get readAloudByPage => prefs.getBool(PreferKey.readAloudByPage) ?? false;
  set readAloudByPage(bool value) =>
      prefs.setBool(PreferKey.readAloudByPage, value);

  /// 系统朗读断句模式（对应上游 PreferKey.systemSpeechPunctuation，默认 auto）
  String get systemSpeechPunctuation =>
      prefs.getString(PreferKey.systemSpeechPunctuation) ?? 'auto';
  set systemSpeechPunctuation(String value) =>
      prefs.setString(PreferKey.systemSpeechPunctuation, value);

  /// 点击「应用辞典」时直接打开默认辞典（默认 false）
  bool get externalDictDirectLaunch =>
      prefs.getBool(PreferKey.externalDictDirectLaunch) ?? false;
  set externalDictDirectLaunch(bool value) =>
      prefs.setBool(PreferKey.externalDictDirectLaunch, value);

  /// 默认外部辞典（'' = 自动第一个可用）
  String get externalDictApp =>
      prefs.getString(PreferKey.externalDictApp) ?? '';
  set externalDictApp(String value) =>
      prefs.setString(PreferKey.externalDictApp, value);

  /// 质感视效（上游 AppConfig.qualityVisual，默认开启；关闭回到原界面）
  bool get qualityVisual => prefs.getBool(PreferKey.qualityVisual) ?? true;
  set qualityVisual(bool value) =>
      prefs.setBool(PreferKey.qualityVisual, value);

  /// 封面旋转（上游 AppConfig.coverRotation，默认开启）
  bool get coverRotation => prefs.getBool(PreferKey.coverRotation) ?? true;
  set coverRotation(bool value) =>
      prefs.setBool(PreferKey.coverRotation, value);

  /// 平板/折叠屏优化（上游 12/29，默认 false）
  bool get tabletFoldOptimization =>
      prefs.getBool(PreferKey.tabletFoldOptimization) ?? false;
  set tabletFoldOptimization(bool value) =>
      prefs.setBool(PreferKey.tabletFoldOptimization, value);

  /// 设置页双栏显示（上游 12/23，默认 false）
  bool get settingsTwoPane => prefs.getBool(PreferKey.settingsTwoPane) ?? false;
  set settingsTwoPane(bool value) =>
      prefs.setBool(PreferKey.settingsTwoPane, value);

  /// 仿真翻页回滑取消（默认 false，对应上游 PreferKey.simulationCancelOnReverse）
  bool get simulationCancelOnReverse =>
      prefs.getBool(PreferKey.simulationCancelOnReverse) ?? false;
  set simulationCancelOnReverse(bool value) =>
      prefs.setBool(PreferKey.simulationCancelOnReverse, value);

  /// 自定义音频缓存目录（对应上游 PreferKey.audioCacheTreeUri 的跨平台等价路径）
  String? get audioCacheFolder => prefs.getString(PreferKey.audioCacheTreeUri);
  set audioCacheFolder(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.audioCacheTreeUri));
    } else {
      unawaited(prefs.setString(PreferKey.audioCacheTreeUri, value));
    }
  }

  /// 流式朗读音频（AppConfig.streamReadAloudAudio Line 76-78）
  bool get streamReadAloudAudio =>
      prefs.getBool(PreferKey.streamReadAloudAudio) ?? false;
  set streamReadAloudAudio(bool value) =>
      prefs.setBool(PreferKey.streamReadAloudAudio, value);

  /// TTS 语速（AppConfig.ttsSpeechRate Line 142-143）
  /// 默认 TTS 语速（AppConfig.defaultSpeechRate）
  static const int defaultSpeechRate = 5;

  /// 范围：0-20，默认 5（对应 1.0x 速度）
  int get ttsSpeechRate =>
      prefs.getInt(PreferKey.ttsSpeechRate) ?? defaultSpeechRate;
  set ttsSpeechRate(int value) => prefs.setInt(PreferKey.ttsSpeechRate, value);

  /// 跟随系统语速（AppConfig.ttsFlowSys）
  bool get ttsFlowSys => prefs.getBool(PreferKey.ttsFollowSys) ?? true;
  set ttsFlowSys(bool value) => prefs.setBool(PreferKey.ttsFollowSys, value);

  /// 实际播放语速档位（speechRatePlay）
  int get speechRatePlay => ttsFlowSys ? defaultSpeechRate : ttsSpeechRate;

  /// 漫画 UI 模式（AppConfig.showMangaUi）
  bool get showMangaUi => prefs.getBool(PreferKey.showMangaUi) ?? true;
  set showMangaUi(bool value) => prefs.setBool(PreferKey.showMangaUi, value);

  /// TTS 定时关闭时间（分钟）（AppConfig.ttsTimer Line 131-132）
  /// 可选值：0, 5, 10, 15, 30, 60, 90, 180
  int get ttsTimer => prefs.getInt(PreferKey.ttsTimer) ?? 0;
  set ttsTimer(int value) => prefs.setInt(PreferKey.ttsTimer, value);

  /// 首次朗读起始位置（AppConfig.readAloudStartAtSentence Line 732-734）
  ///
  /// 取值为 [PreferKey.readAloudStart]："sentence"（默认）句首起读；
  /// "page" 页首起读。默认句首与一致。
  bool get readAloudStartAtSentence =>
      (prefs.getString(PreferKey.readAloudStart) ?? 'sentence') != 'page';
  set readAloudStartAtSentence(bool value) =>
      prefs.setString(PreferKey.readAloudStart, value ? 'sentence' : 'page');

  /// 手动翻页时跟随朗读（AppConfig.readAloudFollowManualPage Line 735-736）
  ///
  /// 开启后手动翻页会从新显示的页重新起读，朗读不中断；
  /// 关闭时朗读保持原位继续（与显示页脱离）。
  bool get readAloudFollowManualPage =>
      prefs.getBool(PreferKey.readAloudFollowManualPage) ?? false;
  set readAloudFollowManualPage(bool value) =>
      prefs.setBool(PreferKey.readAloudFollowManualPage, value);

  /// 定时对话框偏好（AppConfig.sleepTimerPreferChapter Line 435-438）
  ///
  /// true 表示用户在定时对话框里最后选择的是「按章节」，
  /// 之后点「+10 分钟」按钮时优先按章节步进（与行为一致）。
  bool get sleepTimerPreferChapter =>
      prefs.getBool(PreferKey.sleepTimerPreferChapter) ?? false;
  set sleepTimerPreferChapter(bool value) =>
      prefs.setBool(PreferKey.sleepTimerPreferChapter, value);

  /// 定时对话框上次自定义的分钟数（SleepTimerDialog 的 lastSleepTimer）
  int get lastSleepTimer => prefs.getInt(PreferKey.lastSleepTimer) ?? 0;
  set lastSleepTimer(int value) =>
      prefs.setInt(PreferKey.lastSleepTimer, value);

  /// 定时对话框上次自定义的章节数（SleepTimerDialog 的 lastSleepChapter）
  int get lastSleepChapter => prefs.getInt(PreferKey.lastSleepChapter) ?? 0;
  set lastSleepChapter(int value) =>
      prefs.setInt(PreferKey.lastSleepChapter, value);

  // ==================== 书籍相关 ====================

  /// 目录是否显示字数（AppConfig.tocCountWords）
  bool get tocCountWords => prefs.getBool(PreferKey.tocCountWords) ?? true;
  set tocCountWords(bool value) =>
      prefs.setBool(PreferKey.tocCountWords, value);

  /// 目录是否使用替换规则（AppConfig.tocUiUseReplace）
  bool get tocUiUseReplace => prefs.getBool(PreferKey.tocUiUseReplace) ?? false;
  set tocUiUseReplace(bool value) =>
      prefs.setBool(PreferKey.tocUiUseReplace, value);

  // ==================== 搜索相关 ====================

  /// 搜索范围（AppConfig.searchScope）
  String get searchScope => prefs.getString(PreferKey.searchScope) ?? '';
  set searchScope(String value) =>
      prefs.setString(PreferKey.searchScope, value);

  /// 搜索分组（AppConfig.searchGroup）
  String get searchGroup => prefs.getString(PreferKey.searchGroup) ?? '';
  set searchGroup(String value) =>
      prefs.setString(PreferKey.searchGroup, value);

  /// 精确搜索模式（PreferKey.precisionSearch）
  ///
  /// 如果为 true，则只搜索书名或作者完全包含关键词的结果
  bool get precisionSearch => prefs.getBool(PreferKey.precisionSearch) ?? false;
  set precisionSearch(bool value) =>
      prefs.setBool(PreferKey.precisionSearch, value);

  /// 搜索结果标识读过的书籍（AppConfig.showSearchReadRecord，
  /// 默认 true）
  ///
  /// 开启后，不在书架但有阅读记录的书籍在搜索结果里显示橙点。
  bool get showSearchReadRecord =>
      prefs.getBool(PreferKey.showSearchReadRecord) ?? true;
  set showSearchReadRecord(bool value) =>
      prefs.setBool(PreferKey.showSearchReadRecord, value);

  /// 是否显示搜索/输入历史记录（默认 true）
  ///
  /// 只控制历史记录的展示，不停止记录；关闭后重新打开仍能看到原历史。
  bool get showSearchHistory =>
      prefs.getBool(PreferKey.showSearchHistory) ?? true;
  set showSearchHistory(bool value) =>
      prefs.setBool(PreferKey.showSearchHistory, value);

  /// 是否记录搜索/输入历史（默认 true）；关闭后不再写入新历史
  bool get recordSearchHistory =>
      prefs.getBool(PreferKey.recordSearchHistory) ?? true;
  set recordSearchHistory(bool value) =>
      prefs.setBool(PreferKey.recordSearchHistory, value);

  /// 搜索结果过滤词（PreferKey.searchResultFilter）
  ///
  /// 一行一个词；命中书名/作者/分类（忽略大小写）的搜索结果会被剔除。
  String get searchResultFilter =>
      prefs.getString(PreferKey.searchResultFilter) ?? '';
  set searchResultFilter(String value) =>
      prefs.setString(PreferKey.searchResultFilter, value);

  /// 线程池大小（AppConfig.threadCount）
  ///
  /// 默认 32，对齐07/04 调整；老用户已存储的值不受影响。
  int get threadCount => prefs.getInt(PreferKey.threadCount) ?? 32;
  set threadCount(int value) => prefs.setInt(PreferKey.threadCount, value);

  // ==================== 阅读记录相关 ====================

  /// 启用阅读记录（AppConfig.enableReadRecord）
  ///
  /// 如果为 true，则记录阅读时间和阅读历史
  bool get enableReadRecord =>
      prefs.getBool(PreferKey.enableReadRecord) ?? true;
  set enableReadRecord(bool value) =>
      prefs.setBool(PreferKey.enableReadRecord, value);

  /// 启用 RSS 阅读记录（对应AppConfig.enableRssReadRecord，默认开启）
  ///
  /// 把「按源开关」改成了全局开关：RSS 源数量多，逐源配置成本高，
  /// 且用户的心智是「要不要记阅读历史」而不是「哪个源要记」。
  bool get enableRssReadRecord =>
      prefs.getBool(PreferKey.enableRssReadRecord) ?? true;
  set enableRssReadRecord(bool value) {
    unawaited(prefs.setBool(PreferKey.enableRssReadRecord, value));
  }

  /// 漫画横向阅读时从右往左翻页（对应mangaRightToLeft，默认关）
  bool get mangaRightToLeft =>
      prefs.getBool(PreferKey.mangaRightToLeft) ?? false;
  set mangaRightToLeft(bool value) {
    unawaited(prefs.setBool(PreferKey.mangaRightToLeft, value));
  }

  /// 修改书名 / 作者时是否同步书签与阅读记录（对应bookMetadataSync）
  ///
  /// - `'never'`（默认）只改书籍本身
  /// - `'ask'` 保存前询问一次
  /// - `'always'` 直接同步
  ///
  /// 高亮（划线）不受此开关控制：它按 bookUrl 归属书籍，只缓存书名作者，
  /// 每次保存都会顺带刷新。
  String get bookMetadataSync =>
      prefs.getString(PreferKey.bookMetadataSync) ?? 'never';
  set bookMetadataSync(String value) {
    unawaited(prefs.setString(PreferKey.bookMetadataSync, value));
  }

  /// 代码编辑器字号（对应editFontScale，默认 16）
  int get editFontScale => prefs.getInt(PreferKey.editFontScale) ?? 16;
  set editFontScale(int value) {
    unawaited(prefs.setInt(PreferKey.editFontScale, value));
  }

  /// 代码编辑器是否自动换行（对应editAutoWrap，默认开）
  bool get editAutoWrap => prefs.getBool(PreferKey.editAutoWrap) ?? true;
  set editAutoWrap(bool value) {
    unawaited(prefs.setBool(PreferKey.editAutoWrap, value));
  }

  /// 代码编辑器是否自动补全（对应editAutoComplete，默认开）
  bool get editAutoComplete =>
      prefs.getBool(PreferKey.editAutoComplete) ?? true;
  set editAutoComplete(bool value) {
    unawaited(prefs.setBool(PreferKey.editAutoComplete, value));
  }

  /// 代码编辑器浅色主题序号（默认 0）
  int get editTheme => prefs.getInt(PreferKey.editTheme) ?? 0;
  set editTheme(int value) {
    unawaited(prefs.setInt(PreferKey.editTheme, value));
  }

  /// 正文编辑时隐藏图片标记（默认关，保持原有编辑行为）
  bool get contentEditPlainText =>
      prefs.getBool(PreferKey.contentEditPlainText) ?? false;
  set contentEditPlainText(bool value) {
    unawaited(prefs.setBool(PreferKey.contentEditPlainText, value));
  }

  /// 代码编辑器深色主题序号（对应editThemeDark，默认 0）
  int get editThemeDark => prefs.getInt(PreferKey.editThemeDark) ?? 0;
  set editThemeDark(int value) {
    unawaited(prefs.setInt(PreferKey.editThemeDark, value));
  }

  /// 自绘封面是否保留书名/作者里的标点（对应coverKeepPunctuation，默认关）
  ///
  /// 关闭时按行为用 `(\p{P})+` 去掉所有标点——「全民领主：从零开始…1-净土乱」
  /// 会变成「全民领主从零开始…1净土乱」；打开后按原样绘制。
  bool get coverKeepPunctuation =>
      prefs.getBool(PreferKey.coverKeepPunctuation) ?? false;
  set coverKeepPunctuation(bool value) {
    unawaited(prefs.setBool(PreferKey.coverKeepPunctuation, value));
  }

  /// 发现页是否显示全部分类（对应showExploreCategories，默认关）
  ///
  /// 只在从发现 Tab 进入书源发现列表时生效：打开后顶部按发现规则里的分类
  /// 生成标签栏，可直接切换分类。
  bool get showExploreCategories =>
      prefs.getBool(PreferKey.showExploreCategories) ?? false;
  set showExploreCategories(bool value) {
    unawaited(prefs.setBool(PreferKey.showExploreCategories, value));
  }

  /// 漫画长按保存图片（对应mangaLongClickSaveImage，默认开）
  bool get mangaLongClickSaveImage =>
      prefs.getBool(PreferKey.mangaLongClickSaveImage) ?? true;
  set mangaLongClickSaveImage(bool value) {
    unawaited(prefs.setBool(PreferKey.mangaLongClickSaveImage, value));
  }

  /// 阅读页点击图片的处理方式（对应clickImgWay，默认 null = 沿用旧行为）
  ///
  /// - null/其他：沿用 previewImageByClick（点图预览开关）
  /// - '1'：点图预览
  /// - '3'：不处理（点击穿透，用于避免误触）
  /// - '4'：双击才预览
  /// - '2'：兼容处理，图片自带 click 链接时先跳转，否则按预览开关处理
  String? get clickImgWay => prefs.getString(PreferKey.clickImgWay);
  set clickImgWay(String? value) {
    unawaited(prefs.setString(PreferKey.clickImgWay, value ?? ''));
  }

  /// 长按时选择整段而不是一个词（对应longPressSelectParagraph，默认关）
  bool get longPressSelectParagraph =>
      prefs.getBool(PreferKey.longPressSelectParagraph) ?? false;
  set longPressSelectParagraph(bool value) {
    unawaited(prefs.setBool(PreferKey.longPressSelectParagraph, value));
  }

  /// 阅读记录统计区是否用简单布局（对应readRecordSimpleLayout，默认开）
  ///
  /// 开：一行紧凑数字；关：带前几本书封面的增强卡片。
  bool get readRecordSimpleLayout =>
      prefs.getBool(PreferKey.readRecordSimpleLayout) ?? true;
  set readRecordSimpleLayout(bool value) {
    unawaited(prefs.setBool(PreferKey.readRecordSimpleLayout, value));
  }

  /// 增强卡片是否固定在顶部（对应readRecordFixedCard，默认开）
  ///
  /// 关掉后卡片并入列表头部，随列表一起滚动（仅在非简单布局时生效）。
  bool get readRecordFixedCard =>
      prefs.getBool(PreferKey.readRecordFixedCard) ?? true;
  set readRecordFixedCard(bool value) {
    unawaited(prefs.setBool(PreferKey.readRecordFixedCard, value));
  }

  /// 阅读记录时长是否按「天」显示（对应readRecordUseDays，默认关）
  ///
  /// 关闭时小时不折算成天：30 小时显示「30小时」，而不是「1天2小时」。
  bool get readRecordUseDays =>
      prefs.getBool(PreferKey.readRecordUseDays) ?? false;
  set readRecordUseDays(bool value) {
    unawaited(prefs.setBool(PreferKey.readRecordUseDays, value));
  }

  /// 阅读记录页是否显示秒数（D1）
  ///
  /// 关闭后超过 1 小时的时长省略秒，避免列表里出现「2小时15分43秒」这类长文本
  bool get readRecordShowSeconds =>
      prefs.getBool(PreferKey.readRecordShowSeconds) ?? false;
  set readRecordShowSeconds(bool value) =>
      prefs.setBool(PreferKey.readRecordShowSeconds, value);

  /// 阅读记录页是否使用卡片布局（D1）
  bool get readRecordCardLayout =>
      prefs.getBool(PreferKey.readRecordCardLayout) ?? true;
  set readRecordCardLayout(bool value) =>
      prefs.setBool(PreferKey.readRecordCardLayout, value);

  /// 启用段评（AppConfig.enableReview Line 181）
  ///
  /// 如果为 true，则在标题和正文后添加 reviewChar
  bool get enableReview => prefs.getBool(PreferKey.enableReview) ?? false;
  set enableReview(bool value) => prefs.setBool(PreferKey.enableReview, value);

  /// 文本可选择（AppConfig.textSelectAble Line 38）
  ///
  /// 如果为 true，则允许长按选择文本
  bool get textSelectAble => prefs.getBool(PreferKey.textSelectAble) ?? true;
  set textSelectAble(bool value) =>
      prefs.setBool(PreferKey.textSelectAble, value);

  // ==================== 预下载相关 ====================

  /// 预下载章节数量（AppConfig.preDownloadNum）
  ///
  /// 默认值为 2，对齐07/04 调整；老用户已存储的值不受影响。
  int get preDownloadNum => prefs.getInt(PreferKey.preDownloadNum) ?? 2;
  set preDownloadNum(int value) =>
      prefs.setInt(PreferKey.preDownloadNum, value);

  /// 点击图片预览图片（AppConfig.previewImageByClick Line 451-455）
  ///
  /// 如果为 true，点击正文中的图片时会显示大图预览对话框
  bool get previewImageByClick =>
      prefs.getBool(PreferKey.previewImageByClick) ?? false;
  set previewImageByClick(bool value) =>
      prefs.setBool(PreferKey.previewImageByClick, value);

  /// 下拉切换书签（AppConfig.pullToToggleBookmark Line 848）
  ///
  /// 开启后：阅读页向下拉可切换当前页书签（有则删、无则加）。默认关闭 ——
  /// 这是会改变用户数据的手势，不该默认启用。
  bool get pullToToggleBookmark =>
      prefs.getBool(PreferKey.pullToToggleBookmark) ?? false;
  set pullToToggleBookmark(bool value) =>
      prefs.setBool(PreferKey.pullToToggleBookmark, value);

  /// 下拉书签阈值（AppConfig.pullBookmarkDistance Line 851）
  ///
  /// 0 表示用默认值（touchSlop * 6），实际取值见 [resolvePullBookmarkDistance]。
  int get pullBookmarkDistance =>
      prefs.getInt(PreferKey.pullBookmarkDistance) ?? 0;
  set pullBookmarkDistance(int value) =>
      prefs.setInt(PreferKey.pullBookmarkDistance, value);

  // ==================== 漫画阅读相关 ====================

  /// 隐藏漫画标题（AppConfig.hideMangaTitle）
  ///
  /// 如果为 true，则不显示漫画章节的标题页
  bool get hideMangaTitle => prefs.getBool(PreferKey.hideMangaTitle) ?? false;
  set hideMangaTitle(bool value) =>
      prefs.setBool(PreferKey.hideMangaTitle, value);

  /// 漫画底部配置（AppConfig.mangaFooterConfig Line 138-140）
  ///
  /// JSON 字符串，存储 MangaFooterConfig 序列化后的数据
  String get mangaFooterConfig =>
      prefs.getString(PreferKey.mangaFooterConfig) ?? '';
  set mangaFooterConfig(String value) =>
      prefs.setString(PreferKey.mangaFooterConfig, value);

  /// 漫画颜色滤镜配置（AppConfig.mangaColorFilter Line 142-144）
  ///
  /// JSON 字符串，存储 MangaColorFilterConfig 序列化后的数据
  String get mangaColorFilter =>
      prefs.getString(PreferKey.mangaColorFilter) ?? '';
  set mangaColorFilter(String value) =>
      prefs.setString(PreferKey.mangaColorFilter, value);

  /// 启用漫画电子墨水模式（AppConfig.enableMangaEInk Line 146-148）
  bool get enableMangaEInk => prefs.getBool(PreferKey.enableMangaEInk) ?? false;
  set enableMangaEInk(bool value) =>
      prefs.setBool(PreferKey.enableMangaEInk, value);

  /// 漫画电子墨水阈值（AppConfig.mangaEInkThreshold Line 150-152）
  int get mangaEInkThreshold =>
      prefs.getInt(PreferKey.mangaEInkThreshold) ?? 150;
  set mangaEInkThreshold(int value) =>
      prefs.setInt(PreferKey.mangaEInkThreshold, value);

  /// 启用漫画灰度模式（AppConfig.enableMangaGray Line 154-156）
  bool get enableMangaGray => prefs.getBool(PreferKey.enableMangaGray) ?? false;
  set enableMangaGray(bool value) =>
      prefs.setBool(PreferKey.enableMangaGray, value);

  /// 启用漫画横向滚动（AppConfig.enableMangaHorizontalScroll）
  bool get enableMangaHorizontalScroll =>
      prefs.getBool(PreferKey.enableMangaHorizontalScroll) ?? false;
  set enableMangaHorizontalScroll(bool value) =>
      prefs.setBool(PreferKey.enableMangaHorizontalScroll, value);

  /// 禁用漫画缩放（AppConfig.disableMangaScale）
  bool get disableMangaScale =>
      prefs.getBool(PreferKey.disableMangaScale) ?? true;
  set disableMangaScale(bool value) =>
      prefs.setBool(PreferKey.disableMangaScale, value);

  /// 禁用点击翻页（AppConfig.disableClickScroll）
  bool get disableClickScroll =>
      prefs.getBool(PreferKey.disableClickScroll) ?? false;
  set disableClickScroll(bool value) =>
      prefs.setBool(PreferKey.disableClickScroll, value);

  /// 漫画预下载数量（AppConfig.mangaPreDownloadNum）
  int get mangaPreDownloadNum =>
      prefs.getInt(PreferKey.mangaPreDownloadNum) ?? 10;
  set mangaPreDownloadNum(int value) =>
      prefs.setInt(PreferKey.mangaPreDownloadNum, value);

  /// 漫画自动翻页速度（AppConfig.mangaAutoPageSpeed）
  int get mangaAutoPageSpeed => prefs.getInt(PreferKey.mangaAutoPageSpeed) ?? 3;
  set mangaAutoPageSpeed(int value) =>
      prefs.setInt(PreferKey.mangaAutoPageSpeed, value);

  /// 禁用横向翻页吸附（AppConfig.disableHorizontalPageSnap）
  bool get disableHorizontalPageSnap =>
      prefs.getBool(PreferKey.disableHorizontalPageSnap) ?? false;
  set disableHorizontalPageSnap(bool value) =>
      prefs.setBool(PreferKey.disableHorizontalPageSnap, value);

  /// 禁用漫画翻页动画（AppConfig.disableMangaPageAnim）
  bool get disableMangaPageAnim =>
      prefs.getBool(PreferKey.disableMangaPageAnim) ?? false;
  set disableMangaPageAnim(bool value) =>
      prefs.setBool(PreferKey.disableMangaPageAnim, value);

  /// 自动换源（AppConfig.autoChangeSource）
  ///
  /// 如果为 true，当书源失效时自动尝试换源
  bool get autoChangeSource =>
      prefs.getBool(PreferKey.autoChangeSource) ?? true;
  set autoChangeSource(bool value) =>
      prefs.setBool(PreferKey.autoChangeSource, value);

  // ==================== 书架排序相关 ====================

  /// 书架排序方式（AppConfig.bookshelfSort Line 48-52）
  ///
  /// 0 - 按 durChapterTime 降序（最后阅读时间，默认）
  /// 1 - 按 latestChapterTime 降序（最新章节更新时间）
  /// 2 - 按 name 中文排序（书名）
  /// 3 - 按 order 升序（手动排序）
  int get bookshelfSort => prefs.getInt(PreferKey.bookshelfSort) ?? 0;
  set bookshelfSort(int value) => prefs.setInt(PreferKey.bookshelfSort, value);

  /// 按分组获取书籍排序方式（AppConfig.getBookSortByGroupId）
  Future<int> getBookSortByGroupId(int groupId) async {
    final group = await appDb.bookGroupDao.getByID(groupId);
    if (group == null) {
      return bookshelfSort;
    }
    return group.getRealBookSort(bookshelfSort);
  }

  /// 点击书名打开书籍详情（AppConfig.openBookInfoByClickTitle）
  bool get openBookInfoByClickTitle =>
      prefs.getBool(PreferKey.openBookInfoByClickTitle) ?? true;
  set openBookInfoByClickTitle(bool value) =>
      prefs.setBool(PreferKey.openBookInfoByClickTitle, value);

  /// 网格布局的书名显示方式（对应showBooknameLayout，默认 0）
  ///
  /// - 0 书名在封面下方
  /// - 1 不显示书名
  /// - 2 书名叠加在封面底部（对应item_bookshelf_grid2，带底部渐变遮罩）
  ///
  /// 只对网格生效：在列表布局下会把这个选项隐藏。
  int get showBooknameLayout => prefs.getInt(PreferKey.showBooknameLayout) ?? 0;
  set showBooknameLayout(int value) {
    unawaited(prefs.setInt(PreferKey.showBooknameLayout, value));
  }

  /// 书架条目边距（对应bookshelfMargin，默认 12）
  ///
  /// 网格布局下每个条目四周留这么多，相邻两项间距是它的两倍；
  /// 列表布局只作用于上下。首行顶部 / 末行底部额外加 24，给顶栏和底部留白。
  int get bookshelfMargin => prefs.getInt(PreferKey.bookshelfMargin) ?? 12;
  set bookshelfMargin(int value) {
    unawaited(prefs.setInt(PreferKey.bookshelfMargin, value));
  }

  /// 书架布局样式（AppConfig.bookshelfLayout Line 167-170）
  ///
  /// 0 - 网格视图（grid）
  /// 1 - 列表视图（list）
  int get bookshelfLayout => prefs.getInt(PreferKey.bookshelfLayout) ?? 0;
  set bookshelfLayout(int value) =>
      prefs.setInt(PreferKey.bookshelfLayout, value);

  /// 订阅源管理布局样式（Flutter 优化：仅列表布局）
  ///
  /// 0 - 网格视图（grid，默认）
  /// 1 - 列表视图（list）
  int get rssSourceLayout => prefs.getInt(PreferKey.rssSourceLayout) ?? 0;
  set rssSourceLayout(int value) =>
      prefs.setInt(PreferKey.rssSourceLayout, value);

  /// 保存标签页位置（AppConfig.saveTabPosition）
  ///
  /// 为 Int 类型，存储书架 Tab 的位置索引，默认 0
  int get saveTabPosition => prefs.getInt(PreferKey.saveTabPosition) ?? 0;
  set saveTabPosition(int value) =>
      prefs.setInt(PreferKey.saveTabPosition, value);

  // ==================== 书架显示设置 ====================

  /// 分组样式（AppConfig.bookGroupStyle Line 138-142）
  ///
  /// 0 - 不分组
  /// 1 - 按分组显示
  int get bookGroupStyle => prefs.getInt(PreferKey.bookGroupStyle) ?? 0;
  set bookGroupStyle(int value) =>
      prefs.setInt(PreferKey.bookGroupStyle, value);

  /// 显示未读章节数（AppConfig.showUnread Line 143-146）
  bool get showUnread => prefs.getBool(PreferKey.showUnread) ?? true;
  set showUnread(bool value) => prefs.setBool(PreferKey.showUnread, value);

  /// 显示最后更新时间（AppConfig.showLastUpdateTime Line 147-150）
  bool get showLastUpdateTime =>
      prefs.getBool(PreferKey.showLastUpdateTime) ?? false;
  set showLastUpdateTime(bool value) =>
      prefs.setBool(PreferKey.showLastUpdateTime, value);

  /// 显示等待更新数（AppConfig.showWaitUpCount Line 151-154）
  bool get showWaitUpCount => prefs.getBool(PreferKey.showWaitUpCount) ?? false;
  set showWaitUpCount(bool value) =>
      prefs.setBool(PreferKey.showWaitUpCount, value);

  /// 显示书架快速滚动条（AppConfig.showBookshelfFastScroller Line 155-158）
  bool get showBookshelfFastScroller =>
      prefs.getBool(PreferKey.showBookshelfFastScroller) ?? false;
  set showBookshelfFastScroller(bool value) =>
      prefs.setBool(PreferKey.showBookshelfFastScroller, value);

  // ==================== 书籍导入相关 ====================

  /// 书籍导入文件名规则（AppConfig.bookImportFileName）
  ///
  /// 用户自定义 JavaScript 脚本，用于从文件名中提取书名和作者
  /// 脚本中可以使用 src 变量（文件名），需要定义 author 和 name 变量
  ///
  /// 示例脚本：
  /// ```javascript
  /// var author = src.match(/作者：(.+)/)?.[1] || "";
  /// var name = src.replace(/作者：.*/, "").trim();
  /// ```
  String? get bookImportFileName =>
      prefs.getString(PreferKey.bookImportFileName);
  set bookImportFileName(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.bookImportFileName));
    } else {
      unawaited(prefs.setString(PreferKey.bookImportFileName, value));
    }
  }

  // ==================== 书源/RSS 导入相关 ====================

  /// 导入时是否保持名称（AppConfig.importKeepName）
  bool get importKeepName => prefs.getBool(PreferKey.importKeepName) ?? false;
  set importKeepName(bool value) =>
      prefs.setBool(PreferKey.importKeepName, value);

  /// 导入时是否保持分组（AppConfig.importKeepGroup）
  bool get importKeepGroup => prefs.getBool(PreferKey.importKeepGroup) ?? false;
  set importKeepGroup(bool value) =>
      prefs.setBool(PreferKey.importKeepGroup, value);

  /// 导入时是否保持启用状态（AppConfig.importKeepEnable）
  bool get importKeepEnable =>
      prefs.getBool(PreferKey.importKeepEnable) ?? false;
  set importKeepEnable(bool value) =>
      prefs.setBool(PreferKey.importKeepEnable, value);

  // ==================== 字体相关 ====================

  /// 字体文件夹路径（PreferKey.fontFolder）
  String? get fontFolder => prefs.getString(PreferKey.fontFolder);
  set fontFolder(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.fontFolder));
    } else {
      unawaited(prefs.setString(PreferKey.fontFolder, value));
    }
  }

  /// 系统字体类型（AppConfig.systemTypefaces）
  ///
  /// 注意: Android 端为 Int 类型（使用 Typeface 枚举索引），
  /// Flutter 端为保持跨平台兼容性使用 String 类型，
  /// 取值: "Default", "Serif", "Sans-serif", "Monospace" 等
  String get systemTypefaces =>
      prefs.getString(PreferKey.systemTypefaces) ?? 'Default';
  set systemTypefaces(String value) =>
      prefs.setString(PreferKey.systemTypefaces, value);

  // ==================== 批量换源相关 ====================

  /// 批量换源延迟时间（秒）（AppConfig.batchChangeSourceDelay）
  ///
  /// 默认值为 0，表示无延迟
  int get batchChangeSourceDelay =>
      prefs.getInt(PreferKey.batchChangeSourceDelay) ?? 0;
  set batchChangeSourceDelay(int value) =>
      prefs.setInt(PreferKey.batchChangeSourceDelay, value);

  /// 内容选择朗读模式（AppConfig.contentSelectSpeakMod）
  ///
  /// 0=不朗读, 1=朗读
  int get contentSelectSpeakMod =>
      prefs.getInt(PreferKey.contentSelectSpeakMod) ?? 0;
  set contentSelectSpeakMod(int value) =>
      prefs.setInt(PreferKey.contentSelectSpeakMod, value);

  // ==================== 换源相关 ====================

  /// 换源时检查作者（AppConfig.changeSourceCheckAuthor）
  bool get changeSourceCheckAuthor =>
      prefs.getBool(PreferKey.changeSourceCheckAuthor) ?? true;
  set changeSourceCheckAuthor(bool value) =>
      prefs.setBool(PreferKey.changeSourceCheckAuthor, value);

  /// 换源时加载详情（AppConfig.changeSourceLoadInfo）
  bool get changeSourceLoadInfo =>
      prefs.getBool(PreferKey.changeSourceLoadInfo) ?? false;
  set changeSourceLoadInfo(bool value) =>
      prefs.setBool(PreferKey.changeSourceLoadInfo, value);

  /// 换源时加载目录（AppConfig.changeSourceLoadToc）
  bool get changeSourceLoadToc =>
      prefs.getBool(PreferKey.changeSourceLoadToc) ?? false;
  set changeSourceLoadToc(bool value) =>
      prefs.setBool(PreferKey.changeSourceLoadToc, value);

  /// 换源时加载字数（对应AppConfig.changeSourceLoadWordCount）
  ///
  /// getter 会在「按响应时间排序」或「字数过滤非关闭」时强制视为开启，
  /// 否则这两种模式拿不到测量值。关闭时联动归零这两项（ setter 语义）。
  bool get changeSourceLoadWordCount =>
      (prefs.getBool(PreferKey.changeSourceLoadWordCount) ?? false) ||
      changeSourceSortRespondTime ||
      changeSourceWordCountFilterMode != 0;

  set changeSourceLoadWordCount(bool value) {
    unawaited(prefs.setBool(PreferKey.changeSourceLoadWordCount, value));
    if (!value) {
      changeSourceSortRespondTime = false;
      changeSourceWordCountFilterMode = 0;
    }
  }

  /// 换源结果按响应时间排序（AppConfig.changeSourceSortRespondTime）
  ///
  /// 开启后已测响应时间的书源按快慢排在前（与字数过滤互斥，见
  /// [ChangeSourceResultOptions]）。
  bool get changeSourceSortRespondTime =>
      prefs.getBool(PreferKey.changeSourceSortRespondTime) ?? false;
  set changeSourceSortRespondTime(bool value) =>
      prefs.setBool(PreferKey.changeSourceSortRespondTime, value);

  /// 换源结果字数过滤模式（AppConfig.changeSourceWordCountFilterMode）
  ///
  /// 0=关闭，1=绝对字数区间，2=相对当前书百分比区间。
  int get changeSourceWordCountFilterMode =>
      prefs.getInt(PreferKey.changeSourceWordCountFilterMode) ?? 0;
  set changeSourceWordCountFilterMode(int value) =>
      prefs.setInt(PreferKey.changeSourceWordCountFilterMode, value);

  /// 换源结果字数过滤下限（AppConfig.changeSourceWordCountFilterMin）
  int get changeSourceWordCountFilterMin =>
      prefs.getInt(PreferKey.changeSourceWordCountFilterMin) ?? 0;
  set changeSourceWordCountFilterMin(int value) =>
      prefs.setInt(PreferKey.changeSourceWordCountFilterMin, value);

  /// 换源结果字数过滤上限（AppConfig.changeSourceWordCountFilterMax）
  int get changeSourceWordCountFilterMax =>
      prefs.getInt(PreferKey.changeSourceWordCountFilterMax) ?? 0;
  set changeSourceWordCountFilterMax(int value) =>
      prefs.setInt(PreferKey.changeSourceWordCountFilterMax, value);

  /// 换源时把当前书源固定为首项（AppConfig.pinCurrentSource）
  bool get changeSourcePinCurrentSource =>
      prefs.getBool(PreferKey.changeSourcePinCurrentSource) ?? false;
  set changeSourcePinCurrentSource(bool value) =>
      prefs.setBool(PreferKey.changeSourcePinCurrentSource, value);

  /// 导出类型（AppConfig.exportType）
  int get exportType => prefs.getInt(PreferKey.exportType) ?? 0;
  set exportType(int value) => prefs.setInt(PreferKey.exportType, value);

  /// 导出字符集（AppConfig.exportCharset）
  /// 默认 UTF-8，支持 GBK 等中文编码
  String get exportCharset =>
      prefs.getString(PreferKey.exportCharset) ?? 'UTF-8';
  set exportCharset(String value) =>
      prefs.setString(PreferKey.exportCharset, value);

  /// 导出时使用替换规则（AppConfig.exportUseReplace）
  bool get exportUseReplace =>
      prefs.getBool(PreferKey.exportUseReplace) ?? true;
  set exportUseReplace(bool value) =>
      prefs.setBool(PreferKey.exportUseReplace, value);

  /// 导出时不包含章节名（AppConfig.exportNoChapterName）
  bool get exportNoChapterName =>
      prefs.getBool(PreferKey.exportNoChapterName) ?? false;
  set exportNoChapterName(bool value) =>
      prefs.setBool(PreferKey.exportNoChapterName, value);

  /// 启用自定义导出（AppConfig.enableCustomExport）
  bool get enableCustomExport =>
      prefs.getBool(PreferKey.enableCustomExport) ?? false;
  set enableCustomExport(bool value) =>
      prefs.setBool(PreferKey.enableCustomExport, value);

  /// 导出图片文件（AppConfig.exportPictureFile）
  bool get exportPictureFile =>
      prefs.getBool(PreferKey.exportPictureFile) ?? false;
  set exportPictureFile(bool value) =>
      prefs.setBool(PreferKey.exportPictureFile, value);

  /// 并行导出书籍（AppConfig.parallelExportBook）
  bool get parallelExportBook =>
      prefs.getBool(PreferKey.parallelExportBook) ?? false;
  set parallelExportBook(bool value) =>
      prefs.setBool(PreferKey.parallelExportBook, value);

  /// 导出到WebDAV（AppConfig.exportToWebDav）
  bool get exportToWebDav => prefs.getBool(PreferKey.exportToWebDav) ?? false;
  set exportToWebDav(bool value) =>
      prefs.setBool(PreferKey.exportToWebDav, value);

  /// 导出文件名配置（AppConfig.bookExportFileName）
  String? get bookExportFileName =>
      prefs.getString(PreferKey.bookExportFileName);
  set bookExportFileName(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.bookExportFileName));
    } else {
      unawaited(prefs.setString(PreferKey.bookExportFileName, value));
    }
  }

  /// 分割导出文件名配置（AppConfig.episodeExportFileName）
  ///
  /// 用于自定义导出（按章节范围分割）时的文件名 JS 脚本
  /// 脚本中可使用变量: name, author, epubIndex
  String? get episodeExportFileName =>
      prefs.getString(PreferKey.episodeExportFileName);
  set episodeExportFileName(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.episodeExportFileName));
    } else {
      unawaited(prefs.setString(PreferKey.episodeExportFileName, value));
    }
  }

  /// 导出书籍路径（CacheActivity.exportBookPathKey, 使用 ACache 存储）
  ///
  /// 注意: 使用 ACache 存储此值，Flutter 无 ACache 等价物，使用 SharedPreferences 替代。
  /// AppConfig.importBookPath 的模式: 使用字面量键名而非 PreferKey 常量。
  String? get exportBookPath => prefs.getString(PreferKey.exportBookPath);
  set exportBookPath(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove('exportBookPath'));
    } else {
      unawaited(prefs.setString(PreferKey.exportBookPath, value));
    }
  }

  // ==================== 书籍存储相关 ====================

  /// 默认书籍存储目录 URI（AppConfig.defaultBookTreeUri）
  String? get defaultBookTreeUri =>
      prefs.getString(PreferKey.defaultBookTreeUri);
  set defaultBookTreeUri(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove('defaultBookTreeUri'));
    } else {
      unawaited(prefs.setString(PreferKey.defaultBookTreeUri, value));
    }
  }

  /// 添加本地选择的目录（AppConfig.importBookPath）
  String? get importBookPath => prefs.getString(PreferKey.importBookPath);
  set importBookPath(String? value) {
    if (value == null) {
      unawaited(prefs.remove('importBookPath'));
    } else {
      unawaited(prefs.setString(PreferKey.importBookPath, value));
    }
  }

  // ==================== 屏幕方向相关 ====================

  /// 屏幕方向（AppConfig.screenOrientation Line 158-159）
  ///
  /// "0" = 不锁定（跟随系统）
  /// "1" = 竖屏
  /// "2" = 横屏
  /// "3" = 传感器（自动旋转）
  /// "4" = 反向竖屏
  String? get screenOrientation => prefs.getString(PreferKey.screenOrientation);
  set screenOrientation(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.screenOrientation));
    } else {
      unawaited(prefs.setString(PreferKey.screenOrientation, value));
    }
  }

  /// 阅读栏样式是否跟随页面（AppConfig.readBarStyleFollowPage Line 575-578）
  bool get readBarStyleFollowPage =>
      prefs.getBool(PreferKey.readBarStyleFollowPage) ?? false;
  set readBarStyleFollowPage(bool value) =>
      prefs.setBool(PreferKey.readBarStyleFollowPage, value);

  /// 是否显示阅读标题栏附加信息（AppConfig.showReadTitleBarAddition Line 570-574）
  bool get showReadTitleBarAddition =>
      prefs.getBool(PreferKey.showReadTitleAddition) ?? true;
  set showReadTitleBarAddition(bool value) =>
      prefs.setBool(PreferKey.showReadTitleAddition, value);

  /// 阅读标题附加区域是否只显示章节名（对应showReadTitleChapterNameOnly）
  ///
  /// 打开后隐藏章节 URL、章节名字号加大并垂直居中，把附加区域让给书名。
  bool get showReadTitleChapterNameOnly =>
      prefs.getBool(PreferKey.showReadTitleChapterNameOnly) ?? false;
  set showReadTitleChapterNameOnly(bool value) {
    unawaited(prefs.setBool(PreferKey.showReadTitleChapterNameOnly, value));
  }

  /// 进度条行为模式（AppConfig.progressBarBehavior Line 503-504）
  /// "page" = 按页进度, "chapter" = 按章节进度
  String get progressBarBehavior =>
      prefs.getString(PreferKey.progressBarBehavior) ?? 'page';
  set progressBarBehavior(String value) =>
      prefs.setString(PreferKey.progressBarBehavior, value);

  /// 阅读亮度值 0-255（AppConfig.readBrightness Line 135-147）
  int get readBrightness {
    if (isNightTheme) {
      return prefs.getInt(PreferKey.nightBrightness) ?? 100;
    }
    return prefs.getInt(PreferKey.brightness) ?? 100;
  }

  set readBrightness(int value) {
    if (isNightTheme) {
      unawaited(prefs.setInt(PreferKey.nightBrightness, value));
    } else {
      unawaited(prefs.setInt(PreferKey.brightness, value));
    }
  }

  /// 亮度面板位置（AppConfig.brightnessVwPos Line 599-602）
  /// true = 左侧, false = 右侧
  bool get brightnessVwPos => prefs.getBool(PreferKey.brightnessVwPos) ?? true;
  set brightnessVwPos(bool value) =>
      prefs.setBool(PreferKey.brightnessVwPos, value);

  // ==================== 其它设置 ====================

  /// 书源编辑最大行数（AppConfig.sourceEditMaxLine）
  ///
  /// AppConfig.kt 行 581-591:
  /// ```kotlin
  /// var sourceEditMaxLine: Int
  ///     get() = appCtx.getPrefInt(PreferKey.sourceEditMaxLine, Int.MAX_VALUE)
  ///     set(value) {
  ///         if (value < 10) return
  ///         appCtx.putPrefInt(PreferKey.sourceEditMaxLine, value)
  ///     }
  /// ```
  int get sourceEditMaxLine {
    final value = prefs.getInt(PreferKey.sourceEditMaxLine) ?? 0x7FFFFFFF;
    // : if (maxLine < 10) return Int.MAX_VALUE
    if (value < 10) return 0x7FFFFFFF;
    return value;
  }

  set sourceEditMaxLine(int value) {
    // : if (value < 10) return
    if (value < 10) return;
    unawaited(prefs.setInt(PreferKey.sourceEditMaxLine, value));
  }

  /// 是否启用Web服务（AppConfig.webServiceEnable）
  bool get webServiceEnable => prefs.getBool(PreferKey.webService) ?? false;
  set webServiceEnable(bool value) =>
      prefs.setBool(PreferKey.webService, value);

  /// Web 端口（AppConfig.webPort）
  int get webPort => prefs.getInt(PreferKey.webPort) ?? 1122;
  set webPort(int value) => prefs.setInt(PreferKey.webPort, value);

  /// MCP 服务端口（AppConfig.mcpPort，默认 1236）
  ///
  /// McpService 是独立 Service、独立端口（1024..65530，越界回落 1236）；
  /// 这里同样独立于 [webPort]。
  int get mcpPort {
    final value = prefs.getInt(PreferKey.mcpPort) ?? 1236;
    return (value >= 1024 && value <= 65530) ? value : 1236;
  }

  set mcpPort(int value) => prefs.setInt(PreferKey.mcpPort, value);

  /// Web 服务唤醒锁（AppConfig.webServiceWakeLock）
  bool get webServiceWakeLock =>
      prefs.getBool(PreferKey.webServiceWakeLock) ?? false;
  set webServiceWakeLock(bool value) =>
      prefs.setBool(PreferKey.webServiceWakeLock, value);

  /// Web 与 MCP 访问令牌（AppConfig.jsSourceApiToken）
  ///
  /// 空字符串/纯空白按 null 处理（normalizeJsSourceApiToken）。
  String? get jsSourceApiToken =>
      normalizeJsSourceApiToken(prefs.getString(PreferKey.jsSourceApiToken));
  set jsSourceApiToken(String? value) {
    final normalized = normalizeJsSourceApiToken(value);
    if (normalized == null) {
      unawaited(prefs.remove(PreferKey.jsSourceApiToken));
    } else {
      unawaited(prefs.setString(PreferKey.jsSourceApiToken, normalized));
    }
  }

  /// 是否启用访问令牌保护（AppConfig.jsSourceApiTokenRequired，默认 true）
  bool get jsSourceApiTokenRequired =>
      prefs.getBool(PreferKey.jsSourceApiTokenRequired) ?? true;
  set jsSourceApiTokenRequired(bool value) =>
      prefs.setBool(PreferKey.jsSourceApiTokenRequired, value);

  /// 令牌归一化：去除首尾空白，空串转 null（normalizeJsSourceApiToken）
  static String? normalizeJsSourceApiToken(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  /// 常量时间比较令牌，避免时序侧信道（matchesJsSourceApiToken，
  /// 使用 MessageDigest.isEqual 做常数时间比较）
  static bool matchesJsSourceApiToken(String? expected, String? actual) {
    if (expected == null || expected.isEmpty || actual == null) return false;
    final expectedBytes = utf8.encode(expected);
    final actualBytes = utf8.encode(actual);
    if (expectedBytes.length != actualBytes.length) return false;
    // 常数时间比较：遍历全部字节，不因首个不同字节提前返回
    var diff = 0;
    for (var i = 0; i < expectedBytes.length; i++) {
      diff |= expectedBytes[i] ^ actualBytes[i];
    }
    return diff == 0;
  }

  /// 自动清除过期（AppConfig.autoClearExpired）
  bool get autoClearExpired =>
      prefs.getBool(PreferKey.autoClearExpired) ?? true;
  set autoClearExpired(bool value) =>
      prefs.setBool(PreferKey.autoClearExpired, value);

  /// 显示加入书架提示（AppConfig.showAddToShelfAlert）
  bool get showAddToShelfAlert =>
      prefs.getBool(PreferKey.showAddToShelfAlert) ?? true;
  set showAddToShelfAlert(bool value) =>
      prefs.setBool(PreferKey.showAddToShelfAlert, value);

  /// 默认首页（AppConfig.defaultHomePage）
  String get defaultHomePage {
    final value = prefs.getString(PreferKey.defaultHomePage) ?? 'bookshelf';
    // 旧版「发现」存的是 discovery，主页面消费的是 explore（AppArrays 同）。
    return value == 'discovery' ? 'explore' : value;
  }

  set defaultHomePage(String value) =>
      prefs.setString(PreferKey.defaultHomePage, value);

  /// 语言设置（AppConfig.language）
  String get language => prefs.getString(PreferKey.language) ?? 'auto';
  set language(String value) {
    unawaited(prefs.setString(PreferKey.language, value));
    // 通知 MaterialApp 重建以应用新语言
    localeNotifier.value = _getLocaleFromLanguage(value);
  }

  /// 书架阅读进度显示模式（对应BookshelfReadProgressMode）
  ///
  /// 0=隐藏 1=标准(2dp) 2=增强(4dp)。默认标准。
  int get bookshelfReadProgressMode =>
      prefs.getInt(PreferKey.bookshelfReadProgressMode) ?? 1;
  set bookshelfReadProgressMode(int value) {
    final mode = value.clamp(0, 2);
    unawaited(prefs.setInt(PreferKey.bookshelfReadProgressMode, mode));
  }

  /// 书架是否显示「继续阅读」入口（对应showBookshelfRecentReading，默认关闭）
  bool get showBookshelfRecentReading =>
      prefs.getBool(PreferKey.showBookshelfRecentReading) ?? false;
  set showBookshelfRecentReading(bool value) {
    unawaited(prefs.setBool(PreferKey.showBookshelfRecentReading, value));
  }

  /// 书架是否显示统计信息（对应showBookshelfStats，默认关闭）
  bool get showBookshelfStats =>
      prefs.getBool(PreferKey.showBookshelfStats) ?? false;
  set showBookshelfStats(bool value) {
    unawaited(prefs.setBool(PreferKey.showBookshelfStats, value));
  }

  /// 书源管理是否显示检验状态（对应showSourceCheckStatus，默认关闭）
  bool get showSourceCheckStatus =>
      prefs.getBool(PreferKey.showSourceCheckStatus) ?? false;
  set showSourceCheckStatus(bool value) {
    unawaited(prefs.setBool(PreferKey.showSourceCheckStatus, value));
  }

  /// 书源管理是否显示书架使用数量（对应showSourceBookshelfCount，默认关闭）
  ///
  /// 默认关闭：统计要扫一遍书架表，书源多时列表加载会明显变慢，
  /// 由用户按需打开。
  bool get showSourceBookshelfCount =>
      prefs.getBool(PreferKey.showSourceBookshelfCount) ?? false;
  set showSourceBookshelfCount(bool value) {
    unawaited(prefs.setBool(PreferKey.showSourceBookshelfCount, value));
  }

  /// 是否禁止书源网页跳转（对应blockSourceNavigation，默认关闭）
  ///
  /// 开启后书源脚本的 startBrowser/openUrl 等网页跳转被抑制，
  /// 保留发现、订阅、手动登录和正常详情正文访问。
  bool get blockSourceNavigation =>
      prefs.getBool(PreferKey.blockSourceNavigation) ?? false;
  set blockSourceNavigation(bool value) {
    unawaited(prefs.setBool(PreferKey.blockSourceNavigation, value));
  }

  /// 导入书源/订阅源时记住上次自定义分组（对应默认关闭的"记住上次分组"）
  /// 导入预览是否显示源注释（对应importShowComment，默认关闭）
  bool get importShowComment =>
      prefs.getBool(PreferKey.importShowComment) ?? false;
  set importShowComment(bool value) {
    unawaited(prefs.setBool(PreferKey.importShowComment, value));
  }

  /// 上次导入时「加入分组」是否勾选（对应importLastGroupAdd）
  ///
  /// 只有「记住上次分组」打开时才参与恢复，见 [importRememberGroup]。
  bool get importLastGroupAdd =>
      prefs.getBool(PreferKey.importLastGroupAdd) ?? false;
  set importLastGroupAdd(bool value) {
    unawaited(prefs.setBool(PreferKey.importLastGroupAdd, value));
  }

  bool get importRememberGroup =>
      prefs.getBool(PreferKey.importRememberGroup) ?? false;
  set importRememberGroup(bool value) {
    unawaited(prefs.setBool(PreferKey.importRememberGroup, value));
  }

  /// 上次导入使用的自定义分组名
  String get importLastGroup =>
      prefs.getString(PreferKey.importLastGroup) ?? '';
  set importLastGroup(String value) {
    unawaited(prefs.setString(PreferKey.importLastGroup, value));
  }

  /// 是否记录 HTTP 日志（对应PreferKey.recordHttpLog，默认关闭）
  ///
  /// 开启后所有书源/网络请求进入内存环形缓冲（50 条），
  /// 供 MCP `get_http_logs`/`get_http_log` 只读查询。
  bool get recordHttpLog => prefs.getBool(PreferKey.recordHttpLog) ?? false;
  set recordHttpLog(bool value) {
    unawaited(prefs.setBool(PreferKey.recordHttpLog, value));
  }

  /// JS 执行失败时是否输出「诊断详情」（默认关闭）
  ///
  /// 关闭时只输出引擎原文（与一致：`≡JS执行失败: <原文>`）；
  /// 打开后额外输出：
  /// - 出错位置（栈帧 `<eval>:行:列`）与该行源码；
  /// - 该函数在 jsLib / 规则里是否有定义；
  /// - 缺函数时的排查方向 + 本次执行的规则片段。
  ///
  /// 用于排查第三方书源（尤其依赖 `Packages.java.*` 的番茄系 jsLib）。
  bool get jsErrorDetail => prefs.getBool(PreferKey.jsErrorDetail) ?? false;
  set jsErrorDetail(bool value) {
    unawaited(prefs.setBool(PreferKey.jsErrorDetail, value));
  }

  /// 发现页是否显示快速滚动条（对应PreferKey.showDiscoveryFastScroller）
  ///
  /// 是给 RecyclerView 加 FastScroller（常驻的快速拖动把手）；
  /// Flutter 端等价实现 = 常驻 `Scrollbar(thumbVisibility: true)`。
  bool get showDiscoveryFastScroller =>
      prefs.getBool(PreferKey.showDiscoveryFastScroller) ?? false;
  set showDiscoveryFastScroller(bool value) {
    unawaited(prefs.setBool(PreferKey.showDiscoveryFastScroller, value));
  }

  /// 我的页面移入「更多」的入口 key 集合（对应PreferKey.myMoreItems）
  ///
  /// 检查更新入口已统一到「关于」页，默认无入口需要移入更多页。
  /// 以逗号分隔字符串存储，随配置备份（config.xml）自动保存/恢复。
  Set<String> get myMoreItems {
    final raw = prefs.getString(PreferKey.myMoreItems);
    if (raw == null) return const {};
    return raw.split(',').where((key) => key.isNotEmpty).toSet();
  }

  set myMoreItems(Set<String> value) {
    unawaited(prefs.setString(PreferKey.myMoreItems, value.join(',')));
  }

  /// 目录已折叠的分卷章节索引集合（对应按书保存的展开/折叠偏好）
  ///
  /// 默认全部展开，故只持久化"已折叠"的分卷；键按 bookUrl 隔离。
  Set<int> getTocFoldedVolumes(String bookUrl) {
    final raw = prefs.getString('${PreferKey.tocFoldedVolumesPrefix}$bookUrl');
    if (raw == null || raw.isEmpty) return const {};
    return raw
        .split(',')
        .where((s) => s.isNotEmpty)
        .map(int.tryParse)
        .whereType<int>()
        .toSet();
  }

  /// 设置目录已折叠的分卷章节索引集合（持久化，键按 bookUrl 隔离）
  Future<void> saveTocFoldedVolumes(String bookUrl, Set<int> volumes) async {
    final sorted = volumes.toList()..sort();
    await prefs.setString(
      '${PreferKey.tocFoldedVolumesPrefix}$bookUrl',
      sorted.join(','),
    );
  }

  /// 语言变更通知器（用于 MaterialApp 的 locale 属性动态切换）
  ///
  /// 语言切换时更新此 ValueNotifier，触发 MaterialApp 重建，
  /// 无需重启应用即可应用新语言（appCtx.restart() 的替代方案）
  final ValueNotifier<Locale> localeNotifier = ValueNotifier(
    const Locale('zh'),
  );

  /// 主题变更通知器（用于 MaterialApp 重建以应用新主题）
  ///
  /// Flutter 中无 Activity.recreate() 等价物，通过 postEvent(RECREATE)
  /// 触发 Activity 重建以应用新主题。Flutter 端通过此 ValueNotifier 通知
  /// LegavaApp 重建 MaterialApp，使 ThemeAdapter.lightTheme/darkTheme/themeMode
  /// 重新求值，从而应用新的主题色和主题模式。
  ///
  /// 触发点：ThemeConfig.applyTheme 末尾递增此值（覆盖 applyDayNight 与 _upTheme 路径）
  final ValueNotifier<int> themeNotifier = ValueNotifier(0);

  /// 辅助按键行数变化通知（对应原项目 postEvent(PreferKey.showBoardLine)）
  final ValueNotifier<int> keyboardRowsNotifier = ValueNotifier(1);

  /// 快捷栏“收起键盘”通知：递增即让所有旧式 KeyboardToolPop 立即隐藏。
  final ValueNotifier<int> keyboardHideNotifier = ValueNotifier(0);

  /// 辅助按键展示行数（1-5）
  int get keyboardRows =>
      (prefs.getInt(PreferKey.showBoardLine) ?? 1).clamp(1, 5);

  set keyboardRows(int value) {
    final rows = value.clamp(1, 5);
    unawaited(prefs.setInt(PreferKey.showBoardLine, rows));
    keyboardRowsNotifier.value = rows;
  }

  /// 从语言设置值获取 Locale
  ///
  /// res/values-* 目录支持的语言：
  /// - zh / zh_rCN: 简体中文（values-zh）
  /// - zh_rTW: 繁体中文-台湾（values-zh-rTW）
  /// - zh_rHK: 繁体中文-香港（values-zh-rHK）
  /// - en: 英语（values 默认）
  /// - ja: 日语（values-ja-rJP）
  /// - vi: 越南语（values-vi）
  /// - pt: 葡萄牙语（values-pt-rBR）
  /// - es: 西班牙语（values-es-rES）
  static Locale _getLocaleFromLanguage(String language) {
    switch (language) {
      case 'zh':
      case 'zh_rCN':
        return const Locale('zh');
      // 'tw' 是R.array.language_value 中的取值（auto/zh/tw/en），
      // 必须一并识别，否则按值设置的繁体中文会退化成简体。
      case 'tw':
      case 'zh_rTW':
        return const Locale('zh', 'TW');
      case 'zh_rHK':
        return const Locale('zh', 'HK');
      case 'en':
        return const Locale('en');
      case 'ja':
        return const Locale('ja');
      case 'vi':
        return const Locale('vi');
      case 'pt':
        return const Locale('pt');
      case 'es':
        return const Locale('es');
      case 'auto':
      default:
        // 跟随系统：原先固定返回简体中文，等于「跟随系统」形同虚设
        return _resolveSystemLocale();
    }
  }

  /// 解析「跟随系统」应使用的 Locale
  ///
  /// 读取系统语言，命中受支持语言则使用之；否则回退到默认语言。
  /// 这样 auto 才真正跟随系统，而不是一律显示简体中文。
  static Locale _resolveSystemLocale() {
    final system = PlatformDispatcher.instance.locale;
    const supported = <Locale>[
      Locale('en'),
      Locale('zh'),
      Locale('zh', 'TW'),
      Locale('zh', 'HK'),
      Locale('ja'),
      Locale('vi'),
      Locale('pt'),
      Locale('es'),
    ];
    // 先找语言+地区都匹配的
    for (final locale in supported) {
      if (locale.languageCode == system.languageCode &&
          locale.countryCode != null &&
          locale.countryCode == system.countryCode) {
        return locale;
      }
    }
    // 再退而求其次：只匹配语言
    for (final locale in supported) {
      if (locale.languageCode == system.languageCode) {
        return locale;
      }
    }
    return const Locale('en');
  }

  // ==================== 主题背景图片 ====================

  /// 日间背景图片路径（PreferKey.bgImage）
  String? get bgImage => prefs.getString(PreferKey.bgImage);
  set bgImage(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.bgImage));
    } else {
      unawaited(prefs.setString(PreferKey.bgImage, value));
    }
  }

  /// 日间背景图片模糊度（PreferKey.bgImageBlurring）
  int get bgImageBlurring => prefs.getInt(PreferKey.bgImageBlurring) ?? 0;
  set bgImageBlurring(int value) =>
      prefs.setInt(PreferKey.bgImageBlurring, value);

  /// 夜间背景图片路径（PreferKey.bgImageN）
  String? get bgImageN => prefs.getString(PreferKey.bgImageN);
  set bgImageN(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove(PreferKey.bgImageN));
    } else {
      unawaited(prefs.setString(PreferKey.bgImageN, value));
    }
  }

  /// 夜间背景图片模糊度（PreferKey.bgImageNBlurring）
  int get bgImageNBlurring => prefs.getInt(PreferKey.bgImageNBlurring) ?? 0;
  set bgImageNBlurring(int value) =>
      prefs.setInt(PreferKey.bgImageNBlurring, value);

  // ==================== 工具栏高度 ====================

  /// 系统默认阴影值（AppConst.sysElevation）
  ///
  /// 使用 Material Design AppBar 阴影值 design_appbar_elevation (4dp)
  static const int sysElevation = 4;

  /// 工具栏高度/阴影（AppConfig.elevation / PreferKey.barElevation）
  ///
  /// : EInk 模式下返回 0，否则使用 AppConst.sysElevation 作为默认值
  int get elevation =>
      isEInkMode ? 0 : prefs.getInt(PreferKey.barElevation) ?? sysElevation;
  set elevation(int value) => prefs.setInt(PreferKey.barElevation, value);

  // ==================== 字体缩放 ====================

  /// 字体缩放（PreferKey.fontScale）
  /// 0 = 跟随系统, 8-16 = 自定义缩放
  int get fontScale => prefs.getInt(PreferKey.fontScale) ?? 0;
  set fontScale(int value) => prefs.setInt(PreferKey.fontScale, value);

  /// 剪贴板监听导入（Flutter 新增功能，无此功能）
  /// 开启后实时检查剪贴板内容是否为书源/订阅源等链接（xxx.json），自动弹出导入窗口
  bool get clipboardImport => prefs.getBool(PreferKey.clipboardImport) ?? false;
  set clipboardImport(bool value) =>
      prefs.setBool(PreferKey.clipboardImport, value);

  // ==================== 浏览器功能区（Flutter 新增，无此功能）====================

  /// 浏览器功能区使用的搜索引擎
  ///
  /// 取值见 [kSearchEngines]；默认 baidu（百度）。
  String get browserSearchEngine =>
      prefs.getString(PreferKey.browserSearchEngine) ?? 'baidu';
  set browserSearchEngine(String value) =>
      prefs.setString(PreferKey.browserSearchEngine, value);

  /// 可选搜索引擎（名称 -> 搜索 URL 模板，`%s` 为关键词占位符）
  static const Map<String, String> kSearchEngines = {
    'baidu': 'https://www.baidu.com/s?wd=%s',
    'bing': 'https://www.bing.com/search?q=%s',
    'google': 'https://www.google.com/search?q=%s',
    'duckduckgo': 'https://duckduckgo.com/?q=%s',
    'sogou': 'https://www.sogou.com/web?query=%s',
    'so360': 'https://www.so.com/s?q=%s',
  };

  /// 自定义搜索引擎的 URL 模板（当 browserSearchEngine == 'custom' 时使用）
  ///
  /// 需包含 `%s` 作为关键词占位符，例如 `https://www.baidu.com/s?wd=%s`。
  String get customSearchEngineUrl =>
      prefs.getString(PreferKey.customSearchEngineUrl) ?? '';
  set customSearchEngineUrl(String value) =>
      prefs.setString(PreferKey.customSearchEngineUrl, value);

  /// 是否启用搜索引擎建议（默认开启）
  ///
  /// 旧版本写入过 false，但当时没有“建议”设置入口；迁移一次到默认开启，
  /// 之后用户的显式选择会被保留。
  bool get browserSearchSuggestions {
    if (!prefs.containsKey(PreferKey.browserSearchSuggestionsMigrated)) {
      unawaited(
        prefs.setBool(PreferKey.browserSearchSuggestionsMigrated, true),
      );
      unawaited(prefs.setBool(PreferKey.browserSearchSuggestions, true));
      return true;
    }
    return prefs.getBool(PreferKey.browserSearchSuggestions) ?? true;
  }

  set browserSearchSuggestions(bool value) {
    unawaited(prefs.setBool(PreferKey.browserSearchSuggestionsMigrated, true));
    unawaited(prefs.setBool(PreferKey.browserSearchSuggestions, value));
  }

  /// 用户自定义的搜索引擎建议接口模板；留空表示跟随当前搜索引擎。
  /// 必须包含 `%s` 关键词占位符才生效。
  String get browserSearchSuggestionUrl =>
      prefs.getString(PreferKey.browserSearchSuggestionUrl) ?? '';
  set browserSearchSuggestionUrl(String value) =>
      prefs.setString(PreferKey.browserSearchSuggestionUrl, value);

  /// 内置建议接口（主流公开 suggestion 接口，`%s` 为关键词）
  static const Map<String, String> kSearchSuggestionUrls = {
    'baidu': 'https://suggestion.baidu.com/su?wd=%s',
    'bing': 'https://www.bing.com/AS/Suggestions?pt=page.home&mkt=zh-CN&qry=%s',
    'google':
        'https://suggestqueries.google.com/complete/search?client=firefox&q=%s',
    'duckduckgo': 'https://duckduckgo.com/ac/?q=%s&type=list',
    'sogou': 'https://www.sogou.com/sugg/ajaj_json.jsp?key=%s&type=desc',
    'so360': 'https://suggest.so.com/a?type=1&q=%s',
  };

  /// 当前生效的搜索引擎建议接口模板
  String get searchSuggestionUrl {
    final custom = browserSearchSuggestionUrl.trim();
    if (custom.contains('%s')) return custom;
    return suggestionUrlFor(browserSearchEngine);
  }

  /// 搜索引擎的默认建议接口；当前引擎没有内置接口时回退百度。
  static String suggestionUrlFor(String engine) =>
      kSearchSuggestionUrls[engine] ?? kSearchSuggestionUrls['baidu']!;

  /// 是否用系统外部浏览器打开（false 为应用内 WebView）
  ///
  /// 兜底选项：应用内 WebView 依赖平台 Web 引擎（Windows 需 WebView2），
  /// 个别环境不可用，此时可切换为外部浏览器。
  bool get browserUseExternal =>
      prefs.getBool(PreferKey.browserUseExternal) ?? false;
  set browserUseExternal(bool value) =>
      prefs.setBool(PreferKey.browserUseExternal, value);

  /// 浏览器页面搜索框位置（top=顶部，bottom=底部），默认顶部
  String get browserSearchBarPosition =>
      prefs.getString(PreferKey.browserSearchBarPosition) ?? 'top';
  set browserSearchBarPosition(String value) =>
      prefs.setString(PreferKey.browserSearchBarPosition, value);

  /// 当前生效的搜索引擎 URL 模板
  ///
  /// custom 时若未填写或不含占位符，回落为百度（避免生成无效 URL）。
  String get searchEngineUrl {
    if (browserSearchEngine == 'custom') {
      final custom = customSearchEngineUrl;
      if (custom.contains('%s')) return custom;
      return kSearchEngines['baidu']!;
    }
    return kSearchEngines[browserSearchEngine] ?? kSearchEngines['baidu']!;
  }

  /// 浏览器搜索/地址栏历史
  ///
  /// 按「最近在前」保存用户输入过的网址或关键词，最多
  /// [kMaxBrowserSearchHistory] 条。由用户在浏览器页点击「清除历史」清空。
  List<String> get browserSearchHistory {
    final raw = prefs.getString(PreferKey.browserSearchHistory);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return list
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  set browserSearchHistory(List<String> value) => prefs.setString(
    PreferKey.browserSearchHistory,
    jsonEncode(value.take(kMaxBrowserSearchHistory).toList()),
  );

  /// 搜索历史保留条数上限
  static const int kMaxBrowserSearchHistory = 30;

  /// 下载保存目录
  ///
  /// 为 null / 空时使用默认位置：
  /// - 桌面端（Windows/macOS）：可执行文件所在目录下的 `download` 子目录
  ///   （与其它数据一样随程序走，保持便携化）
  /// - 移动端：系统下载目录
  ///
  /// 用户可在「其他设置」中自定义；自定义路径不存在时会自动创建。
  String? get downloadPath => prefs.getString(PreferKey.downloadPath);

  set downloadPath(String? value) {
    if (value == null || value.isEmpty) {
      unawaited(prefs.remove('downloadPath'));
    } else {
      unawaited(prefs.setString(PreferKey.downloadPath, value));
    }
  }

  /// 网址收藏
  ///
  /// 元素形如 {'name': ..., 'url': ...}。**无默认收藏**，未设置时为空列表；
  /// 收藏由用户在浏览器页点击「收藏」添加，或在本区域长按删除。
  List<Map<String, String>> get browserBookmarks {
    final raw = prefs.getString(PreferKey.browserBookmarks);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return list
          .map((e) => Map<String, String>.from(e as Map))
          .where((e) => (e['url'] ?? '').isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  set browserBookmarks(List<Map<String, String>> value) =>
      prefs.setString(PreferKey.browserBookmarks, jsonEncode(value));
}
