/// 书籍封面管理 - 对应原 Android 项目的 BookCover.kt
///
/// 负责：
/// - 默认封面管理
/// - 封面加载配置
/// - 封面缓存
library;

import 'dart:io';
import 'dart:convert'; // jsonDecode
import '../utils/json_extensions.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import '../data/app_database.dart'; // appDb
import '../data/entities/cache.dart';
import '../data/entities/book.dart'; // Book
import '../models/analyze_rule/analyze_url.dart'; // AnalyzeUrl
import '../models/analyze_rule/analyze_rule_tool.dart'; // AnalyzeRule
import '../helpers/cache_manager.dart'; // cacheGet, cachePut, cacheDelete
import '../helpers/default_data.dart'; // DefaultData

/// 封面规则数据类（对应原项目的 data class CoverRule）
///
/// 用于定义封面搜索和加载规则
class CoverRule {
  /// 是否启用
  bool enable;

  /// 搜索 URL
  String searchUrl;

  /// 封面提取规则
  String coverRule;

  /// 并发率限制
  String? concurrentRate;

  /// 登录 URL
  String? loginUrl;

  /// 登录 UI 配置
  String? loginUi;

  /// 请求头
  String? header;

  /// JS 库
  String? jsLib;

  /// 是否启用 Cookie Jar
  bool? enabledCookieJar;

  CoverRule({
    this.enable = true,
    required this.searchUrl,
    required this.coverRule,
    this.concurrentRate,
    this.loginUrl,
    this.loginUi,
    this.header,
    this.jsLib,
    this.enabledCookieJar = false,
  });

  /// 从 JSON 创建实例
  factory CoverRule.fromJson(Map<String, dynamic> json) {
    return CoverRule(
      enable: json['enable'] ?? true,
      searchUrl: json['searchUrl'] ?? '',
      coverRule: json['coverRule'] ?? '',
      concurrentRate: json['concurrentRate'],
      loginUrl: json['loginUrl'],
      loginUi: json['loginUi'],
      header: json['header'],
      jsLib: json['jsLib'],
      enabledCookieJar: json['enabledCookieJar'] ?? false,
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'enable': enable,
      'searchUrl': searchUrl,
      'coverRule': coverRule,
      'concurrentRate': concurrentRate,
      'loginUrl': loginUrl,
      'loginUi': loginUi,
      'header': header,
      'jsLib': jsLib,
      'enabledCookieJar': enabledCookieJar,
    };
  }

  /// 获取标签（对应原项目的 getTag()）
  String getTag() => searchUrl;

  /// 获取键（对应原项目的 getKey()）
  String getKey() => searchUrl;
}

/// 书籍封面管理器
class BookCover {
  /// 封面规则配置键
  static const String coverRuleConfigKey = 'legadoCoverRuleConfig';

  /// 配置文件名
  static const String configFileName = 'coverRule.json';

  /// 是否绘制书名
  static bool drawBookName = true;

  /// 是否绘制作者
  static bool drawBookAuthor = true;

  /// 默认封面路径
  static String? _defaultCoverPath;

  /// 初始化
  static Future<void> init() async {
    await _loadConfig();
  }

  /// 加载配置
  static Future<void> _loadConfig() async {
    final cacheDao = appDb.cacheDao;
    // 从缓存加载配置
    final cache = await cacheDao.get(coverRuleConfigKey);

    if (cache != null &&
        cache.value.value != null &&
        cache.value.value!.isNotEmpty) {
      try {
        // 使用 JsonExtensions.parseJson()
        final config = JsonExtensions.parseJson(cache.value.value!);
        if (config != null) {
          drawBookName = JsonExtensions.getBool(
            config,
            'drawBookName',
            defaultValue: true,
          );
          drawBookAuthor = JsonExtensions.getBool(
            config,
            'drawBookAuthor',
            defaultValue: true,
          );
          _defaultCoverPath = JsonExtensions.getString(
            config,
            'defaultCover',
            defaultValue: '',
          );
          if (_defaultCoverPath!.isEmpty) _defaultCoverPath = null;
        }
      } catch (e) {
        print('❌ 加载封面配置失败: $e');
      }
    }
  }

  /// 保存配置
  static Future<void> saveConfig() async {
    final cacheDao = appDb.cacheDao;
    final config = {
      'drawBookName': drawBookName,
      'drawBookAuthor': drawBookAuthor,
      'defaultCover': _defaultCoverPath,
    };

    // 使用 JsonExtensions.encodeCompact()
    await cacheDao.insert(
      cache: Cache(
        key: coverRuleConfigKey,
        value: JsonExtensions.encodeCompact(config),
        deadline: 0,
      ).toCompanion(),
    );
  }

  /// 保存封面规则（对应原项目的 fun saveCoverRule(json: String)）
  ///
  /// [json] JSON 字符串格式的封面规则配置
  static Future<void> saveCoverRule(String json) async {
    try {
      final config = JsonExtensions.parseJson(json);
      if (config == null) {
        print('BookCover.saveCoverRule - 解析配置失败');
        return;
      }

      drawBookName = JsonExtensions.getBool(
        config,
        'drawBookName',
        defaultValue: true,
      );
      drawBookAuthor = JsonExtensions.getBool(
        config,
        'drawBookAuthor',
        defaultValue: true,
      );
      _defaultCoverPath = JsonExtensions.getString(
        config,
        'defaultCover',
        defaultValue: '',
      );
      if (_defaultCoverPath!.isEmpty) _defaultCoverPath = null;

      // 保存到缓存
      await saveConfig();

      print('BookCover.saveCoverRule - 封面规则已保存');
    } catch (e) {
      print('BookCover.saveCoverRule - 保存封面规则出错: $e');
    }
  }

  /// 获取配置（对应原项目的 getConfig）
  static Map<String, dynamic>? getConfig() {
    return {
      'drawBookName': drawBookName,
      'drawBookAuthor': drawBookAuthor,
      'defaultCover': _defaultCoverPath,
    };
  }

  /// 更新默认封面
  static Future<void> updateDefaultCover(String? path) async {
    _defaultCoverPath = path;
    await saveConfig();
  }

  /// 获取默认封面 Widget
  static Widget getDefaultCoverWidget({
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        image: _defaultCoverPath != null && _defaultCoverPath!.isNotEmpty
            ? DecorationImage(
                image: FileImage(File(_defaultCoverPath!)),
                fit: fit,
              )
            : null,
      ),
      child: _defaultCoverPath == null || _defaultCoverPath!.isEmpty
          ? Icon(
              Icons.book,
              size: width != null ? width * 0.5 : 50,
              color: Colors.grey[600],
            )
          : null,
    );
  }

  /// 加载封面（返回 ImageProvider）
  static ImageProvider loadCover(String? path, {bool loadOnlyWifi = false}) {
    // 如果路径为空，返回默认封面
    if (path == null || path.isEmpty) {
      return _getDefaultImageProvider();
    }

    // 如果是本地文件
    if (path.startsWith('/')) {
      return FileImage(File(path));
    }

    // 如果是网络图片
    if (path.startsWith('http://') || path.startsWith('https://')) {
      // 使用 cached_network_image（对应原项目的 Glide/Coin 图片加载）
      return CachedNetworkImageProvider(
        path,
        // 可选：配置缓存策略
        // maxWidthDiskCache: 800,  // 限制磁盘缓存最大宽度
        // maxHeightDiskCache: 1200, // 限制磁盘缓存最大高度
      );
    }

    // 其他情况，尝试作为资产图片
    return AssetImage(path);
  }

  /// 获取默认 ImageProvider
  static ImageProvider _getDefaultImageProvider() {
    if (_defaultCoverPath != null && _defaultCoverPath!.isNotEmpty) {
      return FileImage(File(_defaultCoverPath!));
    }

    // 返回占位图
    return const AssetImage('assets/images/placeholder_cover.png');
  }

  /// 清除封面缓存（对应原项目的 clearCache）
  static Future<void> clearCache() async {
    try {
      // 清除 cached_network_image 的磁盘缓存
      await DefaultCacheManager().emptyCache();
      print('BookCover.clearCache - 图片缓存已清除');
    } catch (e) {
      print('BookCover.clearCache - 清除缓存失败: $e');
    }
  }

  /// 预加载封面（对应原项目的 preloadCover）
  ///
  /// [path] 图片路径
  /// [context] BuildContext（用于 precacheImage）
  static Future<void> preloadCover(String? path, BuildContext? context) async {
    if (path == null || path.isEmpty) return;

    try {
      // 如果是网络图片，预加载到缓存
      if (path.startsWith('http://') || path.startsWith('https://')) {
        final imageProvider = CachedNetworkImageProvider(path);

        if (context != null) {
          // 使用 precacheImage 预加载到内存缓存
          await precacheImage(imageProvider, context);
          print('BookCover.preloadCover - 封面已预加载: $path');
        } else {
          // 没有 context 时，直接访问以触发缓存
          await imageProvider.evict();
          print('BookCover.preloadCover - 封面缓存已触发: $path');
        }
      }
    } catch (e) {
      print('BookCover.preloadCover - 预加载失败: $e');
    }
  }

  /// 搜索封面（对应原项目 BookCover.searchCover Line 214-232）
  ///
  /// 使用封面规则配置搜索书籍封面
  ///
  /// [book] 书籍对象
  /// 返回: 封面 URL，如果未找到则返回 null
  static Future<String?> searchCover(Book book) async {
    try {
      // 1. 获取封面规则配置（对应原项目 Line 215）
      final config = await getCoverRule();
      if (!config.enable ||
          config.searchUrl.isEmpty ||
          config.coverRule.isEmpty) {
        print('BookCover.searchCover - 封面规则未启用或配置不完整');
        return null;
      }

      // 2. 创建 AnalyzeUrl 并发起请求（对应原项目 Line 219-226）
      final analyzeUrl = AnalyzeUrl(
        mUrl: config.searchUrl,
        key: book.name,
        source: config,
      );

      final response = await analyzeUrl.getStrResponseAwait();

      // 3. 创建 AnalyzeRule 并解析封面 URL（对应原项目 Line 227-231）
      final analyzeRule = AnalyzeRule(ruleData: book);
      analyzeRule.setContent(response.body);
      analyzeRule.setRedirectUrl(response.url);

      final coverUrl = analyzeRule.getString(config.coverRule, isUrl: true);

      if (coverUrl.isNotEmpty) {
        print('BookCover.searchCover - 找到封面: $coverUrl');
        return coverUrl;
      }

      print('BookCover.searchCover - 未找到封面');
      return null;
    } catch (e) {
      print('BookCover.searchCover - 搜索封面失败: $e');
      return null;
    }
  }

  /// 获取封面规则（对应原项目 getCoverRule Line 205-207）
  ///
  /// **返回值**：
  /// - 如果缓存中有配置，返回缓存的配置
  /// - 否则返回默认配置（从 assets/defaultData/coverRule.json 加载）
  static Future<CoverRule> getCoverRule() async {
    final config = await getCoverRuleConfig();
    return config ?? await DefaultData.coverRule;
  }

  /// 获取封面规则配置（对应原项目 getConfig Line 209-212）
  ///
  /// 从 CacheManager 获取封面规则配置
  ///
  /// **返回值**：
  /// - 如果缓存中存在有效配置，返回 CoverRule 对象
  /// - 否则返回 null
  static Future<CoverRule?> getCoverRuleConfig() async {
    try {
      // 从 CacheManager 获取 JSON 字符串（对应原项目 CacheManager.get(coverRuleConfigKey)）
      final jsonStr = await cacheGet(coverRuleConfigKey);

      if (jsonStr == null || jsonStr.isEmpty) {
        return null;
      }

      // 解析 JSON（对应原项目 GSON.fromJsonObject<CoverRule>(json).getOrNull()）
      final jsonMap = jsonDecode(jsonStr) as Map<String, dynamic>;
      return CoverRule.fromJson(jsonMap);
    } catch (e) {
      print('BookCover.getCoverRuleConfig - 获取配置失败: $e');
      return null;
    }
  }

  /// 保存封面规则（对应原项目 saveCoverRule Line 234-237）
  ///
  /// [config] 封面规则对象
  static Future<void> saveCoverRuleObj(CoverRule config) async {
    // 转换为 JSON（对应原项目 GSON.toJson(config)）
    final json = JsonExtensions.encode(config.toJson());
    await saveCoverRule(json);
  }

  /// 删除封面规则（对应原项目 delCoverRule Line 243-245）
  static Future<void> delCoverRule() async {
    // 从 CacheManager 删除（对应原项目 CacheManager.delete(coverRuleConfigKey)）
    await cacheDelete(coverRuleConfigKey);
    print('BookCover.delCoverRule - 封面规则已删除');
  }
}
