/// 导入 URL 历史记录缓存（对应原项目 ACache importRecordKey）
library;

import 'dart:async';
import 'package:legava/helpers/config/app_config.dart';

/// Import URL history cache (对应原项目 ACache importRecordKey)
class ImportUrlCache {
  static const _bookSourceKey = 'bookSourceRecordKey';
  static const _rssSourceKey = 'rssSourceRecordKey';
  static const _replaceRuleKey = 'replaceRuleRecordKey';
  static const _txtTocRuleKey = 'txtTocRuleRecordKey';

  /// 获取指定 key 的缓存 URL 列表
  static List<String> getUrls(String key) {
    final prefs = AppConfig.instance.prefs;
    final value = prefs.getString(key);
    if (value == null || value.isEmpty) return [];
    return value.split(',').where((s) => s.trim().isNotEmpty).toList();
  }

  /// 添加 URL 到缓存（插入到头部，去重，最多保留20条）
  static void addUrl(String key, String url) {
    if (url.isEmpty || !AppConfig.instance.recordSearchHistory) return;
    final urls = getUrls(key);
    urls.remove(url);
    urls.insert(0, url);
    // 最多保留20条（对应原项目逻辑）
    if (urls.length > 20) urls.removeRange(20, urls.length);
    unawaited(AppConfig.instance.prefs.setString(key, urls.join(',')));
  }

  /// 从缓存中删除指定 URL
  static void removeUrl(String key, String url) {
    final urls = getUrls(key);
    urls.remove(url);
    unawaited(AppConfig.instance.prefs.setString(key, urls.join(',')));
  }

  // 书源便捷方法
  static List<String> getBookSourceUrls() => getUrls(_bookSourceKey);
  static void addBookSourceUrl(String url) => addUrl(_bookSourceKey, url);
  static void removeBookSourceUrl(String url) => removeUrl(_bookSourceKey, url);

  // 订阅源便捷方法
  static List<String> getRssSourceUrls() => getUrls(_rssSourceKey);
  static void addRssSourceUrl(String url) => addUrl(_rssSourceKey, url);
  static void removeRssSourceUrl(String url) => removeUrl(_rssSourceKey, url);

  // 替换规则便捷方法
  static List<String> getReplaceRuleUrls() => getUrls(_replaceRuleKey);
  static void addReplaceRuleUrl(String url) => addUrl(_replaceRuleKey, url);
  static void removeReplaceRuleUrl(String url) => removeUrl(_replaceRuleKey, url);

  // TXT 目录规则便捷方法
  static List<String> getTxtTocRuleUrls() => getUrls(_txtTocRuleKey);
  static void addTxtTocRuleUrl(String url) => addUrl(_txtTocRuleKey, url);
  static void removeTxtTocRuleUrl(String url) => removeUrl(_txtTocRuleKey, url);
}
