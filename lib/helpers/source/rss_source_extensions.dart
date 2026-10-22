/// 订阅源扩展方法
///
/// 对应原项目: io.legado.app.help.source.RssSourceExtensions.kt
///
/// 提供排序 URL 解析、缓存管理等功能
library;

import '../../data/entities/rss_source.dart';
import '../../utils/a_cache.dart';
import '../../utils/md5_utils.dart';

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
  /// 分隔符（对应上游 `Regex("(?:&&|\\r?\\n)+")`）
  ///
  /// 必须吞掉 `\r`：CRLF 的源按 `(&&|\n)+` 切会留下 `\r` 尾巴。
  static final RegExp _sortSeparator = RegExp(r'(?:&&|\r?\n)+');

  /// JS 前缀（对应上游 jsPrefix / jsTagPrefix）
  static const String _jsPrefix = '@js:';
  static const String _jsTagPrefix = '<js>';
  static const String _jsTagSuffix = '</js>';

  /// 判断是否为分类脚本
  static bool _isRssSortScript(String? sortUrl) {
    if (sortUrl == null) return false;
    return sortUrl.startsWith(_jsPrefix) || sortUrl.startsWith(_jsTagPrefix);
  }

  /// 提取分类脚本（对应上游 extractRssSortScript）
  ///
  /// 关键：`<js>` 形式要按 `</js>` 收尾。早期按 `lastIndexOf('<')`
  /// 截断，脚本里出现 `<` 比较符（如 `i<10`）时会被切掉一大段。
  static String? extractRssSortScript(String sortUrl) {
    if (sortUrl.startsWith(_jsPrefix)) {
      final script = sortUrl.substring(_jsPrefix.length);
      return script.trim().isEmpty ? null : script;
    }
    if (sortUrl.startsWith(_jsTagPrefix)) {
      final closeIndex = sortUrl.lastIndexOf(_jsTagSuffix);
      if (closeIndex < _jsTagPrefix.length) return null;
      final script = sortUrl.substring(_jsTagPrefix.length, closeIndex);
      return script.trim().isEmpty ? null : script;
    }
    return null;
  }

  /// 解析分类列表（对应上游 parseRssSortUrls）
  ///
  /// 上游不再对分类 URL 做 `getAbsoluteURL` / `{{` 特判，
  /// 只 trim 后原样返回，空则给默认项 `("", sourceUrl)`。
  static List<MapEntry<String, String>> parseRssSortUrls(
    String? value,
    String sourceUrl,
  ) {
    final entries = <MapEntry<String, String>>[];
    for (final item in (value ?? '').split(_sortSeparator)) {
      final url = _substringAfter(item, '::', '').trim();
      if (url.isEmpty) continue;
      entries.add(MapEntry(_substringBefore(item, '::').trim(), url));
    }
    // 默认项在「解析」里，不在 try 里：上游异常时也保证至少有一项
    if (entries.isEmpty) {
      entries.add(MapEntry('', sourceUrl));
    }
    return entries;
  }

  static Future<List<MapEntry<String, String>>> sortUrls(
    RssSource source, {
    Future<String?> Function(String js)? jsExecutor,
  }) async {
    final configuredSortUrl = source.sortUrl;
    final cacheKey = _getSortUrlsKey(source);

    // 分类脚本的缓存结果（对应上游 aCache.getAsString，仅脚本形式读缓存）
    String? cachedResult;
    if (_isRssSortScript(configuredSortUrl)) {
      try {
        cachedResult = await (await _getCache()).getAsString(cacheKey);
      } catch (_) {
        cachedResult = null;
      }
    }

    // 求值解析出的脚本（对应上游 resolveRssSortUrls）
    String? resolved;
    try {
      if (_isRssSortScript(configuredSortUrl)) {
        final script = extractRssSortScript(configuredSortUrl!);
        if (script != null) {
          final cached = cachedResult;
          if (cached != null && cached.trim().isNotEmpty) {
            resolved = cached;
          } else if (jsExecutor != null) {
            final evaluated = await jsExecutor(script);
            if (evaluated != null && evaluated.trim().isNotEmpty) {
              resolved = evaluated;
            }
          }
        }
      } else {
        resolved = configuredSortUrl;
      }
    } catch (_) {
      resolved = null;
    }

    // 脚本结果非空才写缓存（对应上游 `takeIf { isNotBlank() }`）
    if ((cachedResult == null || cachedResult.trim().isEmpty) &&
        resolved != null &&
        resolved.trim().isNotEmpty &&
        _isRssSortScript(configuredSortUrl)) {
      try {
        await (await _getCache()).put(cacheKey, resolved);
      } catch (_) {}
    }

    return parseRssSortUrls(resolved, source.sourceUrl);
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
