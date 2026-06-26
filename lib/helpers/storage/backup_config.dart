/// 备份配置
///
/// 对应原项目: io.legado.app.help.storage.BackupConfig
///
/// 配置哪些数据需要备份，支持忽略特定配置项
library;

import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../../constants/prefer_key.dart';
import '../../utils/app_i18n.dart';

/// 备份配置类
class BackupConfig {
  /// 配置文件路径
  static String? _ignoreConfigPath;

  /// 忽略配置映射表
  static final Map<String, bool> ignoreConfig = {};

  /// 配置键常量
  ///
  /// 对应原项目 BackupConfig.kt Line 23-26:
  ///   private const val readConfigKey = "readConfig"
  ///   private const val themeConfigKey = "themeConfig"
  ///   private const val coverConfigKey = "coverConfig"
  ///   private const val localBookKey = "localBook"
  static const String readConfigKey = 'readConfig';
  static const String themeConfigKey = 'themeConfig';
  static const String coverConfigKey = 'coverConfig';
  static const String localBookKey = 'localBook';

  /// 配置忽略键列表
  ///
  /// 对应原项目 BackupConfig.kt Line 28-38: 使用 PreferKey 常量而非字面量
  static const List<String> ignoreKeys = [
    readConfigKey,
    PreferKey.themeMode,
    themeConfigKey,
    coverConfigKey,
    PreferKey.bookshelfLayout,
    PreferKey.showRss,
    PreferKey.threadCount,
    localBookKey,
  ];

  /// 配置忽略标题列表
  ///
  /// 对应原项目 BackupConfig.kt Line 41-50: appCtx.getString(R.string.xxx)
  /// 使用 AppI18n 全局访问器获取当前语言翻译（对齐原项目 appCtx.getString）
  static List<String> get ignoreTitle => [
        AppI18n.t('read_config'),
        AppI18n.t('theme_mode'),
        AppI18n.t('theme_config'),
        AppI18n.t('cover_config'),
        AppI18n.t('bookshelf_layout'),
        AppI18n.t('show_rss'),
        AppI18n.t('thread_count'),
        AppI18n.t('local_book'),
      ];

  /// 自动忽略的偏好键
  ///
  /// 对应原项目 BackupConfig.kt Line 53-64: 使用 PreferKey 常量。
  /// **注意**: PreferKey.backupPath 实际值为 'backupUri'（与原项目一致），
  /// 不要使用字面量 'backupPath'，否则会导致过滤逻辑失效。
  static const List<String> ignorePrefKeys = [
    PreferKey.defaultCover,
    PreferKey.defaultCoverDark,
    PreferKey.backupPath,
    PreferKey.defaultBookTreeUri,
    PreferKey.webDavDeviceName,
    PreferKey.launcherIcon,
    PreferKey.bitmapCacheSize,
    PreferKey.webServiceWakeLock,
    PreferKey.readAloudWakeLock,
    PreferKey.audioPlayWakeLock,
  ];

  /// 阅读相关偏好键
  ///
  /// 对应原项目 BackupConfig.kt Line 67-83
  static const List<String> readPrefKeys = [
    PreferKey.readStyleSelect,
    PreferKey.comicStyleSelect,
    PreferKey.shareLayout,
    PreferKey.hideStatusBar,
    PreferKey.hideNavigationBar,
    PreferKey.autoReadSpeed,
    PreferKey.clickActionTL,
    PreferKey.clickActionTC,
    PreferKey.clickActionTR,
    PreferKey.clickActionML,
    PreferKey.clickActionMC,
    PreferKey.clickActionMR,
    PreferKey.clickActionBL,
    PreferKey.clickActionBC,
    PreferKey.clickActionBR,
  ];

  /// 主题相关偏好键
  ///
  /// 对应原项目 BackupConfig.kt Line 85-98
  static const List<String> themePrefKeys = [
    PreferKey.cPrimary,
    PreferKey.cAccent,
    PreferKey.cBackground,
    PreferKey.cBBackground,
    PreferKey.bgImage,
    PreferKey.bgImageBlurring,
    PreferKey.cNPrimary,
    PreferKey.cNAccent,
    PreferKey.cNBackground,
    PreferKey.cNBBackground,
    PreferKey.bgImageN,
    PreferKey.bgImageNBlurring,
  ];

  /// 封面相关偏好键
  ///
  /// 对应原项目 BackupConfig.kt Line 100-107
  static const List<String> coverPrefKeys = [
    PreferKey.useDefaultCover,
    PreferKey.loadCoverOnlyWifi,
    PreferKey.coverShowName,
    PreferKey.coverShowAuthor,
    PreferKey.coverShowNameN,
    PreferKey.coverShowAuthorN,
  ];

  /// 初始化配置
  static Future<void> init() async {
    if (_ignoreConfigPath == null) {
      final dir = await getApplicationDocumentsDirectory();
      _ignoreConfigPath = '${dir.path}/restoreIgnore.json';

      // 加载现有配置
      await _loadIgnoreConfig();
    }
  }

  /// 加载忽略配置
  static Future<void> _loadIgnoreConfig() async {
    try {
      final file = File(_ignoreConfigPath!);
      if (await file.exists()) {
        final json = await file.readAsString();
        final map = jsonDecode(json) as Map<String, dynamic>;
        ignoreConfig.clear();
        map.forEach((key, value) {
          ignoreConfig[key] = value as bool;
        });
      }
    } catch (e) {
      // 加载忽略配置失败
    }
  }

  /// 保存忽略配置
  static Future<void> saveIgnoreConfig() async {
    try {
      final file = File(_ignoreConfigPath!);
      final json = jsonEncode(ignoreConfig);
      await file.writeAsString(json);
    } catch (e) {
      // 保存忽略配置失败
    }
  }

  /// 检查键是否不应该被忽略
  ///
  /// 对应原项目 BackupConfig.kt Line 109-121: 使用 PreferKey 常量精确匹配。
  static bool keyIsNotIgnore(String key) {
    if (ignorePrefKeys.contains(key)) {
      return false;
    }

    if (ignoreReadConfig && readPrefKeys.contains(key)) {
      return false;
    }

    if (ignoreThemeConfig && themePrefKeys.contains(key)) {
      return false;
    }

    if (ignoreCoverConfig && coverPrefKeys.contains(key)) {
      return false;
    }

    // 对应原项目: PreferKey.themeMode == key && ignoreThemeMode
    if (PreferKey.themeMode == key && ignoreThemeMode) {
      return false;
    }

    // 对应原项目: PreferKey.bookshelfLayout == key && ignoreBookshelfLayout
    if (PreferKey.bookshelfLayout == key && ignoreBookshelfLayout) {
      return false;
    }

    // 对应原项目: PreferKey.showRss == key && ignoreShowRss
    if (PreferKey.showRss == key && ignoreShowRss) {
      return false;
    }

    // 对应原项目: PreferKey.threadCount == key && ignoreThreadCount
    if (PreferKey.threadCount == key && ignoreThreadCount) {
      return false;
    }

    return true;
  }

  /// 是否忽略阅读配置
  ///
  /// 对应原项目 BackupConfig.kt Line 123-124
  static bool get ignoreReadConfig => ignoreConfig[readConfigKey] == true;

  /// 是否忽略主题模式
  ///
  /// 对应原项目 BackupConfig.kt Line 125-126: ignoreConfig[PreferKey.themeMode]
  static bool get ignoreThemeMode =>
      ignoreConfig[PreferKey.themeMode] == true;

  /// 是否忽略主题配置
  ///
  /// 对应原项目 BackupConfig.kt Line 127-128
  static bool get ignoreThemeConfig => ignoreConfig[themeConfigKey] == true;

  /// 是否忽略封面配置
  ///
  /// 对应原项目 BackupConfig.kt Line 129-130
  static bool get ignoreCoverConfig => ignoreConfig[coverConfigKey] == true;

  /// 是否忽略书架布局
  ///
  /// 对应原项目 BackupConfig.kt Line 131-132: ignoreConfig[PreferKey.bookshelfLayout]
  static bool get ignoreBookshelfLayout =>
      ignoreConfig[PreferKey.bookshelfLayout] == true;

  /// 是否忽略RSS显示
  ///
  /// 对应原项目 BackupConfig.kt Line 133-134: ignoreConfig[PreferKey.showRss]
  static bool get ignoreShowRss => ignoreConfig[PreferKey.showRss] == true;

  /// 是否忽略线程数量
  ///
  /// 对应原项目 BackupConfig.kt Line 135-136: ignoreConfig[PreferKey.threadCount]
  static bool get ignoreThreadCount =>
      ignoreConfig[PreferKey.threadCount] == true;

  /// 是否忽略本地书籍
  ///
  /// 对应原项目 BackupConfig.kt Line 137-138
  static bool get ignoreLocalBook => ignoreConfig[localBookKey] == true;
}
