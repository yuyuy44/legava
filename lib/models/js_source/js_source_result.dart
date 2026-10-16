/// JS 单文件书源返回值解析 - 对应原项目 model/jsSource 结果系列
///
/// JS 函数返回 camelCase JSON 文本，这里统一转换为 legava 实体：
/// - 书籍列表 → `List<SearchBook>`（search / explore）
/// - 书籍详情 → `Book`（getBookInfo）
/// - 章节列表 → `List<BookChapter>`（getChapters）
/// - 正文 → `String`（getContent，兼容 {content} 包装）
library;

import 'dart:convert';

import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/search_book.dart';
import '../../exceptions/no_stack_trace_exception.dart';
import '../../utils/json_utils.dart';

/// JS 返回值解析
class JsSourceResult {
  /// 书籍列表字段别名（JS 书源常用简写 → legava 实体键名）
  static const Map<String, String> _bookKeyAliases = {
    'lastChapter': 'latestChapterTitle',
    'lastChapterTime': 'latestChapterTime',
  };

  /// 解析书籍列表（对应上游 search/explore 结果）
  static List<SearchBook> parseBooks(String? json) {
    final list = _decodeList(json);
    if (list == null) return const [];
    return list
        .whereType<Map>()
        .map((item) => SearchBook.fromJson(
              _normalizeBookKeys(Map<String, dynamic>.from(item)),
            ))
        .toList();
  }

  /// 归一化书籍字段键：别名转正 + camelToSnake
  static Map<String, dynamic> _normalizeBookKeys(Map<String, dynamic> json) {
    final result = <String, dynamic>{};
    json.forEach((key, value) {
      result[_bookKeyAliases[key] ?? key] = value;
    });
    return JsonUtils.camelToSnakeKeys(result);
  }

  /// 解析书籍详情（对应上游 getBookInfo 结果）
  ///
  /// JS 返回的书籍对象合并到调用方传入的 [book] 上，保留
  /// bookUrl/origin 等调用方上下文（对应上游 mergeBookInfo）。
  static Book parseBookInfo(String? json, Book book) {
    final obj = _decodeObject(json);
    if (obj == null) return book;
    final merged = Map<String, dynamic>.from(book.toJson())
      ..addAll(JsonUtils.camelToSnakeKeys(obj));
    // JS 返回空 URL 时保留原 URL（对应上游 fallback）
    if ((merged['book_url'] as String?)?.isNotEmpty != true) {
      merged['book_url'] = book.bookUrl;
    }
    return Book.fromJson(merged);
  }

  /// 解析章节列表（对应上游 getChapters 结果）
  ///
  /// 章节 index/title/url 来自 JS；缺失 url 时用 title 兜底
  /// （对应上游 chapter 默认值处理）。
  static List<BookChapter> parseChapters(String? json, Book book) {
    final list = _decodeList(json);
    if (list == null) return const [];
    final chapters = <BookChapter>[];
    for (var i = 0; i < list.length; i++) {
      final item = list[i];
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final url = (map['url'] ?? map['chapterUrl'] ?? '').toString();
      final title = (map['title'] ?? map['chapterTitle'] ?? '').toString();
      if (url.isEmpty && title.isEmpty) continue;
      final chapter = BookChapter(
        bookUrl: book.bookUrl,
        index: i,
        title: title,
        url: url.isEmpty ? title : url,
        isVolume: map['isVolume'] == true,
        tag: (map['tag'] as String?)?.toString(),
        wordCount: (map['wordCount'] as String?)?.toString(),
        start: (map['start'] as int?) ?? 0,
        end: (map['end'] as int?) ?? 0,
      );
      chapters.add(chapter);
    }
    return chapters;
  }

  /// 解析正文（对应上游 getContent 结果）
  ///
  /// 兼容三种形态：纯字符串、`{"content": "..."}`、`{content, nextUrl}`。
  static String parseContent(String? json) {
    if (json == null) return '';
    final trimmed = json.trim();
    if (trimmed.isEmpty) return '';
    // 纯字符串（JSON.stringify 后带引号）
    if (trimmed.startsWith('"')) {
      try {
        return jsonDecode(trimmed) as String;
      } catch (_) {
        return trimmed;
      }
    }
    final obj = _decodeObject(trimmed);
    if (obj == null) return trimmed;
    return (obj['content'] as String?) ?? '';
  }

  /// 解析批量正文（对应上游 getContentBatch 结果）
  ///
  /// 返回 bookUrl+url 无关的章节 url → 正文 映射。
  static Map<String, String> parseContentBatch(String? json) {
    final list = _decodeList(json);
    if (list == null) return const {};
    final result = <String, String>{};
    for (final item in list) {
      if (item is! Map) continue;
      final url = (item['url'] ?? item['chapterUrl'] ?? '').toString();
      if (url.isEmpty) continue;
      result[url] = (item['content'] as String?) ?? '';
    }
    return result;
  }

  static Map<String, dynamic>? _decodeObject(String? json) {
    if (json == null) return null;
    final trimmed = json.trim();
    if (trimmed.isEmpty || trimmed == 'null') return null;
    try {
      final decoded = jsonDecode(trimmed);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static List<dynamic>? _decodeList(String? json) {
    if (json == null) return null;
    final trimmed = json.trim();
    if (trimmed.isEmpty || trimmed == 'null') return null;
    try {
      final decoded = jsonDecode(trimmed);
      return decoded is List ? decoded : null;
    } catch (e) {
      throw NoStackTraceException('JS书源返回的不是合法数组: $e');
    }
  }
}
