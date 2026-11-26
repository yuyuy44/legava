/// 本地配置 - 对应原项目的 help/config/LocalConfig.kt
///
/// 功能：
/// - SharedPreferences封装
/// - 本地配置项读写
/// - 版本管理
/// - 首次启动检测
///
/// 对应原项目: 原项目使用独立的 SharedPreferences 文件 "local" 实现数据隔离。
/// Flutter 平台 shared_preferences 包不支持多文件隔离，此处通过统一键前缀模拟。
library;

import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'file_preferences.dart';

/// 本地配置类
/// 对应原项目 Kotlin object LocalConfig
class LocalConfig {
  /// SharedPreferences实例
  static SharedPreferences? _prefs;

  /// 初始化（必须在应用启动时调用）
  ///
  /// 桌面平台使用 [FilePreferences]，与 AppConfig 共用同一实例
  /// （数据随可执行文件目录走），避免配置落到 %APPDATA% 与
  /// 调试版/发布版共享。
  static Future<void> init() async {
    _prefs = FilePreferences.shouldUse
        ? await FilePreferences.create()
        : await SharedPreferences.getInstance();
  }

  /// 获取SharedPreferences实例
  static SharedPreferences get prefs {
    if (_prefs == null) {
      throw Exception('LocalConfig未初始化，请先调用init()');
    }
    return _prefs!;
  }

  /// 键前缀，用于隔离 LocalConfig 数据（对应原项目独立文件 "local"）
  static const String _keyPrefix = 'LocalConfig.';

  // ==================== 密码配置 ====================

  /// 本地密码（用于备份敏感信息加密）
  /// 对应原项目 LocalConfig.kt Line 22-30
  static String? get password => prefs.getString('${_keyPrefix}password');
  static set password(String? value) {
    if (value != null) {
      unawaited(prefs.setString('${_keyPrefix}password', value));
    } else {
      unawaited(prefs.remove('${_keyPrefix}password'));
    }
  }

  // ==================== 备份配置 ====================

  /// 上次备份时间戳
  /// 对应原项目 LocalConfig.kt Line 32-36
  static int get lastBackup => prefs.getInt('${_keyPrefix}lastBackup') ?? 0;
  static set lastBackup(int value) {
    unawaited(prefs.setInt('${_keyPrefix}lastBackup', value));
  }

  // ==================== 更新 ====================

  /// 已忽略的更新版本号（对应原项目 LocalConfig.ignoreUpdateVersion）
  static String? get ignoreUpdateVersion =>
      prefs.getString('${_keyPrefix}ignoreUpdateVersion');
  static set ignoreUpdateVersion(String? value) {
    if (value == null) {
      unawaited(prefs.remove('${_keyPrefix}ignoreUpdateVersion'));
    } else {
      unawaited(prefs.setString('${_keyPrefix}ignoreUpdateVersion', value));
    }
  }

  // ==================== 隐私政策 ====================

  /// 隐私政策是否已同意
  /// 对应原项目 LocalConfig.kt Line 38-42
  static bool get privacyPolicyOk =>
      prefs.getBool('${_keyPrefix}privacyPolicyOk') ?? false;
  static set privacyPolicyOk(bool value) {
    unawaited(prefs.setBool('${_keyPrefix}privacyPolicyOk', value));
  }

  // ==================== 启动公告 ====================

  /// 已展示过的启动公告 id（避免同一条公告每次启动重复弹）
  ///
  /// 与网络公告内容里的 `id` 字段配套；没有 id 的公告不写这里（每次都弹）。
  /// 【有意偏离上游】本端启动公告改为网络下发，上游无此配置。
  static String? get startupMessageId =>
      prefs.getString('${_keyPrefix}startupMessageId');
  static set startupMessageId(String? value) {
    if (value == null) {
      unawaited(prefs.remove('${_keyPrefix}startupMessageId'));
    } else {
      unawaited(prefs.setString('${_keyPrefix}startupMessageId', value));
    }
  }

  // ==================== 帮助版本管理 ====================

  /// 阅读帮助是否为最新版本
  /// 对应原项目 LocalConfig.kt Line 44-45
  static bool get readHelpVersionIsLast =>
      _isLastVersion(1, 'readHelpVersion', firstOpenKey: 'firstRead');

  /// 备份帮助是否为最新版本
  /// 对应原项目 LocalConfig.kt Line 47-48
  static bool get backupHelpVersionIsLast =>
      _isLastVersion(1, 'backupHelpVersion', firstOpenKey: 'firstBackup');

  /// 阅读菜单帮助是否为最新版本
  /// 对应原项目 LocalConfig.kt Line 50-51
  static bool get readMenuHelpVersionIsLast =>
      _isLastVersion(1, 'readMenuHelpVersion', firstOpenKey: 'firstReadMenu');

  /// 书源帮助是否为最新版本
  /// 对应原项目 LocalConfig.kt Line 53-54
  static bool get bookSourcesHelpVersionIsLast => _isLastVersion(
    1,
    'bookSourceHelpVersion',
    firstOpenKey: 'firstOpenBookSources',
  );

  /// WebDav书籍帮助是否为最新版本
  /// 对应原项目 LocalConfig.kt Line 56-57
  static bool get webDavBookHelpVersionIsLast => _isLastVersion(
    1,
    'webDavBookHelpVersion',
    firstOpenKey: 'firstOpenWebDavBook',
  );

  /// 规则帮助是否为最新版本
  /// 对应原项目 LocalConfig.kt Line 59-60
  static bool get ruleHelpVersionIsLast => _isLastVersion(1, 'ruleHelpVersion');

  /// 是否需要更新HTTP TTS
  /// 对应原项目 LocalConfig.kt Line 62-63: 键名为 "httpTtsVersion"（小写 s）
  static bool get needUpHttpTTS => !_isLastVersion(6, 'httpTtsVersion');

  /// 是否需要更新TXT目录规则
  /// 对应原项目 LocalConfig.kt Line 65-66
  static bool get needUpTxtTocRule => !_isLastVersion(3, 'txtTocRuleVersion');

  /// 是否需要更新RSS书源
  /// 对应原项目 LocalConfig.kt Line 68-69
  ///
  /// 原项目为 6，此处提升到 7 并保留：版本号递增会触发一次
  /// importDefaultRssSources()，由其中的 deleteDefault() 清掉早期版本写入的
  /// 旧默认源，再从内置/网络默认源重新导入（见 DefaultData.fetchDefaultRssSources，
  /// 索引未配置时回退 assets/defaultData/rssSources.json）。
  static bool get needUpRssSources => !_isLastVersion(7, 'rssSourceVersion');

  /// 是否需要更新词典规则
  /// 对应原项目 LocalConfig.kt Line 71-72
  static bool get needUpDictRule => !_isLastVersion(2, 'needUpDictRule');

  // ==================== 版本管理 ====================

  /// 应用版本号
  /// 对应原项目 LocalConfig.kt Line 74-78
  static int get versionCode =>
      prefs.getInt('${_keyPrefix}appVersionCode') ?? 0;
  static set versionCode(int value) {
    unawaited(prefs.setInt('${_keyPrefix}appVersionCode', value));
  }

  /// 是否首次打开应用
  /// 对应原项目 LocalConfig.kt Line 80-87
  static bool get isFirstOpenApp {
    final value = prefs.getBool('${_keyPrefix}firstOpen') ?? true;
    if (value) {
      unawaited(prefs.setBool('${_keyPrefix}firstOpen', false));
    }
    return value;
  }

  // ==================== 书籍删除配置 ====================

  /// 书籍详情删除确认提示
  /// 对应原项目 LocalConfig.kt Line 108-112
  static bool get bookInfoDeleteAlert =>
      prefs.getBool('${_keyPrefix}bookInfoDeleteAlert') ?? true;
  static set bookInfoDeleteAlert(bool value) {
    unawaited(prefs.setBool('${_keyPrefix}bookInfoDeleteAlert', value));
  }

  /// 删除书籍时是否同时删除本地原文
  /// 对应原项目 LocalConfig.kt Line 114-118
  static bool get deleteBookOriginal =>
      prefs.getBool('${_keyPrefix}deleteBookOriginal') ?? false;
  static set deleteBookOriginal(bool value) =>
      prefs.setBool('${_keyPrefix}deleteBookOriginal', value);

  // ==================== 崩溃标记 ====================

  /// 应用是否崩溃过
  /// 对应原项目 LocalConfig.kt Line 120-124
  static bool get appCrash => prefs.getBool('${_keyPrefix}appCrash') ?? false;
  static set appCrash(bool value) {
    unawaited(prefs.setBool('${_keyPrefix}appCrash', value));
  }

  // ==================== 私有方法 ====================

  /// 检查版本是否为最新
  ///
  /// 对应原项目 LocalConfig.kt Line 89-106 (isLastVersion)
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
    final fullVersionKey = '$_keyPrefix$versionKey';
    var version = prefs.getInt(fullVersionKey) ?? 0;

    // 如果版本为0且有首次启动键，检查是否已首次启动
    if (version == 0 && firstOpenKey != null) {
      if (!(prefs.getBool('$_keyPrefix$firstOpenKey') ?? true)) {
        version = 1;
      }
    }

    // 如果版本低于最新版本，更新并返回false
    if (version < lastVersion) {
      unawaited(prefs.setInt(fullVersionKey, lastVersion));
      return false;
    }

    return true;
  }
}
