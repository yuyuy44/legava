/// RSS 源扩展方法
///
/// 对应原项目: io.legado.app.help.source.RssSourceExtensions.kt
///
/// 提供排序 URL 解析、缓存管理等功能
library;

import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../../data/entities/rss_source.dart';
import '../../utils/a_cache.dart';
import '../../utils/network_utils.dart';

/// RSS 源扩展类
class RssSourceExtensions {
  /// 内存缓存：排序 URL（Flutter 额外优化，提高性能）
  static final Map<String, List<MapEntry<String, String>>> _sortUrlsCache = {};

  /// 文件缓存键前缀
  static const String _cachePrefix = 'rssSortUrl_';

  /// 文件缓存实例（对应原项目: ACache.get("rssSortUrl")）
  static ACache? _aCache;

  /// 获取 ACache 实例
  static Future<ACache> _getCache() async {
    _aCache ??= await ACache.get(cacheName: 'rssSortUrl');
    return _aCache!;
  }

  /// 获取排序 URL 缓存键（使用 MD5）
  static String _getSortUrlsKey(RssSource source) {
    final input = '${source.sourceUrl}${source.sortUrl ?? ''}';
    final bytes = utf8.encode(input);
    final digest = md5.convert(bytes);
    return digest.toString();
  }

  /// 解析排序 URL
  ///
  /// 对应原项目: suspend fun RssSource.sortUrls(): List< Pair< String, String > >
  ///
  /// [source] RSS 源对象
  /// [jsExecutor] JS 执行器（用于执行 JS）
  static Future<List<MapEntry<String, String>>> sortUrls(
    RssSource source, {
    Future<String> Function(String js)? jsExecutor,
  }) async {
    final result = <MapEntry<String, String>>[];

    final cacheKey = _getSortUrlsKey(source);

    // 检查内存缓存
    if (_sortUrlsCache.containsKey(cacheKey)) {
      return _sortUrlsCache[cacheKey]!;
    }

    try {
      var sortUrl = source.sortUrl;

      // 如果是 JS，执行 JS 获取规则
      if (sortUrl != null &&
          (sortUrl.startsWith('<js>') || sortUrl.startsWith('@js:'))) {
        // 从文件缓存读取（对应原项目: aCache.getAsString()）
        final cache = await _getCache();
        final cachedStr = await cache.getAsString('$_cachePrefix$cacheKey');

        if (cachedStr != null && cachedStr.isNotEmpty) {
          sortUrl = cachedStr;
        } else if (jsExecutor != null) {
          // 执行 JS
          final jsStr = sortUrl.startsWith('@')
              ? sortUrl.substring(4)
              : sortUrl.substring(4, sortUrl.lastIndexOf('<'));

          try {
            sortUrl = await jsExecutor(jsStr);

            // 保存到文件缓存（对应原项目: aCache.put()）
            if (sortUrl.isNotEmpty) {
              await cache.put('$_cachePrefix$cacheKey', sortUrl);
            }
          } catch (e) {
            // JS 执行失败，使用原始 URL
            sortUrl = source.sourceUrl;
          }
        } else {
          // 没有 JS 执行器，使用原始 URL
          sortUrl = source.sourceUrl;
        }
      }

      // 解析排序 URL 字符串
      if (sortUrl != null && sortUrl.isNotEmpty) {
        // 按 && 或换行符分割
        final parts = sortUrl.split(RegExp(r'(&&|\n)+'));

        for (final part in parts) {
          if (part.trim().isEmpty) continue;

          final name = _substringBefore(part, '::');
          final url = _substringAfter(part, '::', '');

          if (url.isNotEmpty) {
            if (url.startsWith('{{')) {
              // 模板 URL，直接添加
              result.add(MapEntry(name, url));
            } else {
              // 普通 URL，转换为绝对 URL
              final absoluteUrl = NetworkUtils.getAbsoluteURL(
                source.sourceUrl,
                url,
              );
              result.add(MapEntry(name, absoluteUrl));
            }
          }
        }
      }

      // 如果结果为空，添加默认项
      if (result.isEmpty) {
        result.add(MapEntry('', source.sourceUrl));
      }

      // 存入内存缓存
      _sortUrlsCache[cacheKey] = result;

      return result;
    } catch (e) {
      // 发生错误，返回默认项
      return [MapEntry('', source.sourceUrl)];
    }
  }

  /// 清除排序缓存
  ///
  /// 对应原项目: suspend fun RssSource.removeSortCache()
  ///
  /// [source] RSS 源对象
  static Future<void> removeSortCache(RssSource source) async {
    final cacheKey = _getSortUrlsKey(source);

    // 清除内存缓存（Flutter 额外优化）
    _sortUrlsCache.remove(cacheKey);

    // 清除文件缓存（对应原项目: aCache.remove()）
    final cache = await _getCache();
    await cache.remove('$_cachePrefix$cacheKey');
  }

  // ==================== 内部方法 ====================

  /// 获取分隔符之前的部分
  static String _substringBefore(String str, String separator) {
    final index = str.indexOf(separator);
    return index == -1 ? str : str.substring(0, index);
  }

  /// 获取分隔符之后的部分，如果没有则返回 defaultValue
  static String _substringAfter(
    String str,
    String separator,
    String defaultValue,
  ) {
    final index = str.indexOf(separator);
    return index == -1 ? defaultValue : str.substring(index + separator.length);
  }
}
