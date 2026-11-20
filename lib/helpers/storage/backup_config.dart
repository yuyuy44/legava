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

  // ==================== 备份内容（对应上游 BackupConfig.contentKeys）====================
  // 上游有 12 项，其中封面/背景图片文件本端并不打包（跨平台路径不同），
  // 故只保留能真实控制导出文件的 8 项，避免做出勾了也没反应的空开关。
  // 与 ignoreKeys 共用同一份 ignoreConfig / restoreIgnore.json（上游同）。
  static const String contentBookshelf = 'backupBookshelf';
  static const String contentAnnotations = 'backupAnnotations';
  static const String contentSources = 'backupSources';
  static const String contentRules = 'backupRules';
  static const String contentHistory = 'backupHistory';
  static const String contentSettings = 'backupSettings';
  static const String contentCookies = 'backupCookies';
  static const String contentSourceVariables = 'backupSourceVariables';

  static const List<String> contentKeys = [
    contentBookshelf, contentAnnotations, contentSources, contentRules,
    contentHistory, contentSettings, contentCookies, contentSourceVariables,
  ];

  static List<String> get contentTitle => [
        AppI18n.t('backup_content_bookshelf'),
        AppI18n.t('backup_content_annotations'),
        AppI18n.t('backup_content_sources'),
        AppI18n.t('backup_content_rules'),
        AppI18n.t('backup_content_history'),
        AppI18n.t('backup_content_settings'),
        AppI18n.t('backup_content_cookies'),
        AppI18n.t('backup_content_source_variables'),
      ];

  /// 默认全部备份（保持升级前行为）；只有显式置 false 才排除。
  static bool contentIsEnabled(String key) => ignoreConfig[key] != false;

  /// 导出文件所属的内容分组；未列出的配置文件统一归入「设置」。
  static String? contentKeyOfFile(String fileName) {
    switch (fileName) {
      case 'bookshelf.json':
      case 'bookGroup.json':
      // 上游 Backup.kt:54 把 bookMemo.json 与 bookshelf/bookGroup 同组
      case 'bookMemo.json':
        return contentBookshelf;
      case 'bookmark.json':
      case 'highlight.json':
      case 'highlightRule.json':
        return contentAnnotations;
      case 'bookSource.json':
      case 'rssSources.json':
      case 'sourceSub.json':
        return contentSources;
      case 'replaceRule.json':
      case 'txtTocRule.json':
      case 'httpTTS.json':
      case 'keyboardAssists.json':
      case 'dictRule.json':
      case 'autoTask.json':
        return contentRules;
      case 'readRecord.json':
      // 阅读记录封面随历史一起备份（上游 includeReadRecordCovers 条件）
      case 'readRecordCovers.json':
      case 'searchHistory.json':
      case 'rssStar.json':
        return contentHistory;
      // 背景图/字体属于阅读外观设置
      case 'mediaAssets.json':
        return contentSettings;
      case 'cookies.json':
        return contentCookies;
      case 'runtimeSourceCache.json':
        return contentSourceVariables;
      default:
        return contentSettings;
    }
  }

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
    // 上游 BackupConfig.kt:100-107：封面字体属于封面配置
    PreferKey.coverFont,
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
