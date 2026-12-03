/// 阅读器配置管理
///
/// 对应原项目: io.legado.app.help.config.ReadBookConfig
///
/// 管理阅读器的显示和交互配置
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart'; // getTemporaryDirectory
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava/constants/app_log.dart';
import '../../constants/prefer_key.dart';
import '../read/punctuation_compress_rule.dart'; // PunctuationCompressMode
import '../../utils/bitmap_utils.dart';
import '../../utils/zip_utils.dart';
import '../../utils/app_paths.dart'; // AppPaths
import 'app_config.dart';

/// 阅读器配置管理器（单例）
class ReadBookConfig {
  /// 配置文件名（对应原项目的 const val configFileName）
  static const String configFileName = 'readConfig.json';

  /// 共享配置文件名（对应原项目的 const val shareConfigFileName）
  static const String shareConfigFileName = 'shareReadConfig.json';

  // ===== 下划线配置归一化常量（对应上游 ReadBookConfig.kt:42-55）=====
  static const int underlineModeOff = 0;
  static const int underlineModeDoubleDashed = 6;
  static const int underlineConfigVersion = 1;
  static const double defaultUnderlineWidth = 1;
  static const double minUnderlineWidth = 0;
  static const double maxUnderlineWidth = 10;
  static const double defaultUnderlineDistance = 4;
  static const double minUnderlineDistance = 0;
  static const double maxUnderlineDistance = 30;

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

  /// 共享配置文件路径（对应原项目的 val shareConfigFilePath）
  static String? _shareConfigFilePath;
  static Future<String> get shareConfigFilePath async {
    if (_shareConfigFilePath == null) {
      final baseDir = await _configBaseDir;
      _shareConfigFilePath = path.join(baseDir, shareConfigFileName);
    }
    return _shareConfigFilePath!;
  }

  /// 配置列表（对应原项目的 val configList）
  static final List<Config> configList = [];

  /// 共享配置（对应原项目的 val shareConfig）
  static Config? shareConfig;

  // 归一化幂等保护（对应上游 underlineConfigInitialized / normalized*ConfigRefs）
  static bool _underlineConfigInitialized = false;
  static List<Config> _normalizedUnderlineConfigRefs = const [];
  static Config? _normalizedShareConfig;

  /// 是否为漫画模式（对应原项目 ReadBookConfig.isComic Line 58）
  static bool isComic = false;

  /// 背景平均颜色（对应原项目 ReadBookConfig.bgMeanColor Line 60）
  ///
  /// 通过采样图片底部 30% 区域的像素计算得出
  static int bgMeanColor = 0;

  /// 应用文件目录路径缓存（对应原项目 appCtx.externalFiles）
  ///
  /// 在 initConfigs() 中初始化，供 Config 类的 curBgDrawable() 和 getBgPath() 使用
  static String? _appFilesDir;

  /// 默认配置列表缓存（对应原项目 DefaultData.readConfigs）
  ///
  /// 在 initConfigs() 中从 assets 加载并缓存，供 resetAll() 使用
  static List<Config>? _defaultConfigs;

  /// 获取背景图片目录路径（对应原项目 appCtx.externalFiles.getFile("bg")）
  ///
  /// 返回: 背景图片目录路径，如果未初始化则返回空字符串
  static String get bgDirPath {
    if (_appFilesDir == null) return '';
    return path.join(_appFilesDir!, 'bg');
  }

  /// 阅读模式样式选择索引（对应原项目 ReadBookConfig.readStyleSelect Line 208-213）
  static int _readStyleSelect = 0;
  static int get readStyleSelect => _readStyleSelect;
  static set readStyleSelect(int value) {
    _readStyleSelect = value;
    final prefs = AppConfig.instance.prefs;
    if (prefs.getInt(PreferKey.readStyleSelect) != _readStyleSelect) {
      unawaited(prefs.setInt(PreferKey.readStyleSelect, _readStyleSelect));
    }
  }

  /// 漫画模式样式选择索引（对应原项目 ReadBookConfig.comicStyleSelect Line 215-220）
  static int _comicStyleSelect = 0;
  static int get comicStyleSelect => _comicStyleSelect;
  static set comicStyleSelect(int value) {
    _comicStyleSelect = value;
    final prefs = AppConfig.instance.prefs;
    if (prefs.getInt(PreferKey.comicStyleSelect) != _comicStyleSelect) {
      unawaited(prefs.setInt(PreferKey.comicStyleSelect, _comicStyleSelect));
    }
  }

  /// 当前选择的样式索引（对应原项目 ReadBookConfig.styleSelect Line 199-207）
  ///
  /// 根据 isComic 返回对应的 readStyleSelect 或 comicStyleSelect
  static int get styleSelect => isComic ? comicStyleSelect : readStyleSelect;
  static set styleSelect(int value) {
    if (isComic) {
      comicStyleSelect = value;
    } else {
      readStyleSelect = value;
    }
  }

  /// 当前使用的配置（对应原项目 ReadBookConfig.durConfig Line 49-56）
  static Config get durConfig => getConfig(styleSelect);

  static set durConfig(Config value) {
    configList[styleSelect] = value;
    if (instance.shareLayout) {
      shareConfig = value;
    }
  }

  /// 获取指定索引的配置（对应原项目 ReadBookConfig.getConfig Line 68-74）
  ///
  /// 当配置列表不足5个时，自动重置为默认配置
  /// 索引越界时返回第一个配置
  static Config getConfig(int index) {
    if (configList.length < 5) {
      // 走到这里说明配置没加载成功（initConfigs 没跑 / 读盘失败）。
      //
      // 这里**只做内存兜底、绝不写盘**：早期实现调 resetAll()，而 resetAll
      // 会 saveConfigList()，于是一次初始化失败就把 5 套 Config()（全
      // #EEEEEE）永久写进 readConfig.json —— 之后每次启动都读这份脏数据，
      // 再也回不到 assets 里的 6 套预设（微信读书等）。用户「没改过设置却
      // 变成 5 套纯灰」就是这么来的。
      if (kDebugMode) {
        debugPrint(
          '[ReadBookConfig] configList=${configList.length} < 5，'
          '本次仅内存兜底（不写盘）',
        );
      }
      configList
        ..clear()
        ..addAll(_createFallbackDefaults());
      // 补齐默认样式，下次启动就能拿到完整预设
      unawaited(_loadDefaultConfigs());
    }
    if (index < 0 || index >= configList.length) {
      return configList[0];
    }
    return configList[index];
  }

  /// 更新背景颜色（对应原项目 ReadBookConfig.upBg Line 107-117）
  ///
  /// Flutter 实现：
  /// - 从当前配置获取背景类型和背景字符串
  /// - 如果是纯色背景（bgType == 0），直接解析颜色值
  /// - 如果是图片背景（bgType == 2），加载图片并计算平均颜色
  static Future<void> upBg({int width = 0, int height = 0}) async {
    final bgType = durConfig.curBgType();
    final bgStr = durConfig.curBgStr();

    if (bgType == 0) {
      // 纯色背景，直接解析颜色值（对应原项目 Line 111-113）
      // 对应 Kotlin ColorDrawable.color，需包含 alpha 通道
      bgMeanColor = _parseColor(bgStr);
    } else if (bgType == 2) {
      // 图片背景，需要加载图片并计算平均颜色（对应原项目 Line 108-110）
      try {
        // bgStr 可能只是文件名，必须拼到 BG 目录下再读
        // （此前直接 File(bgStr)，相对路径必然不存在，图片背景永远算不出主色）
        final imageFile = File(resolveBgFilePath(bgStr));
        if (await imageFile.exists()) {
          final imageData = await imageFile.readAsBytes();
          final dominantColor = BitmapUtils.getDominantColor(imageData);
          if (dominantColor != null) {
            bgMeanColor = dominantColor;
          } else {
            // 计算失败，使用默认背景色
            bgMeanColor = defaultBgColor;
          }
        } else {
          // 文件不存在（被删/迁移丢失），回退到默认背景色而不是纯黑，
          // 否则夜间深色文字压在纯黑底上会看不清
          bgMeanColor = defaultBgColor;
        }
      } catch (_) {
        bgMeanColor = defaultBgColor;
      }
    } else {
      // 其他类型（如 assets 图片），使用默认背景色
      bgMeanColor = defaultBgColor;
    }
    if (kDebugMode) {
      debugPrint(
        '[ReadBookConfig.upBg] styleSelect=$styleSelect '
        'bgType=$bgType bgStr="$bgStr" '
        'bgMeanColor=0x${bgMeanColor.toRadixString(16)} '
        'textColor=0x${durConfig.curTextColor().toRadixString(16)}',
      );
    }
  }

  /// 图片背景解析不出来时的兜底底色（浅灰，深浅文字都能看清）
  static const int defaultBgColor = 0xFFEEEEEE;

  /// 把背景字符串解析成可读的绝对路径
  ///
  /// 对应上游 `FileUtils.getPath(appCtx.externalFiles, "bg", curBgStr())`：
  /// 配置里 `bgStr` 通常只存**文件名**（见 [saveConfigList] 里 `_getFileName`），
  /// 只有用户手填过完整路径时才含分隔符。
  ///
  /// 此前 `upBg()` 与样式圆圈预览都直接 `File(bgStr)`，等于用相对文件名去读，
  /// 结果图片背景永远「不存在」——阅读页背景不生效、样式圆圈空白都是它。
  static String resolveBgFilePath(String bgStr) {
    if (bgStr.isEmpty) return bgStr;
    final dir = bgDirPath;
    final hasSeparator = bgStr.contains('/') || bgStr.contains('\\');
    if (hasSeparator) {
      // 旧数据可能存的是绝对路径。AppPaths 迁移（<文档>/legado → <文档>/legava、
      // 桌面端 exe 同级）之后原路径失效，背景直接「消失」。
      // 原路径读不到时退回按文件名到当前 bg 目录找。
      if (dir.isEmpty || File(bgStr).existsSync()) return bgStr;
      final byName = path.join(dir, path.basename(bgStr));
      if (File(byName).existsSync()) return byName;
      return bgStr;
    }
    if (dir.isEmpty) return bgStr;
    return path.join(dir, bgStr);
  }

  /// 解析颜色字符串为 ARGB int 值
  ///
  /// 对应 Kotlin Color.parseColor，支持 #RGB、#RRGGBB、#AARRGGBB 等格式
  /// 6 位 hex 自动补全 alpha 通道为 0xFF
  static int _parseColor(String colorStr) {
    try {
      final hex = colorStr.startsWith('#') ? colorStr.substring(1) : colorStr;
      if (hex.length == 3) {
        // #RGB -> #RRGGBB
        final r = hex[0];
        final g = hex[1];
        final b = hex[2];
        final expanded = '$r$r$g$g$b$b';
        return 0xFF000000 | int.parse(expanded, radix: 16);
      } else if (hex.length == 6) {
        // #RRGGBB，补全 alpha 通道
        return 0xFF000000 | int.parse(hex, radix: 16);
      }
      // 8 位 #AARRGGBB 或其他长度，直接解析
      return int.parse(hex, radix: 16);
    } catch (e) {
      return 0xFF000000;
    }
  }

  static ReadBookConfig? _instance;
  static ReadBookConfig get instance => _instance ??= ReadBookConfig._();
  factory ReadBookConfig() => instance;

  ReadBookConfig._();

  SharedPreferences get _prefs => AppConfig.instance.prefs;

  // ==================== 阅读方向 ====================

  /// 正文是否从左到右阅读
  ///
  /// 原为实例字段缓存，需靠一个从未被调用的初始化方法刷新
  /// → 用户在设置里打开开关也**永远不生效**。
  /// 改为与同文件其他排版字段（如 [textBottomJustify]）一致的 prefs 读写，
  /// 统一以 prefs 为唯一数据源。
  bool get readBodyToLh => _prefs.getBool(PreferKey.readBodyToLh) ?? true;
  set readBodyToLh(bool value) => _prefs.setBool(PreferKey.readBodyToLh, value);

  /// 是否使用中文排版布局
  ///
  /// 同 [readBodyToLh]，原为永不刷新的实例字段缓存，已改为 prefs 读写。
  bool get useZhLayout => _prefs.getBool(PreferKey.useZhLayout) ?? false;
  set useZhLayout(bool value) => _prefs.setBool(PreferKey.useZhLayout, value);

  /// 段首标点悬挂（对应原项目 ReadBookConfig.hangingPunctuation Line 433）
  ///
  /// 段首的前置标点（如 “ （）悬挂到缩进内，正文首字与其他段落对齐。
  bool get hangingPunctuation =>
      _prefs.getBool(PreferKey.hangingPunctuation) ?? false;
  set hangingPunctuation(bool value) =>
      _prefs.setBool(PreferKey.hangingPunctuation, value);

  /// 标点挤压模式（对应原项目 ReadBookConfig.punctuationCompress Line 438）
  ///
  /// 存的是模式的 key（见 [PunctuationCompressMode]，默认 none 不挤压）。
  PunctuationCompressMode get punctuationCompress =>
      PunctuationCompressMode.fromKey(
        _prefs.getString(PreferKey.punctuationCompress),
      );
  set punctuationCompress(PunctuationCompressMode value) =>
      _prefs.setString(PreferKey.punctuationCompress, value.key);

  // ==================== 字体相关 ====================

  /// 字体路径（对应原项目 ReadBookConfig.textFont Line 257-261）
  ///
  /// 代理到 config.textFont
  String get textFont => config.textFont;
  set textFont(String value) {
    config.textFont = value;
  }

  /// 标题字体路径（对应原项目 ReadBookConfig.titleFont Line 467-471）
  ///
  /// 空值表示跟随正文字体（见 [resolvedTitleFont]）。
  String get titleFont => config.titleFont;
  set titleFont(String value) {
    config.titleFont = value;
  }

  /// 实际生效的标题字体（对应原项目 ReadBookConfig.resolvedTitleFont）
  ///
  /// 标题字体未设置时与正文字体相同——此时标题不应触发额外的字体加载。
  String get resolvedTitleFont =>
      config.titleFont.isNotEmpty ? config.titleFont : config.textFont;

  /// 标题字重（对应原项目 ReadBookConfig.titleBold Line 476-480）
  ///
  /// -1 跟随正文（原效果），0 正常，1 粗体，2 细体。
  int get titleBold {
    final v = config.titleBold;
    return (v >= -1 && v <= 2) ? v : -1;
  }
  set titleBold(int value) {
    config.titleBold = (value >= -1 && value <= 2) ? value : -1;
  }

  /// 章节名行距偏移（对应原项目 ReadBookConfig.titleLineSpacingExtra Line 506-510）
  ///
  /// 单位 0.1，范围 -20..30（即 -2.0 ~ +3.0），默认 0（= 1.0 倍行高）。
  int get titleLineSpacingExtra {
    final v = config.titleLineSpacingExtra;
    return v.clamp(-20, 30);
  }
  set titleLineSpacingExtra(int value) {
    config.titleLineSpacingExtra = value.clamp(-20, 30);
  }

  /// 文字粗细 (0:正常, 1:粗体, 2:细体)（对应原项目 ReadBookConfig.textBold Line 263-267）
  ///
  /// 代理到 config.textBold
  int get textBold => config.textBold;
  set textBold(int value) {
    config.textBold = value;
  }

  /// 字体大小（对应原项目 ReadBookConfig.textSize Line 269-273）
  ///
  /// 代理到 config.textSize，共享排版时读写 shareConfig，否则读写 durConfig
  int get textSize => config.textSize;
  set textSize(int value) {
    config.textSize = value;
  }

  /// 字体名称
  String? get fontFamily => _prefs.getString('fontFamily');
  set fontFamily(String? value) {
    if (value != null) {
      unawaited(_prefs.setString('fontFamily', value));
    } else {
      unawaited(_prefs.remove('fontFamily'));
    }
  }

  /// 行间距倍数
  double get lineSpacing => _prefs.getDouble('lineSpacing') ?? 1.5;
  set lineSpacing(double value) => _prefs.setDouble('lineSpacing', value);

  /// 段距（对应原项目 ReadBookConfig.paragraphSpacing Line 287-291）
  ///
  /// 代理到 config.paragraphSpacing
  int get paragraphSpacing => config.paragraphSpacing;
  set paragraphSpacing(int value) {
    config.paragraphSpacing = value;
  }

  // ==================== 页面样式 ====================

  /// 翻页动画类型 (0=覆盖, 1=滑动, 2=仿真, 3=滚动...)（对应原项目 ReadBookConfig.pageAnim Line 251-255）
  ///
  /// 代理到 config.curPageAnim() / config.setCurPageAnim(value)
  int get pageAnim => config.curPageAnim();
  set pageAnim(int value) {
    config.setCurPageAnim(value);
  }

  /// 背景颜色
  int get backgroundColor => _prefs.getInt('backgroundColor') ?? 0xFFFFFFFF;
  set backgroundColor(int value) => _prefs.setInt('backgroundColor', value);

  /// 背景图片路径（对应原项目 ReadBookConfig.bg）
  String? get backgroundImage => _prefs.getString('backgroundImage');
  set backgroundImage(String? value) {
    if (value == null) {
      unawaited(_prefs.remove('backgroundImage'));
    } else {
      unawaited(_prefs.setString('backgroundImage', value));
    }
  }

  /// 文字颜色（对应原项目 ReadBookConfig.textColor Line 61）
  ///
  /// Kotlin 中为只读 val，始终从 durConfig 读取
  int get textColor => durConfig.curTextColor();

  /// 强调文字颜色（朗读中/搜索结果高亮，对应上游 ReadBookConfig.textAccentColor）
  int get textAccentColor => durConfig.curTextAccentColor();

  /// 底部内边距（对应原项目 ReadBookConfig.paddingBottom Line 336-340）
  ///
  /// 代理到 config.paddingBottom
  int get paddingBottom => config.paddingBottom;
  set paddingBottom(int value) {
    config.paddingBottom = value;
  }

  /// 左侧内边距（对应原项目 ReadBookConfig.paddingLeft Line 342-346）
  ///
  /// 代理到 config.paddingLeft
  int get paddingLeft => config.paddingLeft;
  set paddingLeft(int value) {
    config.paddingLeft = value;
  }

  /// 右侧内边距（对应原项目 ReadBookConfig.paddingRight Line 348-352）
  ///
  /// 代理到 config.paddingRight
  int get paddingRight => config.paddingRight;
  set paddingRight(int value) {
    config.paddingRight = value;
  }

  /// 顶部内边距（对应原项目 ReadBookConfig.paddingTop Line 354-358）
  ///
  /// 代理到 config.paddingTop
  int get paddingTop => config.paddingTop;
  set paddingTop(int value) {
    config.paddingTop = value;
  }

  /// 头部底部内边距（对应原项目 ReadBookConfig.headerPaddingBottom Line 360-364）
  ///
  /// 代理到 config.headerPaddingBottom
  int get headerPaddingBottom => config.headerPaddingBottom;
  set headerPaddingBottom(int value) {
    config.headerPaddingBottom = value;
  }

  /// 头部左侧内边距（对应原项目 ReadBookConfig.headerPaddingLeft Line 366-370）
  ///
  /// 代理到 config.headerPaddingLeft
  int get headerPaddingLeft => config.headerPaddingLeft;
  set headerPaddingLeft(int value) {
    config.headerPaddingLeft = value;
  }

  /// 头部右侧内边距（对应原项目 ReadBookConfig.headerPaddingRight Line 372-376）
  ///
  /// 代理到 config.headerPaddingRight
  int get headerPaddingRight => config.headerPaddingRight;
  set headerPaddingRight(int value) {
    config.headerPaddingRight = value;
  }

  /// 头部顶部内边距（对应原项目 ReadBookConfig.headerPaddingTop Line 378-382）
  ///
  /// 代理到 config.headerPaddingTop
  int get headerPaddingTop => config.headerPaddingTop;
  set headerPaddingTop(int value) {
    config.headerPaddingTop = value;
  }

  /// 脚部底部内边距（对应原项目 ReadBookConfig.footerPaddingBottom Line 384-388）
  ///
  /// 代理到 config.footerPaddingBottom
  int get footerPaddingBottom => config.footerPaddingBottom;
  set footerPaddingBottom(int value) {
    config.footerPaddingBottom = value;
  }

  /// 脚部左侧内边距（对应原项目 ReadBookConfig.footerPaddingLeft Line 390-394）
  ///
  /// 代理到 config.footerPaddingLeft
  int get footerPaddingLeft => config.footerPaddingLeft;
  set footerPaddingLeft(int value) {
    config.footerPaddingLeft = value;
  }

  /// 脚部右侧内边距（对应原项目 ReadBookConfig.footerPaddingRight Line 396-400）
  ///
  /// 代理到 config.footerPaddingRight
  int get footerPaddingRight => config.footerPaddingRight;
  set footerPaddingRight(int value) {
    config.footerPaddingRight = value;
  }

  /// 脚部顶部内边距（对应原项目 ReadBookConfig.footerPaddingTop Line 402-406）
  ///
  /// 代理到 config.footerPaddingTop
  int get footerPaddingTop => config.footerPaddingTop;
  set footerPaddingTop(int value) {
    config.footerPaddingTop = value;
  }

  /// 是否显示头部线（对应原项目 ReadBookConfig.showHeaderLine Line 408-412）
  ///
  /// 代理到 config.showHeaderLine
  bool get showHeaderLine => config.showHeaderLine;
  set showHeaderLine(bool value) {
    config.showHeaderLine = value;
  }

  /// 是否显示脚部线（对应原项目 ReadBookConfig.showFooterLine Line 414-418）
  ///
  /// 代理到 config.showFooterLine
  bool get showFooterLine => config.showFooterLine;
  set showFooterLine(bool value) {
    config.showFooterLine = value;
  }

  /// 是否拆分章节标题（对应原项目 ReadBookConfig.splitChapterTitle Line 550-554）
  ///
  /// 开启后「第一章 标题名」分两行排版：第一行序号，第二行名称
  bool get splitChapterTitle => config.splitChapterTitle;
  set splitChapterTitle(bool value) {
    config.splitChapterTitle = value;
  }

  // ==================== 状态栏和导航栏 ====================

  /// 文本底部对齐（对应原项目 ReadBookConfig.textBottomJustify Line 238）
  bool get textBottomJustify =>
      _prefs.getBool(PreferKey.textBottomJustify) ?? true;
  set textBottomJustify(bool value) =>
      _prefs.setBool(PreferKey.textBottomJustify, value);

  /// 自动阅读速度（秒/页，对应原项目 ReadBookConfig.kt 行 194）
  /// 默认值 10（对应原项目）
  int get autoReadSpeed => _prefs.getInt(PreferKey.autoReadSpeed) ?? 10;
  set autoReadSpeed(int value) => _prefs.setInt(PreferKey.autoReadSpeed, value);

  // ==================== 亮度调节 ====================

  /// 自定义亮度 (0.0-1.0)
  double get brightness => _prefs.getDouble('brightness') ?? 0.5;
  set brightness(double value) => _prefs.setDouble('brightness', value);

  /// 段落缩进（对应原项目 ReadBookConfig.paragraphIndent Line 324-328）
  ///
  /// 代理到 config.paragraphIndent
  String get paragraphIndent => config.paragraphIndent;
  set paragraphIndent(String value) {
    config.paragraphIndent = value;
  }

  /// 是否下划线（对应原项目 ReadBookConfig.underline Line 330-334）
  ///
  /// 代理到 config.underline
  bool get underline => config.underline;
  set underline(bool value) {
    config.underline = value;
  }

  /// 下划线是否使用虚线（对应上游 01/13 线型增强）
  bool get underlineDashed => config.underlineDashed;
  set underlineDashed(bool value) {
    config.underlineDashed = value;
  }

  // ===== 下划线样式（对应上游 UNDERLINE_MODE_* 体系）=====

  /// 下划线线型（0 关 1 实线 2 虚线 3 点线 4 双线 5 波浪 6 双虚线）
  int get underlineMode => config.underlineMode;
  set underlineMode(int value) => config.underlineMode = value;

  /// 下划线颜色（0 = 跟随默认灰）
  int get underlineColor => config.underlineColor;
  set underlineColor(int value) => config.underlineColor = value;

  /// 是否自定义过下划线颜色
  bool get underlineColorSet => config.underlineColorSet;
  set underlineColorSet(bool value) => config.underlineColorSet = value;

  /// 下划线粗细（0..10，默认 1）
  double get underlineWidth => config.underlineWidth;
  set underlineWidth(double value) => config.underlineWidth = value;

  /// 下划线与文字的距离（0..30，默认 4）
  double get underlineDistance => config.underlineDistance;
  set underlineDistance(double value) => config.underlineDistance = value;

  /// 正文是否显示下划线
  bool get underlineBodyEnabled => config.underlineBodyEnabled;
  set underlineBodyEnabled(bool value) =>
      config.underlineBodyEnabled = value;

  /// 章节标题是否显示下划线
  bool get underlineTitleEnabled => config.underlineTitleEnabled;
  set underlineTitleEnabled(bool value) =>
      config.underlineTitleEnabled = value;

  /// 标题模式（对应原项目 ReadBookConfig.titleMode Line 299-303）
  ///
  /// 代理到 config.titleMode
  int get titleMode => config.titleMode;

  /// 标题颜色（0 = 跟随正文颜色；对应上游 Config.titleColor）
  int get titleColor => config.titleColor;
  set titleColor(int value) => config.titleColor = value;

  /// 章节编号字号（相对正文字号的偏移，0 = 与正文同号；对应上游 titleNumberSize）
  int get titleNumberSize => config.titleNumberSize;
  set titleNumberSize(int value) => config.titleNumberSize = value;

  /// 章节编号颜色（0 = 跟随正文颜色；对应上游 titleNumberTextColor）
  int get titleNumberColor => config.titleNumberColor;
  set titleNumberColor(int value) => config.titleNumberColor = value;

  /// 章节编号与标题文字的间距
  int get titleNumberSpacing => config.titleNumberSpacing;
  set titleNumberSpacing(int value) =>
      config.titleNumberSpacing = value;

  /// 上下边距联动（设置界面滑块联动）
  bool get paddingTopBottomLinked => config.paddingTopBottomLinked;
  set paddingTopBottomLinked(bool value) =>
      config.paddingTopBottomLinked = value;

  // ===== 段评图标（对应上游 reviewIcon* 与 put/removeReviewIconSvgTemplate）=====

  /// 段评内置图标颜色（0 = 跟随主题）
  int get reviewIconColor => config.reviewIconColor;
  set reviewIconColor(int value) => config.reviewIconColor = value;

  /// 段评图标 SVG（书源自定义段评图标）
  String get reviewIconSvg => config.reviewIconSvg;
  set reviewIconSvg(String value) => config.reviewIconSvg = value;

  /// 段评图标缩放百分比（收敛到 50..200，对齐上游 coerceIn）
  int get reviewIconScale => config.reviewIconScale;
  set reviewIconScale(int value) =>
      config.reviewIconScale = value.clamp(50, 200);

  /// 段评 SVG 模板列表
  List<ReviewIconSvgTemplate> get reviewIconSvgTemplates =>
      config.reviewIconSvgTemplates;

  /// 添加/更新段评 SVG 模板（按 svg 去重，同 svg 只保留一条可改名）
  void putReviewIconSvgTemplate(String name, String svg) {
    final normalizedName = name.trim();
    final normalizedSvg = svg.trim();
    if (normalizedName.isEmpty || normalizedSvg.isEmpty) return;
    final templates = <String, ReviewIconSvgTemplate>{
      for (final t in config.reviewIconSvgTemplates) t.svg.trim(): t,
    };
    templates[normalizedSvg] = ReviewIconSvgTemplate(
      name: normalizedName,
      svg: normalizedSvg,
    );
    config.reviewIconSvgTemplates = templates.values.toList();
  }

  /// 删除段评 SVG 模板
  void removeReviewIconSvgTemplate(String svg) {
    final normalizedSvg = svg.trim();
    config.reviewIconSvgTemplates = config.reviewIconSvgTemplates
        .where((t) => t.svg.trim() != normalizedSvg)
        .toList();
  }
  set titleMode(int value) {
    config.titleMode = value;
  }

  /// 标题字体大小（对应原项目 ReadBookConfig.titleSize Line 305-309）
  ///
  /// 代理到 config.titleSize
  int get titleSize => config.titleSize;
  set titleSize(int value) {
    config.titleSize = value;
  }

  /// 标题顶部间距（对应原项目 ReadBookConfig.titleTopSpacing Line 311-315）
  ///
  /// 代理到 config.titleTopSpacing
  int get titleTopSpacing => config.titleTopSpacing;
  set titleTopSpacing(int value) {
    config.titleTopSpacing = value;
  }

  /// 标题底部间距（对应原项目 ReadBookConfig.titleBottomSpacing Line 317-321）
  ///
  /// 代理到 config.titleBottomSpacing
  int get titleBottomSpacing => config.titleBottomSpacing;
  set titleBottomSpacing(int value) {
    config.titleBottomSpacing = value;
  }

  /// 字间距（对应原项目 ReadBookConfig.letterSpacing Line 275-279）
  ///
  /// 代理到 config.letterSpacing
  double get letterSpacing => config.letterSpacing;
  set letterSpacing(double value) {
    config.letterSpacing = value;
  }

  /// 行间距额外值（对应原项目 ReadBookConfig.lineSpacingExtra Line 281-285）
  ///
  /// 代理到 config.lineSpacingExtra
  int get lineSpacingExtra => config.lineSpacingExtra;
  set lineSpacingExtra(int value) {
    config.lineSpacingExtra = value;
  }

  /// 背景透明度（对应原项目 ReadBookConfig.bgAlpha Line 245-249）
  ///
  /// 代理到 config.bgAlpha
  int get bgAlpha => config.bgAlpha;
  set bgAlpha(int value) {
    config.bgAlpha = value;
  }

  /// 标题是否居中（对应原项目 ReadBookConfig.isMiddleTitle Line 310）
  bool get isMiddleTitle => titleMode == 1;

  /// 标题是否右对齐（对应原项目 ReadBookConfig.isRightTitle）
  bool get isRightTitle => titleMode == 3;

  /// 文本两端对齐（对应原项目 ReadBookConfig.textFullJustify Line 233）
  bool get textFullJustify =>
      _prefs.getBool(PreferKey.textFullJustify) ?? true;
  set textFullJustify(bool value) =>
      _prefs.setBool(PreferKey.textFullJustify, value);

  /// 是否共享排版（对应原项目 ReadBookConfig.shareLayout Line 222-227）
  /// 共享排版时，文字大小/间距/边距等共用 shareConfig
  bool get shareLayout => _prefs.getBool(PreferKey.shareLayout) ?? false;
  set shareLayout(bool value) {
    if (_prefs.getBool(PreferKey.shareLayout) != value) {
      unawaited(_prefs.setBool(PreferKey.shareLayout, value));
    }
  }

  /// 获取当前生效的配置（对应原项目 ReadBookConfig.config Line 243）
  /// 共享排版时使用 shareConfig，否则使用 durConfig
  Config get config => shareLayout ? (shareConfig ?? durConfig) : durConfig;

  // ==================== 状态栏和导航栏隐藏 ====================

  /// 是否隐藏状态栏（对应原项目 ReadBookConfig.hideStatusBar Line 239）
  bool get hideStatusBar => _prefs.getBool(PreferKey.hideStatusBar) ?? false;
  set hideStatusBar(bool value) =>
      _prefs.setBool(PreferKey.hideStatusBar, value);

  /// 是否隐藏导航栏（对应原项目 ReadBookConfig.hideNavigationBar Line 240）
  bool get hideNavigationBar =>
      _prefs.getBool(PreferKey.hideNavigationBar) ?? false;
  set hideNavigationBar(bool value) =>
      _prefs.setBool(PreferKey.hideNavigationBar, value);

  // ==================== 阅读提示配置 ====================

  /// 顶部左侧提示类型（对应原项目 Config.tipHeaderLeft = ReadTipConfig.time = 2）
  int get tipHeaderLeft => _prefs.getInt('tipHeaderLeft') ?? 2; // time
  set tipHeaderLeft(int value) => _prefs.setInt('tipHeaderLeft', value);

  /// 顶部中间提示类型（对应原项目 Config.tipHeaderMiddle = ReadTipConfig.none = 0）
  int get tipHeaderMiddle => _prefs.getInt('tipHeaderMiddle') ?? 0; // none
  set tipHeaderMiddle(int value) => _prefs.setInt('tipHeaderMiddle', value);

  /// 顶部右侧提示类型（对应原项目 Config.tipHeaderRight = ReadTipConfig.battery = 3）
  int get tipHeaderRight => _prefs.getInt('tipHeaderRight') ?? 3; // battery
  set tipHeaderRight(int value) => _prefs.setInt('tipHeaderRight', value);

  /// 底部左侧提示类型（对应原项目 Config.tipFooterLeft = ReadTipConfig.chapterTitle = 1）
  int get tipFooterLeft => _prefs.getInt('tipFooterLeft') ?? 1; // chapterTitle
  set tipFooterLeft(int value) => _prefs.setInt('tipFooterLeft', value);

  /// 底部中间提示类型（对应原项目 Config.tipFooterMiddle = ReadTipConfig.none = 0）
  int get tipFooterMiddle => _prefs.getInt('tipFooterMiddle') ?? 0; // none
  set tipFooterMiddle(int value) => _prefs.setInt('tipFooterMiddle', value);

  /// 底部右侧提示类型（对应原项目 Config.tipFooterRight = ReadTipConfig.pageAndTotal = 6）
  int get tipFooterRight => _prefs.getInt('tipFooterRight') ?? 6; // pageAndTotal
  set tipFooterRight(int value) => _prefs.setInt('tipFooterRight', value);

  /// 顶部显示模式 (0=状态栏显示时隐藏, 1=始终显示, 2=始终隐藏)
  int get headerMode => _prefs.getInt('headerMode') ?? 0;
  set headerMode(int value) => _prefs.setInt('headerMode', value);

  /// 底部显示模式 (0=始终显示, 1=始终隐藏)
  int get footerMode => _prefs.getInt('footerMode') ?? 0;
  set footerMode(int value) => _prefs.setInt('footerMode', value);

  /// 提示文字颜色（对应原项目 Config.tipColor = 0）
  int get tipColor => _prefs.getInt('tipColor') ?? 0;
  set tipColor(int value) => _prefs.setInt('tipColor', value);

  /// 页眉页脚提示字号（对应上游 Config.tipTextSize = 12）
  int get tipTextSize => _prefs.getInt('tipTextSize') ?? 12;
  set tipTextSize(int value) => _prefs.setInt('tipTextSize', value);

  /// 提示分割线颜色（对应原项目 Config.tipDividerColor = -1）
  int get tipDividerColor => _prefs.getInt('tipDividerColor') ?? -1;
  set tipDividerColor(int value) => _prefs.setInt('tipDividerColor', value);

  // ==================== 工具方法 ====================

  /// 配置读取失败后回写默认配置，让错误只出现一次
  static Future<void> _tryHealConfigFile() async {
    try {
      await saveConfigList();
    } catch (_) {
      // 自愈写失败（只读目录等）不影响本次启动，下次再试
    }
  }

  /// 保存配置到文件（对应原项目 Line 119-132）
  Future<void> save() async {
    await saveConfigList();
  }

  /// 重置为默认配置
  ///
  /// 配置均已改为直接读写 prefs，清空后各 getter 会自动回落到各自的
  /// 默认值，无需再单独初始化。
  void resetToDefaults() {
    unawaited(_prefs.clear());
  }

  // ==================== 配置文件管理（对应原项目的 initConfigs/initShareConfig）====================

  /// 初始化阅读配置（对应原项目的 fun initConfigs()）
  static Future<void> initConfigs() async {
    // 1. 缓存应用文件目录路径（对应原项目 appCtx.externalFiles）
    //    供 Config 类的 curBgDrawable() 和 getBgPath() 同步使用
    try {
      _appFilesDir = await AppPaths.root;
    } catch (_) {
      _appFilesDir = '';
    }

    // 2. 加载并缓存默认配置列表（对应原项目 DefaultData.readConfigs）
    //    供 resetAll() 同步使用，避免循环依赖 DefaultData
    await _loadDefaultConfigs();

    // 3. 加载用户配置文件
    try {
      final configPath = await configFilePath;
      final configFile = File(configPath);

      if (await configFile.exists()) {
        final json = await configFile.readAsString();
        if (json.trim().isEmpty) {
          // 文件存在但为空（debug 下热重启/强停打断了写入，或磁盘写满）。
          // 上游 Gson 对空串返回 null 直接走默认配置，不视为错误；
          // 这里同样静默回落到默认，并立刻回写自愈，避免每次启动
          // 都刷一条「读取排版配置文件出错: Unexpected end of input」。
          configList.clear();
          configList.addAll(_defaultConfigs ?? _createFallbackDefaults());
          await _tryHealConfigFile();
        } else {
          final list = jsonDecode(json) as List;
          configList.clear();
          configList.addAll(
            list.map((item) => Config.fromJson(item as Map<String, dynamic>)),
          );
          if (kDebugMode) {
            debugPrint(
              '[initConfigs] 已加载 ${configList.length} 套 <- $configPath '
              'first.bgStr=${configList.isNotEmpty ? configList[0].bgStr : "-"}',
            );
          }
        }
      } else {
        if (kDebugMode) {
          debugPrint('[initConfigs] 配置文件不存在 <- $configPath（使用默认）');
        }
        // 使用默认配置（对应原项目 Line 87: configs ?: DefaultData.readConfigs）
        configList.clear();
        configList.addAll(_defaultConfigs ?? _createFallbackDefaults());
      }
    } catch (e) {
      // 内容确实损坏（非空但 JSON 非法）才记日志，并且回写默认配置自愈，
      // 否则每次启动都会重复报同一条错误。
      AppLog().put('读取排版配置文件出错', error: e);
      configList.clear();
      configList.addAll(_defaultConfigs ?? _createFallbackDefaults());
      await _tryHealConfigFile();
    }

    // 4. 从 SharedPreferences 加载样式选择索引（对应原项目字段初始化时的 getPrefInt）
    final prefs = AppConfig.instance.prefs;
    _readStyleSelect = prefs.getInt(PreferKey.readStyleSelect) ?? 0;
    _comicStyleSelect = prefs.getInt(PreferKey.comicStyleSelect) ?? _readStyleSelect;
  }

  /// 加载 assets 里的默认样式（含微信读书等 6 套预设）
  ///
  /// 抽成独立方法，供 `initConfigs` 与 `getConfig` 的兜底路径复用。
  static Future<void> _loadDefaultConfigs() async {
    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/readConfig.json',
      );
      final List<dynamic> jsonList = jsonDecode(jsonString);
      _defaultConfigs = jsonList
          .map((e) => Config.fromJson(e as Map<String, dynamic>))
          .toList();
      if (kDebugMode) {
        debugPrint(
          '[initConfigs] 默认样式 ${_defaultConfigs!.length} 套: '
          '${_defaultConfigs!.map((c) => c.name).join(",")}',
        );
      }
    } catch (e) {
      AppLog().put('加载默认阅读配置失败', error: e);
      _defaultConfigs = null;
      if (kDebugMode) {
        debugPrint('[initConfigs] 默认样式加载失败: $e');
      }
    }
  }

  /// 创建备用默认配置（当 assets 加载失败时使用）
  static List<Config> _createFallbackDefaults() {
    return List.generate(5, (_) => Config());
  }

  /// 初始化共享配置（对应原项目的 fun initShareConfig()）
  ///
  /// [normalizeUnderline] 为 false 时跳过归一化：恢复备份流程里样式偏好随后
  /// 才会写入，过早归一化会让旧设备的选中样式覆盖新恢复的下划线设置。
  static Future<void> initShareConfig({bool normalizeUnderline = true}) async {
    try {
      final sharePath = await shareConfigFilePath;
      final shareFile = File(sharePath);

      if (await shareFile.exists()) {
        final json = await shareFile.readAsString();
        final map = jsonDecode(json) as Map<String, dynamic>;
        shareConfig = Config.fromJson(map);
      } else {
        // 使用第 6 个配置或默认配置
        shareConfig = configList.length > 5 ? configList[5] : Config();
      }
    } catch (_) {
      shareConfig = configList.length > 5 ? configList[5] : Config();
    }
    if (normalizeUnderline) normalizeUnderlineConfig();
  }

  /// 获取所有图片背景路径列表（对应原项目的 getAllPicBgStr）
  ///
  /// 返回: 背景图片路径列表，如果为空则返回空列表
  static List<String> getAllPicBgStr() {
    final list = <String>[];

    // 遍历所有配置，收集 bgType == 2 的背景图片路径
    for (final config in configList) {
      if (config.bgType == 2) {
        list.add(config.bgStr);
      }
      if (config.bgTypeNight == 2) {
        list.add(config.bgStrNight);
      }
      if (config.bgTypeEInk == 2) {
        list.add(config.bgStrEInk);
      }
    }

    return list;
  }

  /// 删除当前配置（对应原项目 ReadBookConfig.deleteDur Line 150-163）
  ///
  /// 只有当配置数量大于5时才允许删除，保留至少5个默认配置
  /// 删除后分别调整 readStyleSelect 和 comicStyleSelect 索引
  ///
  /// 返回: 是否删除成功
  static bool deleteDur() {
    if (configList.length > 5) {
      final removeIndex = styleSelect;
      configList.removeAt(removeIndex);
      // 对应原项目: 通过 setter 赋值，自动持久化到 SharedPreferences
      if (removeIndex <= readStyleSelect) {
        readStyleSelect = readStyleSelect - 1;
      }
      if (removeIndex <= comicStyleSelect) {
        comicStyleSelect = comicStyleSelect - 1;
      }
      return true;
    }
    return false;
  }

  /// 获取导出配置（对应原项目 ReadBookConfig.getExportConfig Line 395-438）
  ///
  /// 基于 durConfig 复制一份配置，如果共享排版则合并 shareConfig 的排版相关字段
  ///
  /// 返回: 用于导出的 Config 对象
  static Config getExportConfig() {
    final exportConfig = durConfig.copyWith();

    if (instance.shareLayout && shareConfig != null) {
      // 共享排版时，合并 shareConfig 的排版相关字段
      exportConfig.textFont = shareConfig!.textFont;
      exportConfig.titleFont = shareConfig!.titleFont;
      exportConfig.textBold = shareConfig!.textBold;
      exportConfig.titleBold = shareConfig!.titleBold;
      exportConfig.titleLineSpacingExtra = shareConfig!.titleLineSpacingExtra;
      exportConfig.textSize = shareConfig!.textSize;
      exportConfig.letterSpacing = shareConfig!.letterSpacing;
      exportConfig.lineSpacingExtra = shareConfig!.lineSpacingExtra;
      exportConfig.paragraphSpacing = shareConfig!.paragraphSpacing;
      exportConfig.titleMode = shareConfig!.titleMode;
      exportConfig.splitChapterTitle = shareConfig!.splitChapterTitle;
      exportConfig.titleSize = shareConfig!.titleSize;
      exportConfig.titleTopSpacing = shareConfig!.titleTopSpacing;
      exportConfig.titleBottomSpacing = shareConfig!.titleBottomSpacing;
      exportConfig.paddingBottom = shareConfig!.paddingBottom;
      exportConfig.paddingLeft = shareConfig!.paddingLeft;
      exportConfig.paddingRight = shareConfig!.paddingRight;
      exportConfig.paddingTop = shareConfig!.paddingTop;
      exportConfig.headerPaddingBottom = shareConfig!.headerPaddingBottom;
      exportConfig.headerPaddingLeft = shareConfig!.headerPaddingLeft;
      exportConfig.headerPaddingRight = shareConfig!.headerPaddingRight;
      exportConfig.headerPaddingTop = shareConfig!.headerPaddingTop;
      exportConfig.footerPaddingBottom = shareConfig!.footerPaddingBottom;
      exportConfig.footerPaddingLeft = shareConfig!.footerPaddingLeft;
      exportConfig.footerPaddingRight = shareConfig!.footerPaddingRight;
      exportConfig.footerPaddingTop = shareConfig!.footerPaddingTop;
      exportConfig.showHeaderLine = shareConfig!.showHeaderLine;
      exportConfig.showFooterLine = shareConfig!.showFooterLine;
      exportConfig.tipHeaderLeft = shareConfig!.tipHeaderLeft;
      exportConfig.tipHeaderMiddle = shareConfig!.tipHeaderMiddle;
      exportConfig.tipHeaderRight = shareConfig!.tipHeaderRight;
      exportConfig.tipFooterLeft = shareConfig!.tipFooterLeft;
      exportConfig.tipFooterMiddle = shareConfig!.tipFooterMiddle;
      exportConfig.tipFooterRight = shareConfig!.tipFooterRight;
      exportConfig.tipColor = shareConfig!.tipColor;
      exportConfig.tipTextSize = shareConfig!.tipTextSize;
      exportConfig.textAccentColor = shareConfig!.textAccentColor;
      exportConfig.textAccentColorNight = shareConfig!.textAccentColorNight;
      exportConfig.textAccentColorEInk = shareConfig!.textAccentColorEInk;
      exportConfig.headerMode = shareConfig!.headerMode;
      exportConfig.footerMode = shareConfig!.footerMode;
    }

    return exportConfig;
  }

  /// 清除背景图片和缓存（对应原项目 ReadBookConfig.clearBgAndCache Line 165-182）
  ///
  /// 功能：
  /// 1. 收集所有配置中使用的背景图片路径
  /// 2. 删除未使用的背景图片
  /// 3. 清除阅读配置缓存目录
  static Future<void> clearBgAndCache() async {
    try {
      // 1. 收集所有配置中使用的背景图片路径（对应原项目 Line 166-173）
      final bgs = <String>{};
      for (final config in configList) {
        for (var i = 0; i < 3; i++) {
          final bgPath = config.getBgPath(i);
          if (bgPath != null) {
            bgs.add(bgPath);
          }
        }
      }

      // 2. 删除未使用的背景图片（对应原项目 Line 174-178）
      final bgRoot = await AppPaths.bgDir;
      final bgDir = Directory(bgRoot);

      if (await bgDir.exists()) {
        final bgFiles = await bgDir.list().toList();
        for (final bgFile in bgFiles) {
          if (bgFile is File && !bgs.contains(bgFile.path)) {
            await bgFile.delete();
          }
        }
      }

      // 3. 清除阅读配置缓存目录（对应原项目 Line 179-181）
      final cacheDir = await getTemporaryDirectory();
      final readConfigCacheDir = Directory('${cacheDir.path}/readConfig');

      if (await readConfigCacheDir.exists()) {
        await readConfigCacheDir.delete(recursive: true);
      }

      // 4. 删除 readConfig.zip（对应原项目 Line 180-181）
      final configZipPath = '${cacheDir.path}/readConfig.zip';
      final zipFile = File(configZipPath);

      if (await zipFile.exists()) {
        await zipFile.delete();
      }
    } catch (_) {}
  }

  /// 重置所有配置为默认值（对应原项目 ReadBookConfig.resetAll Line 184-190）
  ///
  /// 当配置列表不足5个时调用，使用 DefaultData.readConfigs 重置为默认配置
  /// 保留当前配置不变，补充缺失的配置项
  static void resetAll() {
    final defaults = _defaultConfigs ?? _createFallbackDefaults();
    configList.clear();
    configList.addAll(defaults.map((c) => c.copyWith()));
    unawaited(saveConfigList());
  }

  /// 导入阅读配置（对应原项目 ReadBookConfig.import Line 460-528）
  ///
  /// 从 ZIP 字节数组中导入单个阅读配置
  ///
  /// 参数:
  ///   bytes: ZIP 文件的字节数组
  ///
  /// 返回: 导入的 Config 对象
  static Future<Config> import(Uint8List bytes) async {
    try {
      // 1. 解压 ZIP 文件到临时目录（对应原项目 Line 461-467）
      final cacheDir = await getTemporaryDirectory();
      final configZipPath = '${cacheDir.path}/readConfig.zip';
      final configDir = Directory('${cacheDir.path}/readConfig');

      // 删除旧文件
      final oldZipFile = File(configZipPath);
      if (await oldZipFile.exists()) {
        await oldZipFile.delete();
      }
      if (await configDir.exists()) {
        await configDir.delete(recursive: true);
      }

      // 写入 ZIP 文件
      final zipFile = File(configZipPath);
      await zipFile.writeAsBytes(bytes);

      // 创建配置目录（对应原项目 Line 466: configDir.createFolderReplace()）
      if (await configDir.exists()) {
        await configDir.delete(recursive: true);
      }
      await configDir.create(recursive: true);

      // 解压 ZIP 文件（对应原项目 Line 467: ZipUtils.unZipToPath(zipFile, configDir)）
      await ZipUtils.unzip(configZipPath, configDir.path);

      // 2. 读取配置文件（对应原项目 Line 468-469）
      final configFile = File('${configDir.path}/$configFileName');
      if (!await configFile.exists()) {
        throw Exception('配置文件不存在');
      }

      final jsonText = await configFile.readAsString();
      final jsonMap = jsonDecode(jsonText) as Map<String, dynamic>;
      final config = Config.fromJson(jsonMap);

      // 3. 处理字体文件（对应原项目 Line 470-483）
      // 正文字体与标题字体各处理一次（对应原项目 importFont 对两个字段都调用）
      config.textFont = await _importFont(config.textFont, configDir.path);
      config.titleFont = await _importFont(config.titleFont, configDir.path);

      // 4. 处理背景图片（对应原项目 Line 484-525）
      // 日间模式背景
      if (config.bgType == 2) {
        final bgName = _getFileName(config.bgStr);
        config.bgStr = bgName;
        final bgRoot = await AppPaths.bgDir;
        final bgPath = '$bgRoot/$bgName';

        if (!await File(bgPath).exists()) {
          final bgFile = File('${configDir.path}/$bgName');
          if (await bgFile.exists()) {
            final bgDir = Directory(bgRoot);
            if (!await bgDir.exists()) {
              await bgDir.create(recursive: true);
            }
            await bgFile.copy(bgPath);
          }
        }
        config.bgStr = bgPath;
      }

      // 夜间模式背景
      if (config.bgTypeNight == 2) {
        final bgName = _getFileName(config.bgStrNight);
        config.bgStrNight = bgName;
        final bgRoot = await AppPaths.bgDir;
        final bgPath = '$bgRoot/$bgName';

        if (!await File(bgPath).exists()) {
          final bgFile = File('${configDir.path}/$bgName');
          if (await bgFile.exists()) {
            final bgDir = Directory(bgRoot);
            if (!await bgDir.exists()) {
              await bgDir.create(recursive: true);
            }
            await bgFile.copy(bgPath);
          }
        }
        config.bgStrNight = bgPath;
      }

      // EInk 模式背景
      if (config.bgTypeEInk == 2) {
        final bgName = _getFileName(config.bgStrEInk);
        config.bgStrEInk = bgName;
        final bgRoot = await AppPaths.bgDir;
        final bgPath = '$bgRoot/$bgName';

        if (!await File(bgPath).exists()) {
          final bgFile = File('${configDir.path}/$bgName');
          if (await bgFile.exists()) {
            final bgDir = Directory(bgRoot);
            if (!await bgDir.exists()) {
              await bgDir.create(recursive: true);
            }
            await bgFile.copy(bgPath);
          }
        }
        config.bgStrEInk = bgPath;
      }

      return config;
    } catch (e) {
      rethrow;
    }
  }

  /// 参与下划线归一化的配置集合：configList + 独立的 shareConfig
  static List<Config> get _underlineConfigs {
    final configs = List<Config>.from(configList);
    final share = shareConfig;
    if (share != null && !configs.any((c) => identical(c, share))) {
      configs.add(share);
    }
    return configs;
  }

  /// 配置对象被整体替换（如恢复备份后重新 init）时，缓存的引用需要失效
  static bool _underlineSourcesChanged() {
    if (_normalizedUnderlineConfigRefs.length != configList.length) return true;
    for (var i = 0; i < configList.length; i++) {
      if (!identical(_normalizedUnderlineConfigRefs[i], configList[i])) {
        return true;
      }
    }
    final share = shareConfig;
    final independent =
        share != null && !configList.any((c) => identical(c, share));
    return !identical(_normalizedShareConfig, independent ? share : null);
  }

  /// 把选中样式（或任一具备新版本的样式）的下划线设置传播到所有样式。
  ///
  /// 对应上游 `ReadBookConfig.normalizeUnderlineConfigs`：下划线本来就是
  /// 「全局一套、存进每套配置以兼容老备份」的字段。不归一化会让恢复备份后
  /// 旧设备的选中样式继续覆盖其它样式的下划线设置（上游 #1395）。
  static void normalizeUnderlineConfigs(
    List<Config> configs, {
    int legacyIndex = 0,
  }) {
    if (configs.isEmpty) return;

    Config? preferred;
    if (legacyIndex >= 0 && legacyIndex < configs.length) {
      preferred = configs[legacyIndex];
    }

    Config? firstWhere(bool Function(Config) test) {
      for (final c in configs) {
        if (test(c)) return c;
      }
      return null;
    }

    // 与上游保持一致的选择顺序：优先选中样式里版本最新的，其次任一新版本，
    // 再退到非关闭状态的样式，最后才用第一套。
    Config? source =
        preferred != null &&
                preferred.underlineConfigVersion >= underlineConfigVersion
            ? preferred
            : null;
    source ??= firstWhere(
      (c) => c.underlineConfigVersion >= underlineConfigVersion,
    );
    source ??=
        preferred != null && preferred.underlineMode != underlineModeOff
            ? preferred
            : null;
    source ??= firstWhere((c) => c.underlineMode != underlineModeOff);
    source ??= configs.first;

    final hasNew = source.underlineConfigVersion >= underlineConfigVersion;
    final mode = source.underlineMode
        .clamp(underlineModeOff, underlineModeDoubleDashed)
        .toInt();
    final color = hasNew ? source.underlineColor : 0;
    final colorSet = hasNew && source.underlineColorSet;
    final width = hasNew
        ? source.underlineWidth
            .clamp(minUnderlineWidth, maxUnderlineWidth)
            .toDouble()
        : defaultUnderlineWidth;
    final distance = hasNew
        ? source.underlineDistance
            .clamp(minUnderlineDistance, maxUnderlineDistance)
            .toDouble()
        : defaultUnderlineDistance;
    final bodyEnabled = hasNew ? source.underlineBodyEnabled : true;
    final titleEnabled = hasNew ? source.underlineTitleEnabled : true;

    for (final config in configs) {
      config.underlineMode = mode;
      config.underlineColor = color;
      config.underlineColorSet = colorSet;
      config.underlineWidth = width;
      config.underlineDistance = distance;
      config.underlineBodyEnabled = bodyEnabled;
      config.underlineTitleEnabled = titleEnabled;
      config.underlineConfigVersion = underlineConfigVersion;
    }
  }

  /// 幂等的归一化入口（对应上游 private normalizeUnderlineConfig）
  static void normalizeUnderlineConfig({bool force = false}) {
    final share = shareConfig;
    final shareNeedsInit =
        share != null && share.underlineConfigVersion < underlineConfigVersion;
    if (!force &&
        _underlineConfigInitialized &&
        !configList.any(
          (c) => c.underlineConfigVersion < underlineConfigVersion,
        ) &&
        !shareNeedsInit &&
        !_underlineSourcesChanged()) {
      return;
    }
    normalizeUnderlineConfigs(
      _underlineConfigs,
      legacyIndex: readStyleSelect,
    );
    _underlineConfigInitialized = true;
    _normalizedUnderlineConfigRefs = List<Config>.from(configList);
    _normalizedShareConfig = share;
  }

  /// 恢复备份、样式偏好已应用后再归一化（对应上游 #1395 的修复）
  static void normalizeUnderlineConfigAfterRestore() {
    normalizeUnderlineConfig(force: true);
  }

  /// 保存配置列表（对应原项目 ReadBookConfig.save Line 119-132）
  ///
  /// 将 configList 和 shareConfig 保存到 JSON 文件
  static Future<void> saveConfigList() async {
    normalizeUnderlineConfig();
    try {
      // 保存 configList
      final configPath = await configFilePath;
      final configFile = File(configPath);
      // 确保父目录存在
      final configDir = path.dirname(configPath);
      if (!Directory(configDir).existsSync()) {
        Directory(configDir).createSync(recursive: true);
      }
      final configJson = jsonEncode(
        configList.map((config) => config.toJson()).toList(),
      );
      // 先写临时文件再改名：直接 writeAsString 会先把目标截断，
      // 进程在写入途中被杀（debug 热重启/强停）就留下 0 字节文件。
      final tmpFile = File('$configPath.tmp');
      await tmpFile.writeAsString(configJson, flush: true);
      try {
        await tmpFile.rename(configPath);
      } catch (_) {
        // 部分平台（Windows）目标已存在时 rename 会失败：删掉再改。
        // 即便这一步被打断，读取侧也已能容忍空/缺失文件并自愈。
        if (await configFile.exists()) await configFile.delete();
        await tmpFile.rename(configPath);
      }
      if (kDebugMode) {
        debugPrint(
          '[saveConfigList] ${configJson.length}B -> $configPath '
          'first.bgStr=${configList.isNotEmpty ? configList[0].bgStr : "-"}',
        );
      }

      // 保存 shareConfig
      if (shareConfig != null) {
        final sharePath = await shareConfigFilePath;
        final shareDir = path.dirname(sharePath);
        if (!Directory(shareDir).existsSync()) {
          Directory(shareDir).createSync(recursive: true);
        }
        final shareFile = File(sharePath);
        final shareJson = jsonEncode(shareConfig!.toJson());
        await shareFile.writeAsString(shareJson);
      }
    } catch (e) {
      rethrow;
    }
  }

  /// 获取文件名（辅助方法）
  static String _getFileName(String path) {
    return path.split('/').last.split('\\').last;
  }

  /// 导入时把 ZIP 内的字体文件拷到应用字体目录（对应原项目 importFont）
  ///
  /// [fontName] 配置里保存的字体文件名（导入方存的是文件名而非绝对路径）
  /// [configDirPath] 解压后的配置目录
  ///
  /// 返回: 应用字体目录下的绝对路径；文件不存在或原值为空时返回空串
  static Future<String> _importFont(
    String fontName,
    String configDirPath,
  ) async {
    if (fontName.isEmpty) return '';
    final fontRoot = await AppPaths.fontDir;
    final fontPath = '$fontRoot/$fontName';
    final fontFile = File('$configDirPath/$fontName');

    if (await fontFile.exists()) {
      final fontDir = Directory(fontRoot);
      if (!await fontDir.exists()) {
        await fontDir.create(recursive: true);
      }
      if (!await File(fontPath).exists()) {
        await fontFile.copy(fontPath);
      }
      return fontPath;
    }
    return '';
  }
}

/// 阅读配置数据类 - 对应原项目 ReadBookConfig.Config (L531-755)
///
/// 存储单个阅读配置的完整信息
/// 段评图标 SVG 模板（对应上游 `ReadBookConfig.ReviewIconSvgTemplate`）
///
/// 段评（书源评论）渲染时按 svg 内容匹配并显示为内置图标；
/// 按 svg 去重（同一段 svg 只保留一条，name 可改名）。
class ReviewIconSvgTemplate {
  const ReviewIconSvgTemplate({this.name = '', this.svg = ''});

  factory ReviewIconSvgTemplate.fromJson(Map<String, dynamic> json) =>
      ReviewIconSvgTemplate(
        name: json['name'] as String? ?? '',
        svg: json['svg'] as String? ?? '',
      );

  final String name;
  final String svg;

  Map<String, dynamic> toJson() => {'name': name, 'svg': svg};

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReviewIconSvgTemplate &&
          other.name == name &&
          other.svg == svg;

  @override
  int get hashCode => Object.hash(name, svg);
}

class Config {
  /// 配置名称
  String name;

  /// 白天背景（颜色值或图片路径）
  String bgStr;

  /// 夜间背景
  String bgStrNight;

  /// EInk 背景
  String bgStrEInk;

  /// 背景透明度 (0-100)
  int bgAlpha;

  /// 白天背景类型 (0:颜色, 1:assets图片, 2:其它图片)
  int bgType;

  /// 夜间背景类型
  int bgTypeNight;

  /// EInk 背景类型
  int bgTypeEInk;

  /// 白天是否暗色状态栏
  bool darkStatusIcon;

  /// 夜间是否暗色状态栏
  bool darkStatusIconNight;

  /// EInk 是否暗色状态栏
  bool darkStatusIconEInk;

  /// 白天文字颜色
  String textColor;

  /// 夜间文字颜色
  String textColorNight;

  /// EInk 文字颜色
  String textColorEInk;

  /// 强调文字颜色（朗读中/搜索结果高亮，对应上游 Config.textAccentColor）
  String textAccentColor;
  String textAccentColorNight;
  String textAccentColorEInk;

  /// 翻页动画 (白天)
  int pageAnim;

  /// 翻页动画 (EInk)
  int pageAnimEInk;

  /// 字体路径
  String textFont;

  /// 标题字体路径（空值跟随正文字体，对应原项目 ReadBookConfig.titleFont）
  String titleFont;

  /// 文字粗细 (0:正常, 1:粗体, 2:细体)
  int textBold;

  /// 标题字重（对应原项目 ReadBookConfig.titleBold）
  ///
  /// -1: 跟随原有的「随正文变化」效果, 0:正常, 1:粗体, 2:细体
  int titleBold;

  /// 章节名行距相对字体行高的偏移，单位 0.1（对应原项目
  /// ReadBookConfig.titleLineSpacingExtra，范围 -20..30，默认 0）
  int titleLineSpacingExtra;

  /// 文字大小
  int textSize;

  /// 字间距
  double letterSpacing;

  /// 行间距
  int lineSpacingExtra;

  /// 段距
  int paragraphSpacing;

  /// 标题位置 (0:居左, 1:居中, 2:隐藏)
  int titleMode;

  /// 是否拆分章节标题（序号与名称分两行显示）
  bool splitChapterTitle;

  /// 标题大小
  int titleSize;

  /// 标题顶部间距
  int titleTopSpacing;

  /// 标题底部间距
  int titleBottomSpacing;

  /// 标题颜色（0 = 跟随主题/正文颜色；对应上游 Config.titleColor）
  int titleColor;

  /// 章节编号字号（相对正文字号的偏移；对应上游 Config.titleNumberSize）
  int titleNumberSize;

  /// 章节编号颜色（0 = 跟随正文颜色；对应上游 Config.titleNumberColor）
  int titleNumberColor;

  /// 章节编号与标题文字的间距（对应上游 Config.titleNumberSpacing）
  int titleNumberSpacing;

  /// 段评内置图标颜色（0 = 跟随主题；对应上游 Config.reviewIconColor）
  int reviewIconColor;

  /// 段评图标 SVG（书源自定义段评图标；对应上游 Config.reviewIconSvg）
  String reviewIconSvg;

  /// 段评图标 SVG 模板列表（对应上游 Config.reviewIconSvgTemplates）
  List<ReviewIconSvgTemplate> reviewIconSvgTemplates;

  /// 段评图标缩放百分比（50..200，默认 100；对应上游 Config.reviewIconScale）
  int reviewIconScale;

  /// 段落缩进
  String paragraphIndent;

  /// 是否下划线（对应原项目 ReadBookConfig.underline Line 330-334）
  bool underline;

  /// 下划线线型：true 为虚线（对应上游 01/13 线型增强）
  ///
  /// 旧字段，仅用于读取老配置；新配置请用 [underlineMode]。
  bool underlineDashed;

  // ===== 下划线样式（对应上游 ReadBookConfig 的 UNDERLINE_MODE_* 体系）=====
  //
  // 上游用 underlineMode 取代旧的 underline / underlineDashed 两个布尔：
  //   0 关、1 实线、2 虚线、3 点线、4 双线、5 波浪线、6 双虚线
  // 旧字段仍保留用于读取老配置，加载时由 _migrateLegacyUnderline 转换。

  /// 下划线线型（0 关，其余见上方常量）
  int underlineMode;

  /// 下划线颜色（0 = 跟随文字颜色）
  int underlineColor;

  /// 是否自定义过下划线颜色（false 时跟随文字）
  bool underlineColorSet;

  /// 下划线粗细（对应上游 0..10，默认 1）
  double underlineWidth;

  /// 下划线与文字的距离（对应上游 0..30，默认 4）
  double underlineDistance;

  /// 正文是否显示下划线（对应上游 underlineBodyEnabled）
  bool underlineBodyEnabled;

  /// 章节标题是否显示下划线（对应上游 underlineTitleEnabled）
  bool underlineTitleEnabled;

  /// 下划线配置版本（用于旧数据迁移，对应上游 UNDERLINE_CONFIG_VERSION）
  int underlineConfigVersion;

  /// 底部内边距
  int paddingBottom;

  /// 左侧内边距
  int paddingLeft;

  /// 右侧内边距
  int paddingRight;

  /// 顶部内边距
  int paddingTop;

  /// 上下边距联动（对应上游 Config.paddingTopBottomLinked）：
  /// 设置界面调任一侧滑块时另一侧同步改，默认关闭
  bool paddingTopBottomLinked;

  /// 头部底部内边距
  int headerPaddingBottom;

  /// 头部左侧内边距
  int headerPaddingLeft;

  /// 头部右侧内边距
  int headerPaddingRight;

  /// 头部顶部内边距
  int headerPaddingTop;

  /// 脚部底部内边距
  int footerPaddingBottom;

  /// 脚部左侧内边距
  int footerPaddingLeft;

  /// 脚部右侧内边距
  int footerPaddingRight;

  /// 脚部顶部内边距
  int footerPaddingTop;

  /// 是否显示头部线
  bool showHeaderLine;

  /// 是否显示脚部线
  bool showFooterLine;

  /// 头部左侧提示类型
  int tipHeaderLeft;

  /// 头部中间提示类型
  int tipHeaderMiddle;

  /// 头部右侧提示类型
  int tipHeaderRight;

  /// 脚部左侧提示类型
  int tipFooterLeft;

  /// 脚部中间提示类型
  int tipFooterMiddle;

  /// 脚部右侧提示类型
  int tipFooterRight;

  /// 提示颜色
  int tipColor;

  /// 页眉页脚提示字号（对应上游 Config.tipTextSize = 12）
  int tipTextSize;

  // ===== 页眉页脚自定义模板（对应上游 Config.tip*Template）=====
  //
  // null = 按上面的类型渲染（时间/电量/章节名…）；
  // 非空 = 用模板文本，支持 {time} / {battery} / {chapterTitle} 等占位符。

  /// 头部左侧自定义模板
  String? tipHeaderLeftTemplate;

  /// 头部中间自定义模板
  String? tipHeaderMiddleTemplate;

  /// 头部右侧自定义模板
  String? tipHeaderRightTemplate;

  /// 脚部左侧自定义模板
  String? tipFooterLeftTemplate;

  /// 脚部中间自定义模板
  String? tipFooterMiddleTemplate;

  /// 脚部右侧自定义模板
  String? tipFooterRightTemplate;

  /// 分隔线颜色
  int tipDividerColor;

  /// 头部显示模式
  int headerMode;

  /// 脚部显示模式
  int footerMode;

  /// 默认构造函数
  Config({
    this.name = '',
    this.bgStr = '#EEEEEE',
    this.bgStrNight = '#000000',
    this.bgStrEInk = '#FFFFFF',
    this.bgAlpha = 100,
    this.bgType = 0,
    this.bgTypeNight = 0,
    this.bgTypeEInk = 0,
    this.darkStatusIcon = true,
    this.darkStatusIconNight = false,
    this.darkStatusIconEInk = true,
    this.textColor = '#3E3D3B',
    this.textColorNight = '#ADADAD',
    this.textColorEInk = '#000000',
    this.textAccentColor = '#E53935',
    this.textAccentColorNight = '#FE4D55',
    this.textAccentColorEInk = '#000000',
    this.pageAnim = 0,
    this.pageAnimEInk = 4,
    this.textFont = '',
    this.titleFont = '',
    this.textBold = 0,
    this.titleBold = -1,
    this.titleLineSpacingExtra = 0,
    this.textSize = 20,
    this.letterSpacing = 0.1,
    this.lineSpacingExtra = 12,
    this.paragraphSpacing = 2,
    this.titleMode = 0,
    this.titleColor = 0,
    this.titleNumberSize = 0,
    this.titleNumberColor = 0,
    this.titleNumberSpacing = 0,
    this.reviewIconColor = 0,
    this.reviewIconSvg = '',
    this.reviewIconSvgTemplates = const [],
    this.reviewIconScale = 100,
    this.tipHeaderLeftTemplate,
    this.tipHeaderMiddleTemplate,
    this.tipHeaderRightTemplate,
    this.tipFooterLeftTemplate,
    this.tipFooterMiddleTemplate,
    this.tipFooterRightTemplate,
    this.paddingTopBottomLinked = false,
    this.splitChapterTitle = false,
    this.titleSize = 0,
    this.titleTopSpacing = 0,
    this.titleBottomSpacing = 0,
    this.paragraphIndent = '\u3000\u3000',
    this.underline = false,
    this.underlineDashed = false,
    this.underlineMode = 0,
    this.underlineColor = 0,
    this.underlineColorSet = false,
    this.underlineWidth = 1,
    this.underlineDistance = 4,
    this.underlineBodyEnabled = true,
    this.underlineTitleEnabled = true,
    this.underlineConfigVersion = 0,
    this.paddingBottom = 6,
    this.paddingLeft = 16,
    this.paddingRight = 16,
    this.paddingTop = 6,
    this.headerPaddingBottom = 0,
    this.headerPaddingLeft = 16,
    this.headerPaddingRight = 16,
    this.headerPaddingTop = 0,
    this.footerPaddingBottom = 6,
    this.footerPaddingLeft = 16,
    this.footerPaddingRight = 16,
    this.footerPaddingTop = 6,
    this.showHeaderLine = false,
    this.showFooterLine = true,
    this.tipHeaderLeft = 2, // ReadTipConfig.time
    this.tipHeaderMiddle = 0, // ReadTipConfig.none
    this.tipHeaderRight = 3, // ReadTipConfig.battery
    this.tipFooterLeft = 1, // ReadTipConfig.chapterTitle
    this.tipFooterMiddle = 0, // ReadTipConfig.none
    this.tipFooterRight = 6, // ReadTipConfig.pageAndTotal
    this.tipColor = 0,
    this.tipTextSize = 12,
    this.tipDividerColor = -1,
    this.headerMode = 0,
    this.footerMode = 0,
  });

  /// 从 JSON 创建实例
  factory Config.fromJson(Map<String, dynamic> json) {
    final config = Config(
      name: json['name'] as String? ?? '',
      bgStr: json['bgStr'] as String? ?? '#EEEEEE',
      bgStrNight: json['bgStrNight'] as String? ?? '#000000',
      bgStrEInk: json['bgStrEInk'] as String? ?? '#FFFFFF',
      bgAlpha: json['bgAlpha'] as int? ?? 100,
      bgType: json['bgType'] as int? ?? 0,
      bgTypeNight: json['bgTypeNight'] as int? ?? 0,
      bgTypeEInk: json['bgTypeEInk'] as int? ?? 0,
      darkStatusIcon: json['darkStatusIcon'] as bool? ?? true,
      darkStatusIconNight: json['darkStatusIconNight'] as bool? ?? false,
      darkStatusIconEInk: json['darkStatusIconEInk'] as bool? ?? true,
      textColor: json['textColor'] as String? ?? '#3E3D3B',
      textColorNight: json['textColorNight'] as String? ?? '#ADADAD',
      textColorEInk: json['textColorEInk'] as String? ?? '#000000',
      textAccentColor: json['textAccentColor'] as String? ?? '#E53935',
      textAccentColorNight:
          json['textAccentColorNight'] as String? ?? '#FE4D55',
      textAccentColorEInk: json['textAccentColorEInk'] as String? ?? '#000000',
      pageAnim: json['pageAnim'] as int? ?? 0,
      pageAnimEInk: json['pageAnimEInk'] as int? ?? 4,
      textFont: json['textFont'] as String? ?? '',
      titleFont: json['titleFont'] as String? ?? '',
      textBold: json['textBold'] as int? ?? 0,
      // -1 = 跟随正文（与原项目 titleBold 默认值一致）
      titleBold: json['titleBold'] as int? ?? -1,
      titleLineSpacingExtra: json['titleLineSpacingExtra'] as int? ?? 0,
      textSize: json['textSize'] as int? ?? 20,
      letterSpacing: (json['letterSpacing'] as num?)?.toDouble() ?? 0.1,
      lineSpacingExtra: json['lineSpacingExtra'] as int? ?? 12,
      paragraphSpacing: json['paragraphSpacing'] as int? ?? 2,
      titleMode: json['titleMode'] as int? ?? 0,
      titleColor: json['titleColor'] as int? ?? 0,
      titleNumberSize: json['titleNumberSize'] as int? ?? 0,
      titleNumberColor: json['titleNumberColor'] as int? ?? 0,
      titleNumberSpacing: json['titleNumberSpacing'] as int? ?? 0,
      reviewIconColor: json['reviewIconColor'] as int? ?? 0,
      reviewIconSvg: json['reviewIconSvg'] as String? ?? '',
      reviewIconSvgTemplates:
          (json['reviewIconSvgTemplates'] as List<dynamic>? ?? const [])
              .map(
                (e) => ReviewIconSvgTemplate.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList(),
      reviewIconScale: json['reviewIconScale'] as int? ?? 100,
      tipHeaderLeftTemplate: json['tipHeaderLeftTemplate'] as String?,
      tipHeaderMiddleTemplate: json['tipHeaderMiddleTemplate'] as String?,
      tipHeaderRightTemplate: json['tipHeaderRightTemplate'] as String?,
      tipFooterLeftTemplate: json['tipFooterLeftTemplate'] as String?,
      tipFooterMiddleTemplate: json['tipFooterMiddleTemplate'] as String?,
      tipFooterRightTemplate: json['tipFooterRightTemplate'] as String?,
      paddingTopBottomLinked: json['paddingTopBottomLinked'] as bool? ?? false,
      splitChapterTitle: json['splitChapterTitle'] as bool? ?? false,
      titleSize: json['titleSize'] as int? ?? 0,
      titleTopSpacing: json['titleTopSpacing'] as int? ?? 0,
      titleBottomSpacing: json['titleBottomSpacing'] as int? ?? 0,
      paragraphIndent: json['paragraphIndent'] as String? ?? '\u3000\u3000',
      underline: json['underline'] as bool? ?? false,
      underlineDashed: json['underlineDashed'] as bool? ?? false,
      underlineMode: json['underlineMode'] as int? ?? 0,
      underlineColor: json['underlineColor'] as int? ?? 0,
      underlineColorSet: json['underlineColorSet'] as bool? ?? false,
      underlineWidth: (json['underlineWidth'] as num?)?.toDouble() ?? 1,
      underlineDistance: (json['underlineDistance'] as num?)?.toDouble() ?? 4,
      underlineBodyEnabled: json['underlineBodyEnabled'] as bool? ?? true,
      underlineTitleEnabled: json['underlineTitleEnabled'] as bool? ?? true,
      underlineConfigVersion: json['underlineConfigVersion'] as int? ?? 0,
      paddingBottom: json['paddingBottom'] as int? ?? 6,
      paddingLeft: json['paddingLeft'] as int? ?? 16,
      paddingRight: json['paddingRight'] as int? ?? 16,
      paddingTop: json['paddingTop'] as int? ?? 6,
      headerPaddingBottom: json['headerPaddingBottom'] as int? ?? 0,
      headerPaddingLeft: json['headerPaddingLeft'] as int? ?? 16,
      headerPaddingRight: json['headerPaddingRight'] as int? ?? 16,
      headerPaddingTop: json['headerPaddingTop'] as int? ?? 0,
      footerPaddingBottom: json['footerPaddingBottom'] as int? ?? 6,
      footerPaddingLeft: json['footerPaddingLeft'] as int? ?? 16,
      footerPaddingRight: json['footerPaddingRight'] as int? ?? 16,
      footerPaddingTop: json['footerPaddingTop'] as int? ?? 6,
      showHeaderLine: json['showHeaderLine'] as bool? ?? false,
      showFooterLine: json['showFooterLine'] as bool? ?? true,
      tipHeaderLeft: json['tipHeaderLeft'] as int? ?? 2,
      tipHeaderMiddle: json['tipHeaderMiddle'] as int? ?? 0,
      tipHeaderRight: json['tipHeaderRight'] as int? ?? 3,
      tipFooterLeft: json['tipFooterLeft'] as int? ?? 1,
      tipFooterMiddle: json['tipFooterMiddle'] as int? ?? 0,
      tipFooterRight: json['tipFooterRight'] as int? ?? 6,
      tipColor: json['tipColor'] as int? ?? 0,
      tipTextSize: json['tipTextSize'] as int? ?? 12,
      tipDividerColor: json['tipDividerColor'] as int? ?? -1,
      headerMode: json['headerMode'] as int? ?? 0,
      footerMode: json['footerMode'] as int? ?? 0,
    );
    config.migrateLegacyUnderline();
    return config;
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'bgStr': bgStr,
      'bgStrNight': bgStrNight,
      'bgStrEInk': bgStrEInk,
      'bgAlpha': bgAlpha,
      'bgType': bgType,
      'bgTypeNight': bgTypeNight,
      'bgTypeEInk': bgTypeEInk,
      'darkStatusIcon': darkStatusIcon,
      'darkStatusIconNight': darkStatusIconNight,
      'darkStatusIconEInk': darkStatusIconEInk,
      'textColor': textColor,
      'textColorNight': textColorNight,
      'textColorEInk': textColorEInk,
      'textAccentColor': textAccentColor,
      'textAccentColorNight': textAccentColorNight,
      'textAccentColorEInk': textAccentColorEInk,
      'pageAnim': pageAnim,
      'pageAnimEInk': pageAnimEInk,
      'textFont': textFont,
      'titleFont': titleFont,
      'textBold': textBold,
      'titleBold': titleBold,
      'titleLineSpacingExtra': titleLineSpacingExtra,
      'textSize': textSize,
      'letterSpacing': letterSpacing,
      'lineSpacingExtra': lineSpacingExtra,
      'paragraphSpacing': paragraphSpacing,
      'titleMode': titleMode,
      'titleColor': titleColor,
      'titleNumberSize': titleNumberSize,
      'titleNumberColor': titleNumberColor,
      'titleNumberSpacing': titleNumberSpacing,
      'reviewIconColor': reviewIconColor,
      'reviewIconSvg': reviewIconSvg,
      'reviewIconSvgTemplates': reviewIconSvgTemplates
          .map((t) => t.toJson())
          .toList(),
      'reviewIconScale': reviewIconScale,
      'tipHeaderLeftTemplate': tipHeaderLeftTemplate,
      'tipHeaderMiddleTemplate': tipHeaderMiddleTemplate,
      'tipHeaderRightTemplate': tipHeaderRightTemplate,
      'tipFooterLeftTemplate': tipFooterLeftTemplate,
      'tipFooterMiddleTemplate': tipFooterMiddleTemplate,
      'tipFooterRightTemplate': tipFooterRightTemplate,
      'paddingTopBottomLinked': paddingTopBottomLinked,
      'splitChapterTitle': splitChapterTitle,
      'titleSize': titleSize,
      'titleTopSpacing': titleTopSpacing,
      'titleBottomSpacing': titleBottomSpacing,
      'paragraphIndent': paragraphIndent,
      'underline': underline,
      'underlineDashed': underlineDashed,
      'underlineMode': underlineMode,
      'underlineColor': underlineColor,
      'underlineColorSet': underlineColorSet,
      'underlineWidth': underlineWidth,
      'underlineDistance': underlineDistance,
      'underlineBodyEnabled': underlineBodyEnabled,
      'underlineTitleEnabled': underlineTitleEnabled,
      'underlineConfigVersion': underlineConfigVersion,
      'paddingBottom': paddingBottom,
      'paddingLeft': paddingLeft,
      'paddingRight': paddingRight,
      'paddingTop': paddingTop,
      'headerPaddingBottom': headerPaddingBottom,
      'headerPaddingLeft': headerPaddingLeft,
      'headerPaddingRight': headerPaddingRight,
      'headerPaddingTop': headerPaddingTop,
      'footerPaddingBottom': footerPaddingBottom,
      'footerPaddingLeft': footerPaddingLeft,
      'footerPaddingRight': footerPaddingRight,
      'footerPaddingTop': footerPaddingTop,
      'showHeaderLine': showHeaderLine,
      'showFooterLine': showFooterLine,
      'tipHeaderLeft': tipHeaderLeft,
      'tipHeaderMiddle': tipHeaderMiddle,
      'tipHeaderRight': tipHeaderRight,
      'tipFooterLeft': tipFooterLeft,
      'tipFooterMiddle': tipFooterMiddle,
      'tipFooterRight': tipFooterRight,
      'tipColor': tipColor,
      'tipTextSize': tipTextSize,
      'tipDividerColor': tipDividerColor,
      'headerMode': headerMode,
      'footerMode': footerMode,
    };
  }

  /// 复制配置
  Config copyWith({
    String? name,
    String? bgStr,
    String? bgStrNight,
    String? bgStrEInk,
    int? bgAlpha,
    int? bgType,
    int? bgTypeNight,
    int? bgTypeEInk,
    bool? darkStatusIcon,
    bool? darkStatusIconNight,
    bool? darkStatusIconEInk,
    String? textColor,
    String? textColorNight,
    String? textColorEInk,
    String? textAccentColor,
    String? textAccentColorNight,
    String? textAccentColorEInk,
    int? pageAnim,
    int? pageAnimEInk,
    String? textFont,
    int? textBold,
    int? titleBold,
    int? titleLineSpacingExtra,
    int? textSize,
    double? letterSpacing,
    int? lineSpacingExtra,
    int? paragraphSpacing,
    int? titleMode,
    int? titleColor,
    int? titleNumberSize,
    int? titleNumberColor,
    int? titleNumberSpacing,
    int? reviewIconColor,
    String? reviewIconSvg,
    List<ReviewIconSvgTemplate>? reviewIconSvgTemplates,
    int? reviewIconScale,
    String? tipHeaderLeftTemplate,
    String? tipHeaderMiddleTemplate,
    String? tipHeaderRightTemplate,
    String? tipFooterLeftTemplate,
    String? tipFooterMiddleTemplate,
    String? tipFooterRightTemplate,
    bool? paddingTopBottomLinked,
    bool? splitChapterTitle,
    int? titleSize,
    int? titleTopSpacing,
    int? titleBottomSpacing,
    String? paragraphIndent,
    bool? underline,
    bool? underlineDashed,
    int? underlineMode,
    int? underlineColor,
    bool? underlineColorSet,
    double? underlineWidth,
    double? underlineDistance,
    bool? underlineBodyEnabled,
    bool? underlineTitleEnabled,
    int? underlineConfigVersion,
    int? paddingBottom,
    int? paddingLeft,
    int? paddingRight,
    int? paddingTop,
    int? headerPaddingBottom,
    int? headerPaddingLeft,
    int? headerPaddingRight,
    int? headerPaddingTop,
    int? footerPaddingBottom,
    int? footerPaddingLeft,
    int? footerPaddingRight,
    int? footerPaddingTop,
    bool? showHeaderLine,
    bool? showFooterLine,
    int? tipHeaderLeft,
    int? tipHeaderMiddle,
    int? tipHeaderRight,
    int? tipFooterLeft,
    int? tipFooterMiddle,
    int? tipFooterRight,
    int? tipColor,
    int? tipTextSize,
    int? tipDividerColor,
    int? headerMode,
    int? footerMode,
  }) {
    return Config(
      name: name ?? this.name,
      bgStr: bgStr ?? this.bgStr,
      bgStrNight: bgStrNight ?? this.bgStrNight,
      bgStrEInk: bgStrEInk ?? this.bgStrEInk,
      bgAlpha: bgAlpha ?? this.bgAlpha,
      bgType: bgType ?? this.bgType,
      bgTypeNight: bgTypeNight ?? this.bgTypeNight,
      bgTypeEInk: bgTypeEInk ?? this.bgTypeEInk,
      darkStatusIcon: darkStatusIcon ?? this.darkStatusIcon,
      darkStatusIconNight: darkStatusIconNight ?? this.darkStatusIconNight,
      darkStatusIconEInk: darkStatusIconEInk ?? this.darkStatusIconEInk,
      textColor: textColor ?? this.textColor,
      textColorNight: textColorNight ?? this.textColorNight,
      textColorEInk: textColorEInk ?? this.textColorEInk,
      textAccentColor: textAccentColor ?? this.textAccentColor,
      textAccentColorNight:
          textAccentColorNight ?? this.textAccentColorNight,
      textAccentColorEInk: textAccentColorEInk ?? this.textAccentColorEInk,
      pageAnim: pageAnim ?? this.pageAnim,
      pageAnimEInk: pageAnimEInk ?? this.pageAnimEInk,
      textFont: textFont ?? this.textFont,
      textBold: textBold ?? this.textBold,
      titleBold: titleBold ?? this.titleBold,
      titleLineSpacingExtra: titleLineSpacingExtra ?? this.titleLineSpacingExtra,
      textSize: textSize ?? this.textSize,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      lineSpacingExtra: lineSpacingExtra ?? this.lineSpacingExtra,
      paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
      titleMode: titleMode ?? this.titleMode,
      titleColor: titleColor ?? this.titleColor,
      titleNumberSize: titleNumberSize ?? this.titleNumberSize,
      titleNumberColor: titleNumberColor ?? this.titleNumberColor,
      titleNumberSpacing: titleNumberSpacing ?? this.titleNumberSpacing,
      reviewIconColor: reviewIconColor ?? this.reviewIconColor,
      reviewIconSvg: reviewIconSvg ?? this.reviewIconSvg,
      reviewIconSvgTemplates:
          reviewIconSvgTemplates ?? this.reviewIconSvgTemplates,
      reviewIconScale: reviewIconScale ?? this.reviewIconScale,
      tipHeaderLeftTemplate:
          tipHeaderLeftTemplate ?? this.tipHeaderLeftTemplate,
      tipHeaderMiddleTemplate:
          tipHeaderMiddleTemplate ?? this.tipHeaderMiddleTemplate,
      tipHeaderRightTemplate:
          tipHeaderRightTemplate ?? this.tipHeaderRightTemplate,
      tipFooterLeftTemplate:
          tipFooterLeftTemplate ?? this.tipFooterLeftTemplate,
      tipFooterMiddleTemplate:
          tipFooterMiddleTemplate ?? this.tipFooterMiddleTemplate,
      tipFooterRightTemplate:
          tipFooterRightTemplate ?? this.tipFooterRightTemplate,
      paddingTopBottomLinked:
          paddingTopBottomLinked ?? this.paddingTopBottomLinked,
      splitChapterTitle: splitChapterTitle ?? this.splitChapterTitle,
      titleSize: titleSize ?? this.titleSize,
      titleTopSpacing: titleTopSpacing ?? this.titleTopSpacing,
      titleBottomSpacing: titleBottomSpacing ?? this.titleBottomSpacing,
      paragraphIndent: paragraphIndent ?? this.paragraphIndent,
      underline: underline ?? this.underline,
      underlineDashed: underlineDashed ?? this.underlineDashed,
      underlineMode: underlineMode ?? this.underlineMode,
      underlineColor: underlineColor ?? this.underlineColor,
      underlineColorSet: underlineColorSet ?? this.underlineColorSet,
      underlineWidth: underlineWidth ?? this.underlineWidth,
      underlineDistance: underlineDistance ?? this.underlineDistance,
      underlineBodyEnabled: underlineBodyEnabled ?? this.underlineBodyEnabled,
      underlineTitleEnabled:
          underlineTitleEnabled ?? this.underlineTitleEnabled,
      underlineConfigVersion:
          underlineConfigVersion ?? this.underlineConfigVersion,
      paddingBottom: paddingBottom ?? this.paddingBottom,
      paddingLeft: paddingLeft ?? this.paddingLeft,
      paddingRight: paddingRight ?? this.paddingRight,
      paddingTop: paddingTop ?? this.paddingTop,
      headerPaddingBottom: headerPaddingBottom ?? this.headerPaddingBottom,
      headerPaddingLeft: headerPaddingLeft ?? this.headerPaddingLeft,
      headerPaddingRight: headerPaddingRight ?? this.headerPaddingRight,
      headerPaddingTop: headerPaddingTop ?? this.headerPaddingTop,
      footerPaddingBottom: footerPaddingBottom ?? this.footerPaddingBottom,
      footerPaddingLeft: footerPaddingLeft ?? this.footerPaddingLeft,
      footerPaddingRight: footerPaddingRight ?? this.footerPaddingRight,
      footerPaddingTop: footerPaddingTop ?? this.footerPaddingTop,
      showHeaderLine: showHeaderLine ?? this.showHeaderLine,
      showFooterLine: showFooterLine ?? this.showFooterLine,
      tipHeaderLeft: tipHeaderLeft ?? this.tipHeaderLeft,
      tipHeaderMiddle: tipHeaderMiddle ?? this.tipHeaderMiddle,
      tipHeaderRight: tipHeaderRight ?? this.tipHeaderRight,
      tipFooterLeft: tipFooterLeft ?? this.tipFooterLeft,
      tipFooterMiddle: tipFooterMiddle ?? this.tipFooterMiddle,
      tipFooterRight: tipFooterRight ?? this.tipFooterRight,
      tipColor: tipColor ?? this.tipColor,
      tipTextSize: tipTextSize ?? this.tipTextSize,
      tipDividerColor: tipDividerColor ?? this.tipDividerColor,
      headerMode: headerMode ?? this.headerMode,
      footerMode: footerMode ?? this.footerMode,
    );
  }

  /// 获取当前背景字符串（对应原项目 Config.curBgStr Line 684-690）
  ///
  /// 根据当前主题（EInk/夜间/白天）返回对应的背景字符串
  String curBgStr() {
    if (AppConfig.instance.isEInkMode) {
      return bgStrEInk;
    } else if (AppConfig.instance.isNightTheme) {
      return bgStrNight;
    } else {
      return bgStr;
    }
  }

  /// 获取当前背景类型（对应原项目 Config.curBgType Line 692-698）
  ///
  /// 根据当前主题（EInk/夜间/白天）返回对应的背景类型
  int curBgType() {
    if (AppConfig.instance.isEInkMode) {
      return bgTypeEInk;
    } else if (AppConfig.instance.isNightTheme) {
      return bgTypeNight;
    } else {
      return bgType;
    }
  }

  /// 获取当前主题的状态栏图标是否暗色（对应原项目 Config.curStatusIconDark Line 643-649）
  bool curStatusIconDark() {
    if (AppConfig.instance.isEInkMode) {
      return darkStatusIconEInk;
    } else if (AppConfig.instance.isNightTheme) {
      return darkStatusIconNight;
    } else {
      return darkStatusIcon;
    }
  }

  /// 设置当前主题的状态栏图标是否暗色（对应原项目 Config.setCurStatusIconDark Line 635-641）
  ///
  /// [isDark] 是否暗色
  void setCurStatusIconDark(bool isDark) {
    if (AppConfig.instance.isEInkMode) {
      darkStatusIconEInk = isDark;
    } else if (AppConfig.instance.isNightTheme) {
      darkStatusIconNight = isDark;
    } else {
      darkStatusIcon = isDark;
    }
  }

  /// 设置当前主题的背景（对应原项目 Config.setCurBg Line 665-681）
  ///
  /// [type] 背景类型 (0:颜色, 1:assets图片, 2:其它图片)
  /// [bg] 背景字符串（颜色值或图片路径）
  void setCurBg(int type, String bg) {
    if (AppConfig.instance.isEInkMode) {
      bgTypeEInk = type;
      bgStrEInk = bg;
    } else if (AppConfig.instance.isNightTheme) {
      bgTypeNight = type;
      bgStrNight = bg;
    } else {
      bgType = type;
      bgStr = bg;
    }
  }

  /// 获取当前翻页动画类型（对应原项目 Config.curPageAnim Line 658-666）
  int curPageAnim() {
    if (AppConfig.instance.isEInkMode) {
      return pageAnimEInk;
    } else {
      return pageAnim;
    }
  }

  /// 设置当前翻页动画类型（对应原项目 Config.setCurPageAnim Line 651-656）
  void setCurPageAnim(int anim) {
    if (AppConfig.instance.isEInkMode) {
      pageAnimEInk = anim;
    } else {
      pageAnim = anim;
    }
  }

  // ==================== 颜色值延迟缓存（对应原项目 Config.initColorInt Line 598-603）====================

  /// EInk 文字颜色 int 缓存
  int _textColorIntEInk = -1;

  /// 夜间文字颜色 int 缓存
  int _textColorIntNight = -1;

  /// 白天文字颜色 int 缓存
  int _textColorInt = -1;
  int _accentColorIntEInk = -1;
  int _accentColorIntNight = -1;
  int _accentColorInt = -1;

  /// 是否已初始化颜色缓存
  bool _initColorInt = false;

  /// 初始化颜色 int 缓存（对应原项目 Config.initColorInt Line 598-603）
  ///
  /// 延迟初始化，避免每次调用 curTextColor() 都重新解析字符串
  void _initColorIntCache() {
    _textColorIntEInk = _parseColor(textColorEInk);
    _textColorIntNight = _parseColor(textColorNight);
    _textColorInt = _parseColor(textColor);
    _accentColorIntEInk = _parseColor(textAccentColorEInk);
    _accentColorIntNight = _parseColor(textAccentColorNight);
    _accentColorInt = _parseColor(textAccentColor);
    _initColorInt = true;
  }

  /// 获取当前文字颜色（带缓存，对应原项目 Config.curTextColor Line 624-633）
  ///
  /// 使用延迟缓存机制，首次调用时解析颜色字符串并缓存 int 值，
  /// 后续调用直接返回缓存值，避免重复解析
  int curTextColor() {
    if (!_initColorInt) {
      _initColorIntCache();
    }
    if (AppConfig.instance.isEInkMode) {
      return _textColorIntEInk;
    } else if (AppConfig.instance.isNightTheme) {
      return _textColorIntNight;
    } else {
      return _textColorInt;
    }
  }

  /// 当前强调文字颜色（朗读中/搜索结果高亮，对应上游 curTextAccentColor）
  int curTextAccentColor() {
    if (!_initColorInt) {
      _initColorIntCache();
    }
    if (AppConfig.instance.isEInkMode) {
      return _accentColorIntEInk;
    } else if (AppConfig.instance.isNightTheme) {
      return _accentColorIntNight;
    } else {
      return _accentColorInt;
    }
  }

  /// 设置当前主题的强调文字颜色（对应上游 setCurTextAccentColor）
  void setCurTextAccentColor(int color) {
    final hexColor = _colorToHex(color);
    if (AppConfig.instance.isEInkMode) {
      textAccentColorEInk = hexColor;
      _accentColorIntEInk = color;
    } else if (AppConfig.instance.isNightTheme) {
      textAccentColorNight = hexColor;
      _accentColorIntNight = color;
    } else {
      textAccentColor = hexColor;
      _accentColorInt = color;
    }
  }

  /// 重新解析文字颜色缓存
  ///
  /// [curTextColor] 带延迟缓存，外部直接改 `textColor*` 字符串后必须调用本
  /// 方法，否则仍返回旧值。恢复预设只改背景不改文字颜色就是漏了这一步。
  void resetColorCache() {
    _initColorInt = false;
    _initColorIntCache();
  }

  /// 设置当前主题的文字颜色（对应原项目 Config.setCurTextColor Line 615-622）
  ///
  /// [color] 颜色值（int）
  void setCurTextColor(int color) {
    final hexColor = _colorToHex(color);
    if (AppConfig.instance.isEInkMode) {
      textColorEInk = hexColor;
      _textColorIntEInk = color;
    } else if (AppConfig.instance.isNightTheme) {
      textColorNight = hexColor;
      _textColorIntNight = color;
    } else {
      textColor = hexColor;
      _textColorInt = color;
    }
  }

  // ==================== 背景相关方法 ====================

  /// 获取当前背景 Drawable 信息（对应原项目 Config.curBgDrawable Line 700-730）
  ///
  /// Flutter 中没有 Android Drawable，返回 [BgDrawableInfo] 包含背景类型和颜色/路径信息
  ///
  /// - bgType == 0: 纯色背景，[BgDrawableInfo.color] 有值
  /// - bgType == 1: Assets 图片背景，[BgDrawableInfo.assetPath] 有值
  /// - bgType == 2: 文件图片背景，[BgDrawableInfo.imagePath] 有值
  /// - bgType == 3: 网络图片背景，[BgDrawableInfo.networkUrl] 有值
  BgDrawableInfo curBgDrawable() {
    final bgType = curBgType();
    final bgStr = curBgStr();

    try {
      switch (bgType) {
        case 0:
          // 纯色背景（对应原项目 Line 708: ColorDrawable(Color.parseColor(curBgStr()))）
          return BgDrawableInfo(color: _parseColor(bgStr));
        case 1:
          // Assets 图片背景（对应原项目 Line 709-712）
          // 原项目: val path = "bg" + File.separator + curBgStr()
          final assetPath = 'bg/$bgStr';
          return BgDrawableInfo(assetPath: assetPath);
        case 2:
          // 文件图片背景（对应原项目 Line 714-722）
          // 原项目: 如果 bgStr 包含路径分隔符则直接使用，否则拼接 externalFiles/bg/
          final imagePath = ReadBookConfig.resolveBgFilePath(bgStr);
          // 图片丢了（被删/迁移丢失）就退回纯色底，
          // 否则阅读页会变成「只有一张加载不出来的图 + 主色底」，
          // 用户看到的就是「换了主题背景没变化」
          if (!File(imagePath).existsSync()) {
            return const BgDrawableInfo(color: ReadBookConfig.defaultBgColor);
          }
          return BgDrawableInfo(imagePath: imagePath);
        case 3:
          // 网络图片背景（对应原项目 bgType == 3）
          // Flutter 使用 NetworkImage 自动处理下载和缓存
          return BgDrawableInfo(networkUrl: bgStr);
        default:
          // 未知类型，回退为文件图片背景处理
          String imagePath = bgStr;
          if (!bgStr.contains('/') && !bgStr.contains('\\')) {
            final bgDir = ReadBookConfig.bgDirPath;
            if (bgDir.isNotEmpty) {
              imagePath = path.join(bgDir, bgStr);
            }
          }
          return BgDrawableInfo(imagePath: imagePath);
      }
    } catch (_) {
      // 解析失败，返回默认背景色（对应原项目 Line 729: 返回默认背景）
      return const BgDrawableInfo(color: 0xFFEEEEEE);
    }
  }

  /// 获取指定背景类型的文件路径（对应原项目 Config.getBgPath Line 732-754）
  ///
  /// 用于清理未使用的背景图文件
  ///
  /// [bgIndex] 背景索引 (0:白天, 1:夜间, 2:EInk)
  ///
  /// 返回: 如果 bgType == 2 则返回文件路径，否则返回 null
  String? getBgPath(int bgIndex) {
    final bgTypeValue = switch (bgIndex) {
      0 => bgType,
      1 => bgTypeNight,
      2 => bgTypeEInk,
      _ => throw ArgumentError('unknown bgIndex: $bgIndex'),
    };

    if (bgTypeValue != 2) {
      return null;
    }

    final bgStrValue = switch (bgIndex) {
      0 => bgStr,
      1 => bgStrNight,
      2 => bgStrEInk,
      _ => throw ArgumentError('unknown bgIndex: $bgIndex'),
    };

    // 对应原项目: 如果 bgStr 包含路径分隔符则直接使用，否则拼接 externalFiles/bg/
    if (bgStrValue.contains('/') || bgStrValue.contains('\\')) {
      return bgStrValue;
    }
    // 对应原项目: FileUtils.getPath(appCtx.externalFiles, "bg", bgStr)
    final bgDir = ReadBookConfig.bgDirPath;
    if (bgDir.isNotEmpty) {
      return path.join(bgDir, bgStrValue);
    }
    return bgStrValue;
  }

  /// 解析颜色字符串为 int 值
  static int _parseColor(String colorStr) {
    try {
      final hex = colorStr.startsWith('#') ? colorStr.substring(1) : colorStr;
      if (hex.length == 6) {
        return 0xFF000000 | int.parse(hex, radix: 16);
      }
      return int.parse(hex, radix: 16);
    } catch (e) {
      return 0xFF000000;
    }
  }

  /// 将颜色 int 值转换为十六进制字符串（对应原项目的 color.hexString）
  static String _colorToHex(int color) {
    // 取低 24 位（RGB 部分）转为十六进制
    final rgb = color & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0')}';
  }

  /// 把旧的两个布尔（underline / underlineDashed）迁移到 underlineMode
  ///
  /// 对应上游 `migrateLegacyUnderline`：老配置里下划线只有「有/无 + 是否虚线」，
  /// 新体系拆成 7 种线型。若 underlineMode 还是 0 而 underline 为 true，
  /// 按 dashed 还原成实线(1)或虚线(2)，避免升级后划线样式丢失。
  void migrateLegacyUnderline() {
    // 迁移过就不动（避免每次启动把用户后来的选择改掉）
    if (underlineConfigVersion >= 1) return;

    if (underline && underlineMode == 0) {
      underlineMode = underlineDashed ? 2 : 1;
    }
    // 回写旧字段，保证仍读旧字段的代码看到一致状态
    underline = underlineMode != 0;
    underlineDashed = underlineMode == 2 || underlineMode == 6;
    underlineConfigVersion = 1;
  }

  @override
  String toString() {
    return 'Config{name: $name, textSize: $textSize, textColor: $textColor}';
  }
}

/// 背景 Drawable 信息（对应原项目 Android Drawable）
///
/// Flutter 中没有 Android Drawable 概念，使用此数据类封装背景信息：
/// - [color] 有值时表示纯色背景
/// - [assetPath] 有值时表示 Assets 图片背景
/// - [imagePath] 有值时表示文件图片背景
/// - [networkUrl] 有值时表示网络图片背景
class BgDrawableInfo {
  /// 纯色背景颜色值（对应原项目 ColorDrawable）
  final int? color;

  /// Assets 图片路径（对应原项目 bgType == 1 的 assets 图片）
  final String? assetPath;

  /// 文件图片路径（对应原项目 bgType == 2 的文件图片）
  final String? imagePath;

  /// 网络图片 URL（对应原项目 bgType == 3 的网络图片）
  final String? networkUrl;

  const BgDrawableInfo({this.color, this.assetPath, this.imagePath, this.networkUrl});

  /// 是否为 Assets 图片背景
  bool get isAsset => assetPath != null;

  /// 是否为文件图片背景
  bool get isImage => imagePath != null;

  /// 是否为网络图片背景
  bool get isNetwork => networkUrl != null;
}
