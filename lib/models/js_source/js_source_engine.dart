/// JS 单文件书源执行引擎 - 对应原项目 model/jsSource/JsSourceEngine.kt
///
/// 每个调用创建独立 QuickJS 引擎（对应上游 Rhino Context.enter().use {}），
/// 执行书源 mainJs 后通过顶层函数与 `sourceApi` 完成读取：
/// - search / explore → 书籍列表 JSON
/// - getBookInfo → 书籍对象 JSON
/// - getChapters → 章节列表 JSON
/// - getContent / getContentBatch → 正文
/// - getReviewSummary / getReviewDetail / getReviewReplies → 段评
library;

import 'dart:convert';

import 'package:quickjs_engine/quickjs_engine.dart';

import '../../constants/app_log.dart';
import '../../data/app_database.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart';
import '../../exceptions/no_stack_trace_exception.dart';
import '../../utils/js_engine/js_engine_manager.dart';
import '../../utils/json_utils.dart'; // JsonUtils.snakeToCamelKeys

/// JS 书源函数调用结果
class JsCallResult {
  /// 函数是否存在
  final bool exists;

  /// 函数返回值（JSON 字符串或原始字符串）
  final String? value;

  const JsCallResult({required this.exists, this.value});

  static const missing = JsCallResult(exists: false);
}

/// JS 单文件书源执行引擎
class JsSourceEngine {
  final BookSource source;

  /// 书籍（详情/目录/正文/段评调用时注入）
  final Book? book;

  /// 章节（正文/段评调用时注入）
  final BookChapter? chapter;

  JsSourceEngine(this.source, {this.book, this.chapter});

  /// 调用顶层函数并取返回值（对应原项目 callFunction）
  ///
  /// [args] 参数名与 JS 值的映射（对应上游 listOf("name" to value)）。
  /// 函数不存在时返回 [JsCallResult.missing]。
  Future<JsCallResult> callFunction(
    String name, [
    Map<String, Object?> args = const {},
  ]) async {
    return JsEngineManager.withEngine((engine) {
      _prepare(engine);
      if (!_hasFunction(engine, name)) return JsCallResult.missing;
      final script = _buildCall(name, args);
      final result = engine.evaluate(script).toString();
      return JsCallResult(exists: true, value: result);
    });
  }

  /// 调用可选函数（不存在不抛错，对应原项目 callOptionalFunction）
  Future<JsCallResult?> callOptionalFunction(
    String name, [
    Map<String, Object?> args = const {},
  ]) async {
    final result = await callFunction(name, args);
    return result.exists ? result : null;
  }

  /// 注入引擎环境：执行 mainJs + sourceApi + 上下文对象
  ///
  /// 书籍/章节注入 JS 前转为 camelCase 键（JS 侧按 `book.bookUrl`
  /// 访问，与上游实体命名一致）。
  void _prepare(JavascriptRuntime engine) {
    final mainJs = source.mainJs;
    if (mainJs == null || mainJs.isEmpty) {
      throw const NoStackTraceException('JS书源源码为空');
    }
    try {
      engine.evaluate(mainJs);
    } catch (e) {
      throw NoStackTraceException('JS书源执行失败: $e');
    }
    // 上下文对象（对应上游将 book/chapter 注入作用域）
    if (book != null) {
      final json = JsonUtils.snakeToCamelKeys(book!.toJson());
      engine.evaluate('var book = ${jsonEncode(json)};');
    }
    if (chapter != null) {
      final json = JsonUtils.snakeToCamelKeys(chapter!.toJson());
      engine.evaluate('var chapter = ${jsonEncode(json)};');
    }
    // sourceApi（对应上游 SourceApi 注入）
    engine.evaluate('var sourceApi = ${jsonEncode(_sourceApiJson())};');
  }

  /// sourceApi 配置（对应上游 SourceApi 字段）
  Map<String, dynamic> _sourceApiJson() {
    return {
      'bookSourceUrl': source.bookSourceUrl,
      'bookSourceName': source.bookSourceName,
      'bookSourceGroup': source.bookSourceGroup,
      'loginUrl': source.loginUrl,
      'loginUi': source.loginUi,
      'header': source.header,
      'jsLib': source.jsLib,
      'concurrentRate': source.concurrentRate,
      'enabledCookieJar': source.enabledCookieJar,
    };
  }

  /// 构造调用脚本：把参数序列化为全局临时变量后调用
  ///
  /// 对应上游把参数逐个注入 ScriptableObject 的方式；这里用 JSON 文本
  /// 传递复杂对象（书籍/章节，注入前转 camelCase 键），标量直接内联。
  String _buildCall(String name, Map<String, Object?> args) {
    final buffer = StringBuffer();
    for (final entry in args.entries) {
      final value = entry.value;
      if (value == null) {
        buffer.writeln('var ${entry.key} = null;');
      } else if (value is Book) {
        final json = JsonUtils.snakeToCamelKeys(value.toJson());
        buffer.writeln('var ${entry.key} = ${jsonEncode(json)};');
      } else if (value is BookChapter) {
        final json = JsonUtils.snakeToCamelKeys(value.toJson());
        buffer.writeln('var ${entry.key} = ${jsonEncode(json)};');
      } else if (value is num || value is bool) {
        buffer.writeln('var ${entry.key} = $value;');
      } else {
        final encoded = jsonEncode(value);
        buffer.writeln('var ${entry.key} = $encoded;');
      }
    }
    // 顶层函数返回值（字符串或对象）统一 JSON.stringify 归一化
    buffer.write('JSON.stringify($name(');
    buffer.write(args.keys.join(', '));
    buffer.write('))');
    return buffer.toString();
  }

  bool _hasFunction(JavascriptRuntime engine, String name) {
    try {
      return engine.evaluate('typeof $name === "function"').toString() ==
          'true';
    } catch (_) {
      return false;
    }
  }

  // ==================== 读取链路便捷方法 ====================

  /// 搜索（对应上游 search 函数）
  Future<String?> search(String key, int page) async {
    final result = await callFunction('search', {
      'keyword': key,
      'page': page,
    });
    return result.exists ? result.value : null;
  }

  /// 发现（对应上游 explore 函数）
  Future<String?> explore(String url, int page) async {
    final result = await callFunction('explore', {'url': url, 'page': page});
    return result.exists ? result.value : null;
  }

  /// 书籍详情（对应上游 getBookInfo 函数）
  Future<String?> getBookInfo(Book book) async {
    final result = await callFunction('getBookInfo', {'book': book});
    return result.exists ? result.value : null;
  }

  /// 目录（对应上游 getChapters 函数）
  Future<String?> getChapters(Book book) async {
    final result = await callFunction('getChapters', {'book': book});
    return result.exists ? result.value : null;
  }

  /// 正文（对应上游 getContent 函数）
  Future<String?> getContent(BookChapter chapter) async {
    final result = await callFunction('getContent', {'chapter': chapter});
    return result.exists ? result.value : null;
  }

  /// 批量正文（对应上游 getContentBatch 函数）
  Future<String?> getContentBatch(
    Book book,
    List<BookChapter> chapters,
  ) async {
    final result = await callFunction('getContentBatch', {
      'book': book,
      'chapters': chapters.map((c) => c.toJson()).toList(),
    });
    return result.exists ? result.value : null;
  }

  /// 段评统计（对应上游 getReviewSummary 函数）
  Future<String?> getReviewSummary(Book book, BookChapter chapter) async {
    final result = await callFunction('getReviewSummary', {
      'book': book,
      'chapter': chapter,
    });
    return result.exists ? result.value : null;
  }

  /// 段评详情（对应上游 getReviewDetail 函数）
  Future<String?> getReviewDetail(
    Book book,
    BookChapter chapter,
    int paragraphIndex,
    String paragraphData,
    int page,
  ) async {
    final result = await callFunction('getReviewDetail', {
      'book': book,
      'chapter': chapter,
      'paragraphIndex': paragraphIndex,
      'paragraphData': paragraphData,
      'page': page,
    });
    return result.exists ? result.value : null;
  }

  /// 段评回复（对应上游 getReviewReplies 函数）
  Future<String?> getReviewReplies(
    Book book,
    BookChapter chapter,
    String paragraphData,
  ) async {
    final result = await callFunction('getReviewReplies', {
      'book': book,
      'chapter': chapter,
      'paragraphData': paragraphData,
    });
    return result.exists ? result.value : null;
  }

  /// 调试用：记录 JS 调用日志
  static void logCall(String sourceUrl, String name, String? value) {
    AppLog().put('JS书源 $sourceUrl 调用 $name → ${value ?? 'null'}');
  }

  /// 数据库快捷访问（供调用方注入用）
  static AppDb get db => appDb;
}
