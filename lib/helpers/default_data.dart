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

import '../constants/app_const.dart';
import '../constants/app_log.dart'; // AppLog 统一日志
import '../data/app_database.dart'; // AppDatabase, appDb
import '../data/entities/dict_rule.dart';
import '../data/entities/http_tts.dart';
import '../data/entities/keyboard_assist.dart';
import '../data/entities/rss_source.dart';
import '../data/entities/txt_toc_rule.dart';
import '../models/book_cover.dart'; // CoverRule
import 'http/http_helper.dart'; // HttpHelper：默认订阅源走网络获取
import 'config/local_config.dart';
import 'config/read_book_config.dart' as read_config;
import 'config/theme_config.dart' as theme_config;

/// 默认数据管理器
class DefaultData {
  /// 私有构造函数（单例模式）
  DefaultData._();

  /// 单例实例
  static final DefaultData instance = DefaultData._();

  // ==================== 缓存变量 ====================

  static List<HttpTTS>? _httpTTSCache;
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
  /// 原项目使用 getOrElse { emptyList() }，加载失败时返回空列表
  static Future<List<HttpTTS>> get httpTTS async {
    if (_httpTTSCache != null) return _httpTTSCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/httpTTS.json',
      );

      final List<dynamic> jsonList = jsonDecode(jsonString);
      _httpTTSCache = jsonList.map((e) => HttpTTS.fromJson(e)).toList();

      return _httpTTSCache!;
    } catch (e, stackTrace) {
      AppLog().put(
        'DefaultData.httpTTS 加载 assets/defaultData/httpTTS.json 失败',
        error: e,
      );
      AppLog().putDebug('DefaultData.httpTTS 堆栈信息', error: stackTrace);
      return [];
    }
  }

  /// 获取默认阅读配置列表
  ///
  /// 对应原项目: DefaultData.readConfigs L56-63
  /// 原项目使用 getOrNull() ?: emptyList()，加载失败时返回空列表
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
    } catch (e, stackTrace) {
      AppLog().put(
        'DefaultData.readConfigs 加载 assets/defaultData/readConfig.json 失败',
        error: e,
      );
      AppLog().putDebug('DefaultData.readConfigs 堆栈信息', error: stackTrace);
      return [];
    }
  }

  /// 获取默认 TXT 目录规则列表
  ///
  /// 对应原项目: DefaultData.txtTocRules L65-71
  /// 原项目使用 getOrNull() ?: emptyList()，加载失败时返回空列表
  static Future<List<TxtTocRule>> get txtTocRules async {
    if (_txtTocRulesCache != null) return _txtTocRulesCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/txtTocRule.json',
      );

      final List<dynamic> jsonList = jsonDecode(jsonString);
      _txtTocRulesCache = jsonList.map((e) => TxtTocRule.fromJson(e)).toList();

      return _txtTocRulesCache!;
    } catch (e, stackTrace) {
      AppLog().put(
        'DefaultData.txtTocRules 加载 assets/defaultData/txtTocRule.json 失败',
        error: e,
      );
      AppLog().putDebug('DefaultData.txtTocRules 堆栈信息', error: stackTrace);
      return [];
    }
  }

  /// 获取默认主题配置列表
  ///
  /// 对应原项目: DefaultData.themeConfigs L73-79
  /// 原项目使用 getOrNull() ?: emptyList()，加载失败时返回空列表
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
    } catch (e, stackTrace) {
      AppLog().put(
        'DefaultData.themeConfigs 加载 assets/defaultData/themeConfig.json 失败',
        error: e,
      );
      AppLog().putDebug('DefaultData.themeConfigs 堆栈信息', error: stackTrace);
      return [];
    }
  }

  /// 默认订阅源的索引地址（可选的网络增强）
  ///
  /// 配置后优先走网络两级获取（与原项目直接读本地 assets 不同）：
  ///   1. 请求本地址，得到「默认源链接」列表
  ///   2. 再逐个请求这些链接，得到真正的订阅源数据
  ///
  /// **当前置空**：为空或网络失败时回退到随包内置的
  /// `assets/defaultData/rssSources.json`（与原项目 DefaultData.rssSources 一致），
  /// 因此新用户 RSS 页不会为空。后续填入真实地址即可启用网络索引。
  // TODO：默认订阅源索引地址
  static const String defaultRssSourceIndexUrl = '';

  /// 获取默认订阅源列表
  ///
  /// 策略（与原项目对齐，并以网络索引作为增强）：
  ///   1. 网络索引已配置（[defaultRssSourceIndexUrl] 非空）时优先走网络
  ///      两级获取（索引 -> 默认源链接 -> 订阅源数据）；
  ///   2. 索引未配置、请求失败或结果为空时，回退到随包内置的
  ///      `assets/defaultData/rssSources.json`（原项目即读取该文件）。
  ///
  /// 供启动时自动导入使用；需要向用户反馈失败原因时请改用
  /// [fetchDefaultRssSources]，它会在结果中携带 [DefaultRssFetchResult.errorKey]。
  static Future<List<RssSource>> get rssSources async =>
      (await fetchDefaultRssSources()).sources;

  /// 读取随包内置的默认订阅源（对应原项目 DefaultData.rssSources）
  ///
  /// 加载失败只记录日志并返回空列表，由调用方决定是否降级报错。
  static Future<List<RssSource>> _loadBundledRssSources() async {
    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/rssSources.json',
      );
      final List<dynamic> jsonList = jsonDecode(jsonString);
      return jsonList
          .whereType<Map>()
          .map((e) => RssSource.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e, stackTrace) {
      AppLog().put(
        'DefaultData 加载内置 assets/defaultData/rssSources.json 失败',
        error: e,
      );
      AppLog().putDebug('DefaultData 内置 rssSources 堆栈信息', error: stackTrace);
      return [];
    }
  }

  /// 网络获取失败/为空时的统一降级：优先用内置默认源，否则返回错误 key
  static DefaultRssFetchResult _fallbackToBundled(
    List<RssSource> bundled, {
    required String errorKey,
    required String logMessage,
  }) {
    AppLog().put(logMessage);
    if (bundled.isNotEmpty) {
      _rssSourcesCache = bundled;
      return DefaultRssFetchResult(sources: bundled);
    }
    return DefaultRssFetchResult(sources: const [], errorKey: errorKey);
  }

  /// 获取默认订阅源
  ///
  /// 流程：
  ///   1. 网络两级：索引地址 -> 默认源链接列表 -> 逐个读取订阅源数据；
  ///   2. 网络任一步失败/为空时回退到内置 `assets/defaultData/rssSources.json`
  ///      （与上游 DefaultData.rssSources 一致），避免新用户 RSS 页为空。
  ///
  /// 索引地址返回 JSON 数组，元素可以是链接字符串，也可以是含 `url` 字段的对象。
  /// 单个源链接返回订阅源对象的 JSON 数组（沿用原先 rssSources.json 的结构）。
  ///
  /// 返回 [DefaultRssFetchResult]：
  /// - 网络不可用但内置源可用时返回内置源，不置错误；
  /// - 网络与内置都不可用时给出 errorKey，便于界面提示确切原因；
  /// - 第二级（单个源链接）失败只记录日志并跳过，不影响其余源。
  static Future<DefaultRssFetchResult> fetchDefaultRssSources() async {
    if (_rssSourcesCache != null) {
      return DefaultRssFetchResult(sources: _rssSourcesCache!);
    }

    // 内置默认源：网络索引未配置/失败时的兜底（与原项目行为一致）
    final bundled = await _loadBundledRssSources();

    // 索引地址尚未配置：使用内置默认源，不再返回空结果
    if (defaultRssSourceIndexUrl.isEmpty) {
      if (bundled.isNotEmpty) {
        AppLog().put('默认订阅源索引地址未配置，使用内置默认源（${bundled.length} 个）');
        _rssSourcesCache = bundled;
        return DefaultRssFetchResult(sources: bundled);
      }
      AppLog().put('默认订阅源索引地址未配置，且内置默认源为空，跳过导入');
      return const DefaultRssFetchResult(
        sources: [],
        errorKey: 'tip_default_source_not_configured',
      );
    }

    final result = <RssSource>[];
    try {
      // 1. 索引地址 -> 默认源链接列表
      final indexResponse = await HttpHelper().get(defaultRssSourceIndexUrl);
      final indexBody = indexResponse.body;
      if (indexBody == null || indexBody.isEmpty) {
        // 第一级拿到空内容：回退内置源
        return _fallbackToBundled(
          bundled,
          errorKey: 'tip_default_source_index_empty',
          logMessage: '默认订阅源索引地址返回内容为空: $defaultRssSourceIndexUrl',
        );
      }

      final urls = <String>[];
      final decodedIndex = jsonDecode(indexBody);
      if (decodedIndex is List) {
        for (final item in decodedIndex) {
          if (item is String && item.isNotEmpty) {
            urls.add(item);
          } else if (item is Map && item['url'] is String) {
            urls.add(item['url'] as String);
          }
        }
      }

      if (urls.isEmpty) {
        return _fallbackToBundled(
          bundled,
          errorKey: 'tip_default_source_index_empty',
          logMessage: '默认订阅源索引地址未解析出任何源链接: $defaultRssSourceIndexUrl',
        );
      }

      // 2. 逐个读取默认源链接 -> 订阅源
      for (final url in urls) {
        try {
          final response = await HttpHelper().get(url);
          final body = response.body;
          if (body == null || body.isEmpty) continue;
          final decoded = jsonDecode(body);
          if (decoded is List) {
            for (final item in decoded) {
              if (item is Map) {
                result.add(RssSource.fromJson(Map<String, dynamic>.from(item)));
              }
            }
          }
        } catch (e) {
          AppLog().put('读取默认订阅源链接失败: $url', error: e);
        }
      }

      if (result.isEmpty) {
        return _fallbackToBundled(
          bundled,
          errorKey: 'tip_default_source_index_failed',
          logMessage: '默认订阅源网络结果为空，回退内置默认源',
        );
      }
    } catch (e, stackTrace) {
      AppLog().put('DefaultData.fetchDefaultRssSources 获取默认订阅源失败', error: e);
      AppLog().putDebug(
        'DefaultData.fetchDefaultRssSources 堆栈信息',
        error: stackTrace,
      );
      // 第一级请求失败（网络异常、DNS、证书、解析失败等）：回退内置源
      return _fallbackToBundled(
        bundled,
        errorKey: 'tip_default_source_index_failed',
        logMessage: '默认订阅源网络获取失败，回退内置默认源',
      );
    }

    _rssSourcesCache = result;
    return DefaultRssFetchResult(sources: result);
  }

  /// 获取默认封面规则
  ///
  /// 对应原项目: DefaultData.coverRule L89-95
  /// 原项目使用 getOrThrow()，加载失败时抛出异常（关键数据，无合理默认值）
  static Future<CoverRule> get coverRule async {
    if (_coverRuleCache != null) return _coverRuleCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/coverRule.json',
      );

      final Map<String, dynamic> jsonMap = jsonDecode(jsonString);

      _coverRuleCache = CoverRule.fromJson(jsonMap);

      return _coverRuleCache!;
    } catch (e, stackTrace) {
      AppLog().put(
        'DefaultData.coverRule 加载 assets/defaultData/coverRule.json 失败（关键数据）',
        error: e,
      );
      AppLog().putDebug('DefaultData.coverRule 堆栈信息', error: stackTrace);
      rethrow;
    }
  }

  /// 获取默认词典规则列表
  ///
  /// 对应原项目: DefaultData.dictRules L97-103
  /// 原项目使用 getOrThrow()，加载失败时抛出异常（关键数据，无合理默认值）
  static Future<List<DictRule>> get dictRules async {
    if (_dictRulesCache != null) return _dictRulesCache!;

    try {
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/dictRules.json',
      );

      final List<dynamic> jsonList = jsonDecode(jsonString);
      _dictRulesCache = jsonList.map((e) => DictRule.fromJson(e)).toList();

      return _dictRulesCache!;
    } catch (e, stackTrace) {
      AppLog().put(
        'DefaultData.dictRules 加载 assets/defaultData/dictRules.json 失败（关键数据）',
        error: e,
      );
      AppLog().putDebug('DefaultData.dictRules 堆栈信息', error: stackTrace);
      rethrow;
    }
  }

  /// 获取默认键盘辅助列表
  ///
  /// 对应原项目: DefaultData.keyboardAssists L105-111
  /// 原项目使用 getOrThrow()，加载失败时抛出异常（关键数据，无合理默认值）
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
    } catch (e, stackTrace) {
      AppLog().put(
        'DefaultData.keyboardAssists 加载 assets/defaultData/keyboardAssists.json 失败（关键数据）',
        error: e,
      );
      AppLog().putDebug('DefaultData.keyboardAssists 堆栈信息', error: stackTrace);
      rethrow;
    }
  }

  // ==================== 版本升级处理 ====================

  /// 版本升级时更新默认数据
  ///
  /// 对应原项目: DefaultData.upVersion() L24-43
  ///
  /// 检查版本号，如果当前版本低于应用版本，则更新需要的默认数据。
  /// 原项目使用 Coroutine.async + onError { it.printOnDebug() } 捕获整个异步块异常；
  /// Flutter 中使用 try/catch 对应 onError 行为。
  ///
  /// **注意**: 导入方法不捕获异常，错误向上传播到此处的 try/catch。
  static Future<void> upVersion() async {
    try {
      final currentVersion = await AppConst.versionCode;
      final savedVersion = LocalConfig.versionCode;

      if (savedVersion < currentVersion) {
        AppLog().put('检测到版本升级: $savedVersion -> $currentVersion');

        // 更新 HTTP TTS（对应原项目 L27-29）
        if (LocalConfig.needUpHttpTTS) {
          AppLog().put('更新默认 HTTP TTS...');
          await importDefaultHttpTts();
        }

        // 更新 TXT 目录规则（对应原项目 L30-32）
        if (LocalConfig.needUpTxtTocRule) {
          AppLog().put('更新默认 TXT 目录规则...');
          await importDefaultTocRules();
        }

        // 更新订阅源（对应原项目 L33-35）
        if (LocalConfig.needUpRssSources) {
          AppLog().put('更新默认订阅源...');
          await importDefaultRssSources();
        }

        // 更新词典规则（对应原项目 L36-38）
        if (LocalConfig.needUpDictRule) {
          AppLog().put('更新默认词典规则...');
          await importDefaultDictRules();
        }

        // 注意：原项目 DefaultData.upVersion() 不写 LocalConfig.versionCode
        // versionCode 由 MainActivity._upVersion() 写入，避免竞态条件
        AppLog().put('版本升级数据处理完成');
      }
    } catch (e, stackTrace) {
      // 对应原项目: .onError { it.printOnDebug() }
      AppLog().put('DefaultData.upVersion 错误', error: e);
      AppLog().putDebug('DefaultData.upVersion 堆栈信息', error: stackTrace);
    }
  }

  // ==================== 导入默认数据方法 ====================

  /// 导入默认 HTTP TTS
  ///
  /// 对应原项目: DefaultData.importDefaultHttpTTS() L113-116
  ///
  /// **不捕获异常**：错误向上传播到 `upVersion` 的 try/catch（对应原项目 onError）。
  static Future<void> importDefaultHttpTts() async {
    // 删除默认数据（对应原项目 L114）
    await appDb.httpTTSDao.deleteDefault();

    // 批量插入新数据（对应原项目 L115: appDb.httpTTSDao.insert(*httpTTS.toTypedArray())）
    final data = await httpTTS;
    await appDb.httpTTSDao.insertHttpTTS(ttsList: data);
  }

  /// 导入默认 TXT 目录规则
  ///
  /// 对应原项目: DefaultData.importDefaultTocRules() L118-121
  ///
  /// **不捕获异常**：错误向上传播到 `upVersion` 的 try/catch（对应原项目 onError）。
  static Future<void> importDefaultTocRules() async {
    // 删除默认数据（对应原项目 L119）
    await appDb.txtTocRuleDao.deleteDefault();

    // 批量插入新数据（对应原项目 L120: appDb.txtTocRuleDao.insert(*txtTocRules.toTypedArray())）
    final data = await txtTocRules;
    await appDb.txtTocRuleDao.insertTxtTocRule(ruleList: data);
  }

  /// 导入默认订阅源
  ///
  /// 对应原项目: DefaultData.importDefaultRssSources() L123-126
  ///
  /// **不捕获异常**：错误向上传播到 `upVersion` 的 try/catch（对应原项目 onError）。
  static Future<void> importDefaultRssSources() async {
    // 删除默认数据（对应原项目 L124）
    await appDb.rssSourceDao.deleteDefault();

    // 批量插入新数据（对应原项目 L125: appDb.rssSourceDao.insert(*rssSources.toTypedArray())）
    final data = await rssSources;
    await appDb.rssSourceDao.insertRssSource(rssSourcesList: data);
  }

  /// 导入默认词典规则
  ///
  /// 对应原项目: DefaultData.importDefaultDictRules() L128-130
  ///
  /// **注意**: 原项目不调用 `deleteDefault()`，直接插入。
  ///
  /// **不捕获异常**：错误向上传播到 `upVersion` 的 try/catch（对应原项目 onError）。
  static Future<void> importDefaultDictRules() async {
    // 批量插入新数据（对应原项目 L129: appDb.dictRuleDao.insert(*dictRules.toTypedArray())）
    final data = await dictRules;
    await appDb.dictRuleDao.insertDictRule(dictRuleList: data);
  }
}

/// 默认订阅源的拉取结果
///
/// [errorKey] 为 null 表示成功；否则是失败原因对应的 i18n key，
/// 供界面提示确切原因（见 [DefaultData.fetchDefaultRssSources]）。
class DefaultRssFetchResult {
  /// 拉取到的订阅源（失败时为空列表）
  final List<RssSource> sources;

  /// 失败原因的 i18n key，为 null 表示无错误
  final String? errorKey;

  const DefaultRssFetchResult({required this.sources, this.errorKey});

  bool get hasError => errorKey != null;
}
