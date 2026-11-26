/// 搜索引擎建议响应解析器。
///
/// 不同引擎返回 JSON / JSONP / HTML，这里统一提取短文本候选。
library;

import 'dart:convert';

class SearchSuggestionParser {
  const SearchSuggestionParser._();

  static List<String> parse(String body, {int limit = 8}) {
    final result = <String>[];
    void addString(Object? value) {
      if (value is! String) return;
      final text = value.trim();
      if (text.isEmpty || text.length > 120 || text.contains('<')) return;
      if (!result.contains(text)) result.add(text);
    }

    void walk(Object? value, int depth) {
      if (depth > 5 || result.length >= limit) return;
      if (value is String) {
        addString(value);
      } else if (value is List) {
        for (final item in value) {
          walk(item, depth + 1);
          if (result.length >= limit) return;
        }
      } else if (value is Map) {
        // 先取常见建议字段，避免把查询词本身当成第一条建议。
        for (final key in [
          's',
          'suggestions',
          'suggestion',
          'data',
          'items',
          'result',
          'phrase',
        ]) {
          final item = value[key];
          if (item != null) walk(item, depth + 1);
          if (result.length >= limit) return;
        }
      }
    }

    try {
      walk(jsonDecode(body), 0);
    } catch (_) {
      // JSONP，如 window.baidu.sug({q:"x",p:false,s:["a","b"]});
      // 键名没有引号，不能直接 jsonDecode 整个对象；优先提取 s:[...] 数组。
      final suggestionArray = RegExp(r'\bs\s*:\s*(\[[\s\S]*?\])').firstMatch(
        body,
      );
      if (suggestionArray != null) {
        try {
          walk(jsonDecode(suggestionArray.group(1)!), 0);
        } catch (_) {}
      }
      if (result.isEmpty) {
        final start = body.indexOf(RegExp(r'[\[{]'));
        final end = body.lastIndexOf(RegExp(r'[\]}]'));
        if (start >= 0 && end > start) {
          try {
            walk(_decodeUnquotedJson(body.substring(start, end + 1)), 0);
          } catch (_) {}
        }
      }
      if (result.isEmpty) {
        for (final match in RegExp(r'query="([^"]+)"').allMatches(body)) {
          addString(match.group(1));
          if (result.length >= limit) break;
        }
      }
    }
    return result.take(limit).toList();
  }

  /// 给 JSONP 对象里未加引号的键名补引号，再按 JSON 解析。
  static Object? _decodeUnquotedJson(String text) {
    final normalized = text.replaceAllMapped(
      RegExp(r'([{,]\s*)([A-Za-z_$][\w$]*)(\s*:)'),
      (match) => '${match.group(1)}"${match.group(2)}"${match.group(3)}',
    );
    return jsonDecode(normalized);
  }
}
