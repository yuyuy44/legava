/// 本地配置 - 对应原项目的 help/config/LocalConfig.kt
///
/// 功能：
/// - SharedPreferences封装
/// - 本地配置项读写
/// - 版本管理
/// - 首次启动检测
library;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_flutter/constants/prefer_key.dart';

/// 本地配置类（单例）
class LocalConfig {
  /// 单例实例
  static final LocalConfig _instance = LocalConfig._internal();

  factory LocalConfig() => _instance;

  LocalConfig._internal();

  /// SharedPreferences实例
  static SharedPreferences? _prefs;

  /// 初始化（必须在应用启动时调用）
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// 获取SharedPreferences实例
  static SharedPreferences get prefs {
    if (_prefs == null) {
      throw Exception('LocalConfig未初始化，请先调用init()');
    }
    return _prefs!;
  }

  // ==================== 密码配置 ====================

  /// 本地密码（用于备份敏感信息加密）
  static String? get password => prefs.getString('password');
  static set password(String? value) {
    if (value != null) {
      prefs.setString('password', value);
    } else {
      prefs.remove('password');
    }
  }

  // ==================== 备份配置 ====================

  /// 上次备份时间戳
  static int get lastBackup => prefs.getInt('lastBackup') ?? 0;
  static set lastBackup(int value) {
    prefs.setInt('lastBackup', value);
  }

  // ==================== 隐私政策 ====================

  /// 隐私政策是否已同意
  static bool get privacyPolicyOk => prefs.getBool('privacyPolicyOk') ?? false;
  static set privacyPolicyOk(bool value) {
    prefs.setBool('privacyPolicyOk', value);
  }

  // ==================== 帮助版本管理 ====================

  /// 阅读帮助是否为最新版本
  static bool get readHelpVersionIsLast =>
      _isLastVersion(1, 'readHelpVersion', firstOpenKey: 'firstRead');

  /// 备份帮助是否为最新版本
  static bool get backupHelpVersionIsLast =>
      _isLastVersion(1, 'backupHelpVersion', firstOpenKey: 'firstBackup');

  /// 阅读菜单帮助是否为最新版本
  static bool get readMenuHelpVersionIsLast =>
      _isLastVersion(1, 'readMenuHelpVersion', firstOpenKey: 'firstReadMenu');

  /// 书源帮助是否为最新版本
  static bool get bookSourcesHelpVersionIsLast => _isLastVersion(
    1,
    'bookSourceHelpVersion',
    firstOpenKey: 'firstOpenBookSources',
  );

  /// WebDav书籍帮助是否为最新版本
  static bool get webDavBookHelpVersionIsLast => _isLastVersion(
    1,
    'webDavBookHelpVersion',
    firstOpenKey: 'firstOpenWebDavBook',
  );

  /// 规则帮助是否为最新版本
  static bool get ruleHelpVersionIsLast => _isLastVersion(1, 'ruleHelpVersion');

  /// 是否需要更新HTTP TTS
  /// 对应原项目 LocalConfig.kt 行 62-63: 键名为 "httpTtsVersion"（小写 s）
  static bool get needUpHttpTTS => !_isLastVersion(6, 'httpTtsVersion');

  /// 是否需要更新TXT目录规则
  static bool get needUpTxtTocRule => !_isLastVersion(3, 'txtTocRuleVersion');

  /// 是否需要更新RSS书源
  static bool get needUpRssSources => !_isLastVersion(6, 'rssSourceVersion');

  /// 是否需要更新词典规则
  static bool get needUpDictRule => !_isLastVersion(2, 'needUpDictRule');

  // ==================== 版本管理 ====================

  /// 应用版本号
  static int get versionCode => prefs.getInt('appVersionCode') ?? 0;
  static set versionCode(int value) {
    prefs.setInt('appVersionCode', value);
  }

  /// 是否首次打开应用
  static bool get isFirstOpenApp {
    final value = prefs.getBool('firstOpen') ?? true;
    if (value) {
      prefs.setBool('firstOpen', false);
    }
    return value;
  }

  // ==================== 书籍删除配置 ====================

  /// 书籍详情删除确认提示
  static bool get bookInfoDeleteAlert =>
      prefs.getBool('bookInfoDeleteAlert') ?? true;
  static set bookInfoDeleteAlert(bool value) {
    prefs.setBool('bookInfoDeleteAlert', value);
  }

  /// 删除书籍时是否同时删除本地原文
  static bool get deleteBookOriginal =>
      prefs.getBool(PreferKey.deleteBookOriginal) ?? false;
  static set deleteBookOriginal(bool value) =>
      prefs.setBool(PreferKey.deleteBookOriginal, value);

  // ==================== 崩溃标记 ====================

  /// 应用是否崩溃过
  static bool get appCrash => prefs.getBool('appCrash') ?? false;
  static set appCrash(bool value) {
    prefs.setBool('appCrash', value);
  }

  // ==================== 私有方法 ====================

  /// 检查版本是否为最新
  ///
  /// [lastVersion] 最新版本号
  /// [versionKey] 版本键名
  /// [firstOpenKey] 首次启动键名（可选）
  ///
  /// 返回: 是否为最新版本
  static bool _isLastVersion(
    int lastVersion,
    String versionKey, {
    String? firstOpenKey,
  }) {
    var version = prefs.getInt(versionKey) ?? 0;

    // 如果版本为0且有首次启动键，检查是否已首次启动
    if (version == 0 && firstOpenKey != null) {
      if (!(prefs.getBool(firstOpenKey) ?? true)) {
        version = 1;
      }
    }

    // 如果版本低于最新版本，更新并返回false
    if (version < lastVersion) {
      prefs.setInt(versionKey, lastVersion);
      return false;
    }

    return true;
  }
}
