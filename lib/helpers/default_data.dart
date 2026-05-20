/// 默认数据管理器 - 对应原 Android 项目的 help/DefaultData.kt
///
/// 提供应用默认数据的加载和管理功能，支持：
/// - 版本升级时自动更新默认数据
/// - 懒加载各类默认配置（HTTP TTS、阅读配置、主题等）
/// - 导入默认数据到数据库
///
/// **注意**: Flutter 中资源加载是异步的，所有 getter 都改为 async 方法
library;

import 'dart:convert';
import 'package:flutter/services.dart';
import '../data/app_database.dart'; // AppDatabase, appDb
import '../data/entities/http_tts.dart';
import '../data/entities/txt_toc_rule.dart';
import '../data/entities/rss_source.dart';
import '../data/entities/dict_rule.dart';
import '../data/entities/keyboard_assist.dart';
import 'config/read_book_config.dart' as read_config;
import 'config/theme_config.dart' as theme_config;
import 'config/local_config.dart';
import '../constants/app_const.dart';
import '../models/book_cover.dart'; // CoverRule

/// 默认数据管理器
class DefaultData {
  /// 私有构造函数（单例模式）
  DefaultData._();

  /// 单例实例
  static final DefaultData instance = DefaultData._();

  // ==================== 缓存变量 ====================

  static List<HttpTTS>? _httpTtsCache;
  static List<read_config.Config>? _readConfigsCache;
  static List<TxtTocRule>? _txtTocRulesCache;
  static List<theme_config.Config>? _themeConfigsCache;
  static List<RssSource>? _rssSourcesCache;
  static CoverRule? _coverRuleCache;
  static List<DictRule>? _dictRulesCache;
  static List<KeyboardAssist>? _keyboardAssistsCache;

  // ==================== 懒加载 Getter（异步） ====================

  /// 获取默认 HTTP TTS 列表
  ///
  /// 对应原项目: DefaultData.httpTTS L45-54
  static Future<List<HttpTTS>> get httpTts async {
    if (_httpTtsCache != null) return _httpTtsCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/httpTTS.json',
      );

      final List<dynamic> jsonList = jsonDecode(jsonString);
      _httpTtsCache = jsonList.map((e) => HttpTTS.fromJson(e)).toList();

      return _httpTtsCache!;
    } catch (e) {
      print('DefaultData.httpTts 加载失败: $e');
      return [];
    }
  }

  /// 获取默认阅读配置列表
  ///
  /// 对应原项目: DefaultData.readConfigs L56-63
  static Future<List<read_config.Config>> get readConfigs async {
    if (_readConfigsCache != null) return _readConfigsCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/readConfig.json',
      );

      final List<dynamic> jsonList = jsonDecode(jsonString);
      _readConfigsCache = jsonList
          .map((e) => read_config.Config.fromJson(e as Map<String, dynamic>))
          .toList();

      return _readConfigsCache!;
    } catch (e) {
      print('DefaultData.readConfigs 加载失败: $e');
      return [];
    }
  }

  /// 获取默认 TXT 目录规则列表
  ///
  /// 对应原项目: DefaultData.txtTocRules L65-71
  static Future<List<TxtTocRule>> get txtTocRules async {
    if (_txtTocRulesCache != null) return _txtTocRulesCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/txtTocRule.json',
      );

      final List<dynamic> jsonList = jsonDecode(jsonString);
      _txtTocRulesCache = jsonList.map((e) => TxtTocRule.fromJson(e)).toList();

      return _txtTocRulesCache!;
    } catch (e) {
      print('DefaultData.txtTocRules 加载失败: $e');
      return [];
    }
  }

  /// 获取默认主题配置列表
  ///
  /// 对应原项目: DefaultData.themeConfigs L73-79
  static Future<List<theme_config.Config>> get themeConfigs async {
    if (_themeConfigsCache != null) return _themeConfigsCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/themeConfig.json',
      );

      final List<dynamic> jsonList = jsonDecode(jsonString);
      _themeConfigsCache = jsonList
          .map((e) => theme_config.Config.fromJson(e as Map<String, dynamic>))
          .toList();

      return _themeConfigsCache!;
    } catch (e) {
      print('DefaultData.themeConfigs 加载失败: $e');
      return [];
    }
  }

  /// 获取默认 RSS 源列表
  ///
  /// 对应原项目: DefaultData.rssSources L81-87
  static Future<List<RssSource>> get rssSources async {
    if (_rssSourcesCache != null) return _rssSourcesCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/rssSources.json',
      );

      final List<dynamic> jsonList = jsonDecode(jsonString);
      _rssSourcesCache = jsonList.map((e) => RssSource.fromJson(e)).toList();

      return _rssSourcesCache!;
    } catch (e) {
      print('DefaultData.rssSources 加载失败: $e');
      return [];
    }
  }

  /// 获取默认封面规则
  ///
  /// 对应原项目: DefaultData.coverRule L89-95
  static Future<CoverRule> get coverRule async {
    if (_coverRuleCache != null) return _coverRuleCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/coverRule.json',
      );

      final Map<String, dynamic> jsonMap = jsonDecode(jsonString);
      _coverRuleCache = CoverRule.fromJson(jsonMap);

      return _coverRuleCache!;
    } catch (e) {
      print('DefaultData.coverRule 加载失败: $e');
      rethrow;
    }
  }

  /// 获取默认词典规则列表
  ///
  /// 对应原项目: DefaultData.dictRules L97-103
  static Future<List<DictRule>> get dictRules async {
    if (_dictRulesCache != null) return _dictRulesCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/dictRules.json',
      );

      final List<dynamic> jsonList = jsonDecode(jsonString);
      _dictRulesCache = jsonList.map((e) => DictRule.fromJson(e)).toList();

      return _dictRulesCache!;
    } catch (e) {
      print('DefaultData.dictRules 加载失败: $e');
      rethrow;
    }
  }

  /// 获取默认键盘辅助列表
  ///
  /// 对应原项目: DefaultData.keyboardAssists L105-111
  static Future<List<KeyboardAssist>> get keyboardAssists async {
    if (_keyboardAssistsCache != null) return _keyboardAssistsCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/keyboardAssists.json',
      );

      final List<dynamic> jsonList = jsonDecode(jsonString);
      _keyboardAssistsCache = jsonList
          .map((e) => KeyboardAssist.fromJson(e))
          .toList();

      return _keyboardAssistsCache!;
    } catch (e) {
      print('DefaultData.keyboardAssists 加载失败: $e');
      rethrow;
    }
  }

  // ==================== 版本升级处理 ====================

  /// 版本升级时更新默认数据
  ///
  /// 对应原项目: DefaultData.upVersion() L24-43
  ///
  /// 检查版本号，如果当前版本低于应用版本，则更新需要的默认数据
  static Future<void> upVersion() async {
    try {
      final currentVersion = await AppConst.versionCode;
      final savedVersion = LocalConfig.versionCode;

      if (savedVersion < currentVersion) {
        print('检测到版本升级: $savedVersion -> $currentVersion');

        // 更新 HTTP TTS
        if (LocalConfig.needUpHttpTTS) {
          print('更新默认 HTTP TTS...');
          await importDefaultHttpTts();
        }

        // 更新 TXT 目录规则
        if (LocalConfig.needUpTxtTocRule) {
          print('更新默认 TXT 目录规则...');
          await importDefaultTocRules();
        }

        // 更新 RSS 源
        if (LocalConfig.needUpRssSources) {
          print('更新默认 RSS 源...');
          await importDefaultRssSources();
        }

        // 更新词典规则
        if (LocalConfig.needUpDictRule) {
          print('更新默认词典规则...');
          await importDefaultDictRules();
        }

        // 更新版本号
        LocalConfig.versionCode = currentVersion;
        print('版本升级完成');
      }
    } catch (e) {
      print('DefaultData.upVersion 错误: $e');
    }
  }

  // ==================== 导入默认数据方法 ====================

  /// 导入默认 HTTP TTS
  ///
  /// 对应原项目: DefaultData.importDefaultHttpTTS() L113-116
  static Future<void> importDefaultHttpTts() async {
    try {
      // 删除默认数据
      await appDb.httpTTSDao.deleteDefault();

      // 插入新数据
      final data = await httpTts;
      for (final item in data) {
        await appDb.httpTTSDao.insertHttpTTS(tts: item);
      }

      print('已导入 ${data.length} 条默认 HTTP TTS');
    } catch (e) {
      print('导入默认 HTTP TTS 失败: $e');
    }
  }

  /// 导入默认 TXT 目录规则
  ///
  /// 对应原项目: DefaultData.importDefaultTocRules() L118-121
  static Future<void> importDefaultTocRules() async {
    try {
      // 删除默认数据
      await appDb.txtTocRuleDao.deleteDefault();

      // 插入新数据
      final data = await txtTocRules;
      for (final item in data) {
        await appDb.txtTocRuleDao.insertTxtTocRule(rule: item);
      }

      print('已导入 ${data.length} 条默认 TXT 目录规则');
    } catch (e) {
      print('导入默认 TXT 目录规则失败: $e');
    }
  }

  /// 导入默认 RSS 源
  ///
  /// 对应原项目: DefaultData.importDefaultRssSources() L123-126
  static Future<void> importDefaultRssSources() async {
    try {
      print('  - 开始删除默认 RSS 源...');
      // 删除默认数据
      await appDb.rssSourceDao.deleteDefault();
      print('  - 删除完成，开始加载 JSON...');

      // 插入新数据
      final data = await rssSources;
      print('  - JSON 加载完成，共 ${data.length} 条，开始插入数据库...');
      
      for (final item in data) {
        await appDb.rssSourceDao.insertRssSource(rssSource: item);
      }

      print('已导入 ${data.length} 条默认 RSS 源');
    } catch (e) {
      print('导入默认 RSS 源失败: $e');
      rethrow; // 重新抛出异常以便调试
    }
  }

  /// 导入默认词典规则
  ///
  /// 对应原项目: DefaultData.importDefaultDictRules() L128-130
  static Future<void> importDefaultDictRules() async {
    try {
      // 插入新数据（不删除旧的，因为原项目也没有 deleteDefault）
      final data = await dictRules;
      for (final item in data) {
        await appDb.dictRuleDao.insertDictRule(dictRule: item);
      }

      print('已导入 ${data.length} 条默认词典规则');
    } catch (e) {
      print('导入默认词典规则失败: $e');
    }
  }
}
