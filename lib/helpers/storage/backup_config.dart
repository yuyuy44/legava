/// 备份配置
///
/// 对应原项目: io.legado.app.help.storage.BackupConfig
///
/// 配置哪些数据需要备份，支持忽略特定配置项
library;

import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// 备份配置类
class BackupConfig {
  /// 配置文件路径
  static String? _ignoreConfigPath;

  /// 忽略配置映射表
  static final Map<String, bool> ignoreConfig = {};

  /// 配置键常量
  static const String readConfigKey = 'readConfig';
  static const String themeConfigKey = 'themeConfig';
  static const String coverConfigKey = 'coverConfig';
  static const String localBookKey = 'localBook';

  /// 配置忽略键列表
  static const List<String> ignoreKeys = [
    readConfigKey,
    'themeMode',
    themeConfigKey,
    coverConfigKey,
    'bookshelfLayout',
    'showRss',
    'threadCount',
    localBookKey,
  ];

  /// 配置忽略标题列表
  static const List<String> ignoreTitle = [
    '阅读配置',
    '主题模式',
    '主题配置',
    '封面配置',
    '书架布局',
    '显示RSS',
    '线程数量',
    '本地书籍',
  ];

  /// 自动忽略的偏好键
  static const List<String> ignorePrefKeys = [
    'defaultCover',
    'defaultCoverDark',
    'backupPath',
    'defaultBookTreeUri',
    'webDavDeviceName',
    'launcherIcon',
    'bitmapCacheSize',
    'webServiceWakeLock',
    'readAloudWakeLock',
    'audioPlayWakeLock',
  ];

  /// 阅读相关偏好键
  static const List<String> readPrefKeys = [
    'readStyleSelect',
    'comicStyleSelect',
    'shareLayout',
    'hideStatusBar',
    'hideNavigationBar',
    'autoReadSpeed',
    'clickActionTL',
    'clickActionTC',
    'clickActionTR',
    'clickActionML',
    'clickActionMC',
    'clickActionMR',
    'clickActionBL',
    'clickActionBC',
    'clickActionBR',
  ];

  /// 主题相关偏好键
  static const List<String> themePrefKeys = [
    'cPrimary',
    'cAccent',
    'cBackground',
    'cBBackground',
    'bgImage',
    'bgImageBlurring',
    'cNPrimary',
    'cNAccent',
    'cNBackground',
    'cNBBackground',
    'bgImageN',
    'bgImageNBlurring',
  ];

  /// 封面相关偏好键
  static const List<String> coverPrefKeys = [
    'useDefaultCover',
    'loadCoverOnlyWifi',
    'coverShowName',
    'coverShowAuthor',
    'coverShowNameN',
    'coverShowAuthorN',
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
      print('BackupConfig._loadIgnoreConfig 失败: $e');
    }
  }

  /// 保存忽略配置
  static Future<void> saveIgnoreConfig() async {
    try {
      final file = File(_ignoreConfigPath!);
      final json = jsonEncode(ignoreConfig);
      await file.writeAsString(json);
    } catch (e) {
      print('BackupConfig.saveIgnoreConfig 失败: $e');
    }
  }

  /// 检查键是否不应该被忽略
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

    if (key == 'themeMode' && ignoreThemeMode) {
      return false;
    }

    if (key == 'bookshelfLayout' && ignoreBookshelfLayout) {
      return false;
    }

    if (key == 'showRss' && ignoreShowRss) {
      return false;
    }

    if (key == 'threadCount' && ignoreThreadCount) {
      return false;
    }

    return true;
  }

  /// 是否忽略阅读配置
  static bool get ignoreReadConfig => ignoreConfig[readConfigKey] == true;

  /// 是否忽略主题模式
  static bool get ignoreThemeMode => ignoreConfig['themeMode'] == true;

  /// 是否忽略主题配置
  static bool get ignoreThemeConfig => ignoreConfig[themeConfigKey] == true;

  /// 是否忽略封面配置
  static bool get ignoreCoverConfig => ignoreConfig[coverConfigKey] == true;

  /// 是否忽略书架布局
  static bool get ignoreBookshelfLayout =>
      ignoreConfig['bookshelfLayout'] == true;

  /// 是否忽略RSS显示
  static bool get ignoreShowRss => ignoreConfig['showRss'] == true;

  /// 是否忽略线程数量
  static bool get ignoreThreadCount => ignoreConfig['threadCount'] == true;

  /// 是否忽略本地书籍
  static bool get ignoreLocalBook => ignoreConfig[localBookKey] == true;
}
