/// 订阅源扩展方法
///
/// 对应原项目: io.legado.app.help.source.RssSourceExtensions.kt
///
/// 提供排序 URL 解析、缓存管理等功能
library;

import '../../data/entities/rss_source.dart';
import '../../utils/a_cache.dart';
import '../../utils/md5_utils.dart';
import '../../utils/network_utils.dart';
import '../../constants/app_pattern.dart'; // AppPattern

/// 订阅源扩展类
class RssSourceExtensions {
  /// 文件缓存实例（对应原项目: private val aCache by lazy { ACache.get("rssSortUrl") }）
  static ACache? _aCache;

  /// 获取 ACache 实例
  static Future<ACache> _getCache() async {
    _aCache ??= await ACache.get(cacheName: 'rssSortUrl');
    return _aCache!;
  }

  /// 获取排序 URL 缓存键（使用 MD5）
  ///
  /// 对应原项目: private fun RssSource.getSortUrlsKey(): String {
  ///   return MD5Utils.md5Encode(sourceUrl + sortUrl)
  /// }
  ///
  /// 注意: Kotlin 中 `sourceUrl + sortUrl`，当 sortUrl 为 null 时，
  /// 字符串拼接会得到 "sourceUrlnull"。Dart 的字符串插值行为一致。
  static String _getSortUrlsKey(RssSource source) {
    return MD5Utils.md5Encode('${source.sourceUrl}${source.sortUrl}');
  }

  /// 解析排序 URL
  ///
  /// 对应原项目:
  /// ```kotlin
  /// suspend fun RssSource.sortUrls(): List<Pair<String, String>> {
  ///     return arrayListOf<Pair<String, String>>().apply {
  ///         val sortUrlsKey = getSortUrlsKey()
  ///         withContext(Dispatchers.IO) {
  ///             kotlin.runCatching {
  ///                 var str = sortUrl
  ///                 if (sortUrl?.startsWith("<js>", false) == true
  ///                     || sortUrl?.startsWith("@js:", false) == true
  ///                 ) {
  ///                     str = aCache.getAsString(sortUrlsKey)
  ///                     if (str.isNullOrBlank()) {
  ///                         val jsStr = if (sortUrl!!.startsWith("@")) {
  ///                             sortUrl!!.substring(4)
  ///                         } else {
  ///                             sortUrl!!.substring(4, sortUrl!!.lastIndexOf("<"))
  ///                         }
  ///                         str = runScriptWithContext {
  ///                             evalJS(jsStr).toString()
  ///                         }
  ///                         aCache.put(sortUrlsKey, str)
  ///                     }
  ///                 }
  ///                 str?.split("(&&|\n)+".toRegex())?.forEach { sort ->
  ///                     val name = sort.substringBefore("::")
  ///                     val url = sort.substringAfter("::", "")
  ///                     if (url.isNotEmpty()) {
  ///                         if (url.startsWith("{{")) {
  ///                             add(Pair(name, url))
  ///                         } else {
  ///                             add(Pair(name, NetworkUtils.getAbsoluteURL(sourceUrl, url)))
  ///                         }
  ///                     }
  ///                 }
  ///                 if (isEmpty()) {
  ///                     add(Pair("", sourceUrl))
  ///                 }
  ///             }
  ///         }
  ///     }
  /// }
  /// ```
  ///
  /// 关键点:
  /// - 使用 `runCatching` 语义：异常被吞掉，返回已构建的列表（可能为空）
  /// - 默认项 `Pair("", sourceUrl)` 在 `runCatching` 内部，仅当无异常且列表为空时添加
  /// - 缓存写入无条件执行（对应原项目 `aCache.put(sortUrlsKey, str)`）
  /// - 不跳过空字符串分割项（对应原项目无 `part.trim().isEmpty` 判断）
  ///
  /// [source] 订阅源对象
  /// [jsExecutor] JS 执行器（对应原项目 runScriptWithContext { evalJS(jsStr).toString() }）
  static Future<List<MapEntry<String, String>>> sortUrls(
    RssSource source, {
    Future<String> Function(String js)? jsExecutor,
  }) async {
    final result = <MapEntry<String, String>>[];

    final cacheKey = _getSortUrlsKey(source);

    // 对应原项目: kotlin.runCatching { ... }
    // 异常被吞掉，返回已构建的 result（可能为空列表）
    try {
      var str = source.sortUrl;

      // 如果是 JS，执行 JS 获取规则
      if (str != null &&
          (str.startsWith('<js>') || str.startsWith('@js:'))) {
        // 从文件缓存读取（对应原项目: aCache.getAsString(sortUrlsKey)）
        final cache = await _getCache();
        final cachedStr = await cache.getAsString(cacheKey);

        // 对应原项目: if (str.isNullOrBlank())
        if (cachedStr == null || cachedStr.trim().isEmpty) {
          if (jsExecutor != null) {
            // 对应原项目: 提取 JS 字符串
            final jsStr = str.startsWith('@')
                ? str.substring(4)
                : str.substring(4, str.lastIndexOf('<'));

            // 对应原项目: str = runScriptWithContext { evalJS(jsStr).toString() }
            // 异常会向上传播到外层 runCatching
            str = await jsExecutor(jsStr);

            // 对应原项目: aCache.put(sortUrlsKey, str)
            // 无条件写入缓存
            await cache.put(cacheKey, str);
          }
        } else {
          str = cachedStr;
        }
      }

      // 对应原项目: str?.split("(&&|\n)+".toRegex())?.forEach { sort -> ... }
      if (str != null) {
        final parts = str.split(AppPattern.exploreKindSplitRegex);
        for (final sort in parts) {
          // 对应原项目: val name = sort.substringBefore("::")
          final name = _substringBefore(sort, '::');
          // 对应原项目: val url = sort.substringAfter("::", "")
          final url = _substringAfter(sort, '::', '');

          // 对应原项目: if (url.isNotEmpty())
          if (url.isNotEmpty) {
            if (url.startsWith('{{')) {
              // 对应原项目: add(Pair(name, url))
              result.add(MapEntry(name, url));
            } else {
              // 对应原项目: add(Pair(name, NetworkUtils.getAbsoluteURL(sourceUrl, url)))
              result.add(MapEntry(name, NetworkUtils.getAbsoluteURL(
                source.sourceUrl,
                url,
              )));
            }
          }
        }
      }

      // 对应原项目: if (isEmpty()) { add(Pair("", sourceUrl)) }
      if (result.isEmpty) {
        result.add(MapEntry('', source.sourceUrl));
      }
    } catch (e) {
      // 对应原项目: kotlin.runCatching 吞掉异常
      // 返回已构建的 result（可能为空列表，也可能包含部分项）
    }

    return result;
  }

  /// 清除排序缓存
  ///
  /// 对应原项目:
  /// ```kotlin
  /// suspend fun RssSource.removeSortCache() {
  ///     withContext(Dispatchers.IO) {
  ///         aCache.remove(getSortUrlsKey())
  ///     }
  /// }
  /// ```
  ///
  /// [source] 订阅源对象
  static Future<void> removeSortCache(RssSource source) async {
    final cacheKey = _getSortUrlsKey(source);
    final cache = await _getCache();
    await cache.remove(cacheKey);
  }

  // ==================== 内部方法 ====================

  /// 获取分隔符之前的部分
  ///
  /// 对应原项目: String.substringBefore(separator)
  static String _substringBefore(String str, String separator) {
    final index = str.indexOf(separator);
    return index == -1 ? str : str.substring(0, index);
  }

  /// 获取分隔符之后的部分，如果没有则返回 defaultValue
  ///
  /// 对应原项目: String.substringAfter(separator, defaultValue)
  static String _substringAfter(
    String str,
    String separator,
    String defaultValue,
  ) {
    final index = str.indexOf(separator);
    return index == -1 ? defaultValue : str.substring(index + separator.length);
  }
}
