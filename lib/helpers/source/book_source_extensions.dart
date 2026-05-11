/// BookSource 扩展方法 - 对应原 Android 项目的 BookSourceExtensions.kt
///
/// 提供发现页分类解析等辅助功能
library;

import 'dart:convert';
import 'package:crypto/crypto.dart'; // MD5
import '../../data/entities/book_source.dart';
import '../../data/entities/rule/explore_kind.dart';
import '../../utils/a_cache.dart'; // ACache
import '../../utils/js_engine/js_engine_manager.dart'; // JsEngineManager

/// BookSource 扩展
extension BookSourceExtensions on BookSource {
  /// 发现页分类缓存（对应原项目 exploreKindsMap）
  static final _exploreKindsCache = <String, List<ExploreKind>>{};

  /// ACache 实例（对应原项目 aCache）- 延迟初始化
  static ACache? _aCache;

  /// 获取 ACache 实例
  static Future<ACache> _getACache() async {
    _aCache ??= await ACache.get(cacheName: 'explore');
    return _aCache!;
  }

  /// 获取探索分类的缓存键（对应原项目 getExploreKindsKey Line 29-31）
  String _getExploreKindsKey() {
    // 使用 MD5(bookSourceUrl + exploreUrl) 作为 key
    final input = '$bookSourceUrl$exploreUrl';
    final bytes = utf8.encode(input);
    final digest = md5.convert(bytes);
    return digest.toString();
  }

  /// 获取发现页分类列表
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 41-89 (exploreKinds 函数)
  ///
  /// 返回: 分类列表
  Future<List<ExploreKind>> exploreKinds() async {
    final exploreKindsKey = _getExploreKindsKey();

    // 1. 检查内存缓存（对应原项目 Line 43）
    if (_exploreKindsCache.containsKey(exploreKindsKey)) {
      return _exploreKindsCache[exploreKindsKey]!;
    }

    final exploreUrl = this.exploreUrl;
    if (exploreUrl == null || exploreUrl.isEmpty) {
      return [];
    }

    try {
      var ruleStr = exploreUrl;

      // 2. 检查是否为 JS 脚本格式（对应原项目 Line 55-70）
      if (exploreUrl.toLowerCase().startsWith('<js>') ||
          exploreUrl.toLowerCase().startsWith('@js:')) {
        // 从 ACache 获取缓存（对应原项目 Line 58）
        final aCache = await _getACache();
        String? cachedRuleStr = await aCache.getAsString(exploreKindsKey);

        if (cachedRuleStr == null || cachedRuleStr.isEmpty) {
          // 执行 JS 脚本（对应原项目 Line 60-68）
          final jsStr = exploreUrl.startsWith('@')
              ? exploreUrl.substring(4)
              : exploreUrl.substring(4, exploreUrl.lastIndexOf('<'));

          // 使用 JsEngineManager 执行 JS
          final manager = await JsEngineManager.create();
          final engine = manager.createEngine('explore_$bookSourceUrl');
          final result = engine.evaluate(jsStr);
          ruleStr = result.stringResult.trim();
          await manager.dispose();

          // 保存到 ACache（对应原项目 Line 68）
          await aCache.put(exploreKindsKey, ruleStr);
        } else {
          ruleStr = cachedRuleStr;
        }
      }

      // 3. 解析分类（对应原项目 Line 71-80）
      final kinds = <ExploreKind>[];

      if (_isJsonArray(ruleStr)) {
        // JSON 数组格式
        final List<dynamic> jsonList = jsonDecode(ruleStr);
        for (final item in jsonList) {
          if (item is Map<String, dynamic>) {
            kinds.add(ExploreKind.fromJson(item));
          } else if (item is String) {
            kinds.add(ExploreKind(title: item));
          }
        }
      } else {
        // 字符串格式：title1::url1&&title2::url2
        final kindStrs = ruleStr.split(RegExp(r'(&&|\n)+'));
        for (final kindStr in kindStrs) {
          if (kindStr.isEmpty) continue;

          final kindCfg = kindStr.split('::');
          final title = kindCfg.first;
          final url = kindCfg.length > 1 ? kindCfg[1] : null;
          kinds.add(ExploreKind(title: title, url: url));
        }
      }

      // 4. 保存到内存缓存（对应原项目 Line 86）
      _exploreKindsCache[exploreKindsKey] = kinds;

      return kinds;
    } catch (e) {
      print('解析发现页分类失败: $e');
      // 添加错误分类（对应原项目 Line 82）
      final errorKinds = [ExploreKind(title: 'ERROR:$e', url: e.toString())];
      _exploreKindsCache[exploreKindsKey] = errorKinds;
      return errorKinds;
    }
  }

  /// 获取发现页分类的 JSON 格式
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 107-112 (exploreKindsJson 函数)
  ///
  /// 返回: JSON 字符串
  Future<String> exploreKindsJson() async {
    final exploreKindsKey = _getExploreKindsKey();

    // 1. 从 ACache 获取（对应原项目 Line 109）
    final aCache = await _getACache();
    final cachedStr = await aCache.getAsString(exploreKindsKey);

    if (cachedStr != null && cachedStr.isNotEmpty && _isJsonArray(cachedStr)) {
      return cachedStr;
    }

    // 2. 如果 exploreUrl 本身就是 JSON 数组，直接返回（对应原项目 Line 110）
    final exploreUrl = this.exploreUrl;
    if (exploreUrl != null &&
        exploreUrl.isNotEmpty &&
        _isJsonArray(exploreUrl)) {
      return exploreUrl;
    }

    return '';
  }

  /// 清除发现页分类缓存
  ///
  /// 对应原项目: BookSourceExtensions.kt Line 99-105 (clearExploreKindsCache 函数)
  Future<void> clearExploreKindsCache() async {
    final exploreKindsKey = _getExploreKindsKey();

    // 1. 清除 ACache 缓存（对应原项目 Line 102）
    final aCache = await _getACache();
    await aCache.remove(exploreKindsKey);

    // 2. 清除内存缓存（对应原项目 Line 103）
    _exploreKindsCache.remove(exploreKindsKey);

    print('已清除发现页分类缓存: $bookSourceUrl');
  }

  /// 判断字符串是否为 JSON 数组
  static bool _isJsonArray(String str) {
    if (str.isEmpty) {
      return false;
    }

    try {
      final decoded = jsonDecode(str);
      return decoded is List;
    } catch (e) {
      return false;
    }
  }
}
