/// 规则解析引擎工具类 - 对应原 Android 项目的 model/analyzeRule/AnalyzeRule.kt
///
/// 负责解析书源规则，从网页/JSON/XML中提取数据
///
/// 这是一个普通类（非Riverpod），可在业务逻辑中直接使用
library;

import 'dart:async';

import 'dart:convert'; // jsonEncode
import 'dart:collection';

import 'package:flutter_qjs_next/flutter_qjs.dart'; // JavascriptRuntime, QuickJsRuntime2

import '../../utils/js_engine/js_engine_manager.dart'; // JsEngineManager
import '../../utils/js_engine/worker_js_evaluator.dart'; // WorkerJsEvaluator

import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as parser;

import '../../data/entities/book_chapter.dart'; // BookChapter
import '../../data/entities/book.dart'; // Book
import '../../data/entities/search_book.dart'; // SearchBook
import '../../data/entities/base_source.dart'; // BaseSource（put 兜底）
import '../../data/entities/book_source.dart'; // BookSource
import '../../data/entities/rss_article.dart'; // RssArticle
import '../../exceptions/no_stack_trace_exception.dart'; // NoStackTraceException
import '../../helpers/cache_js_binding.dart'; // 统一的 cache 绑定
import '../../helpers/config/app_config.dart'; // AppConfig（jsErrorDetail 开关）
import '../../helpers/cache_manager.dart'; // cachePutMemory, cacheGetFromMemory 等
import '../../helpers/http/str_response.dart'; // StrResponse
import '../../helpers/http/cookie_store.dart';
import '../../helpers/js_bridge.dart';
import '../../helpers/js_extensions.dart';
import '../../helpers/js_packages.dart'; // JsPackages（Packages.java.* 兼容层）
import '../../helpers/cookie_js_binding.dart'; // registerCookieBindings / cookieObjectScript
import '../../helpers/js_syntax_compat.dart'; // Rhino 宽松语法兼容
import '../../helpers/webview_prerender.dart'; // 求值前预渲染 java.webView 页面
import 'web_js_rule.dart'; // @webjs: 规则的 WebView 执行与结果解析
import 'js_error_reporter.dart'; // JS 错误诊断（开关控制）
import '../batch_content_context.dart'; // BatchContentContext（批量正文）
import '../../helpers/js_source_runtime.dart'; // evaluateInlineJsLib（jsLib JSON 形式）
import '../shared_js_scope.dart'; // SharedJsScope（远程 jsLib 缓存）
import '../../utils/json_extensions.dart';
import '../../utils/json_utils.dart'; // JsonUtils.snakeToCamelKeys
import '../../utils/map_extensions.dart';
import '../../utils/java_regex.dart'; // JavaRegex（Java 内联标志兼容层）
import '../../utils/network_utils.dart'; // NetworkUtils
import '../../utils/string_extensions.dart';
import '../../utils/app_i18n.dart'; // AppI18n
import '../debug.dart'; // Debug（JS 执行失败时输出到调试面板）
import '../../data/entities/rss_source.dart'; // RssSource

import 'package:legava/view_models/web_book.dart'; // WebBook（2026-09-24 已从 models/ 迁出）

import 'java_bindings.dart'; // kJavaObjectScript
import 'rss_js_actions.dart'; // RssJsActions

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import 'package:legava/utils/app_navigator.dart'; // AppNavigator

import 'analyze_by_jsonpath.dart';
import 'analyze_by_jsoup.dart' hide SourceRule;
import 'analyze_by_regex.dart';
import 'analyze_by_xpath.dart';
import 'rule_data_interface.dart';
import 'source_rule.dart';
import 'package:legava/utils/html_entities.dart';
import 'package:legava/utils/search_keyword.dart';
import 'js_eval_profiler.dart';
part 'analyze_rule_tool_parts.dart';

/// JsExtensions 的包装类，用于实例化
class _JsExtensionsWrapper with JsExtensions {
  _JsExtensionsWrapper({dynamic source}) {
    this.source = source;
  }
}

/// 创建带 source 的 JsExtensions 实例
JsExtensions _createJsExtensionsWithSource(dynamic source) {
  return _JsExtensionsWrapper(source: source);
}

/// 规则解析引擎工具类
class AnalyzeRule {
  /// 异步求值结果的固定通道名。
  ///
  /// 旧实现每次求值都生成一个唯一 channel；flutter_qjs_next 的原生表不提供
  /// 真正注销，批量校验 3923 个源会无限累积通道。改为固定通道 + 请求 ID
  /// 分发后，原生表始终只有一项。
  static const String _asyncResultChannel = '__legadoAsyncResult';
  static final Map<String, Completer<dynamic>> _asyncResultWaiters =
      <String, Completer<dynamic>>{};
  static int _asyncResultSeq = 0;

  /// 固定结果通道的回调：按请求 ID 把结果送回对应的 completer。
  static void _completeAsyncResult(dynamic args) {
    dynamic payload = args;
    if (payload is String) {
      try {
        payload = jsonDecode(payload);
      } catch (_) {
        return;
      }
    }
    if (payload is! List || payload.length < 2) return;
    final id = payload[0]?.toString();
    if (id == null) return;
    final waiter = _asyncResultWaiters.remove(id);
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete(payload[1]);
    }
  }

  /// 规则数据接口
  RuleDataInterface? _ruleData;

  /// 书源（可选）
  dynamic _source;

  /// 当前内容
  dynamic _content;

  /// 基础URL
  String? _baseUrl;

  /// 重定向URL
  String? _redirectUrl;

  /// 下一章URL
  String? _nextChapterUrl;

  /// 当前章节
  BookChapter? _chapter;

  /// 局部变量（对应上游 `localBindings`）
  ///
  /// 与 `put()` 写入章节/书籍/源的持久化变量不同，这里只活在当前
  /// AnalyzeRule 实例上，优先级最高（`get()` 与 JS bindings 都先读它）。
  /// 段评用 setLocal 注入 paraIndex/paraData/page，避免把页码之类
  /// 一次性参数写进书籍变量表并随书籍持久化。
  final Map<String, String> _localBindings = {};

  /// 是否为正则
  bool _isRegex = false;

  /// 是否为JSON内容（对应原项目 isJSON）
  bool _isJSON = false;

  /// XPath解析器缓存
  AnalyzeByXPath? _analyzeByXPath;

  /// JSoup解析器缓存
  AnalyzeByJSoup? _analyzeByJSoup;

  /// JSONPath解析器缓存
  AnalyzeByJSonPath? _analyzeByJSonPath;

  /// 字符串规则缓存
  final HashMap<String, List<SourceRule>> _stringRuleCache = HashMap();

  /// 正则缓存
  final HashMap<String, RegExp?> _regexCache = HashMap();

  /// 脚本缓存
  final HashMap<String, dynamic> _scriptCache = HashMap();

  /// 是否为预更新JS模式（对应原项目 preUpdateJs）
  /// 仅在 preUpdateJs 中调用 reGetBook() 和 refreshTocUrl()
  final bool _preUpdateJs;

  /// 协程超时时长（对应原项目 coroutineContext 的超时功能）
  ///
  /// 原项目使用 CoroutineContext 实现取消和超时机制，
  /// Dart 中使用 Duration 替代，默认 30 分钟（对应原项目 withTimeout(1800000)）。
  /// 通过 setCoroutineContext 设置，用于 reGetBook、refreshTocUrl 等异步操作。
  Duration _coroutineTimeout = const Duration(minutes: 30);

  /// JavaScript引擎（同步模式 - 与原项目Rhino对齐）
  JavascriptRuntime? _jsRuntime;

  /// 当前引擎所属的共享作用域 key（null 表示私有引擎）
  String? _jsScopeKeyCache;

  /// 是否由本实例创建并独占 JS runtime。
  ///
  /// 只有私有 runtime 能被本实例释放；共享作用域 runtime 由
  /// [SharedJsScope] 统一管理，误释放会让其它规则实例崩溃。
  bool _ownsPrivateRuntime = false;

  /// 桥接当前绑定的引擎（共享引擎被别的实例借用后需要重新注册）
  JavascriptRuntime? _bridgeBoundRuntime;

  JsBridge? _jsBridge;

  /// 规则里 `java.headerMap.put(k, v)` 写下的请求头
  ///
  /// 上游 `java.headerMap` 就是 `AnalyzeUrl.headerMap`（可变 LinkedHashMap），
  /// 改了会直接影响本次请求。本端 JS 拿不到 Dart 对象，改由 bridge 记到
  /// 这里，由 [AnalyzeUrl] 在求值结束后合并回自己的 headerMap。
  final Map<String, String> jsHeaderOverrides = {};

  /// 批量正文上下文（对应上游 `AnalyzeRule.setBatchContext`）；非空时
  /// 规则里的 `java.cacheContent(chapter, content)` 才能回存正文。
  BatchContentContext? _batchContext;

  /// 最近一次传给 JS 的 result，供 javaGetString 桥接按当前结果求值规则
  dynamic _lastJsResult;

  /// 设置批量正文上下文（对应上游 `AnalyzeRule.setBatchContext`）
  AnalyzeRule setBatchContext(BatchContentContext? context) {
    _batchContext = context;
    _jsBridge?.batchContext = context;
    return this;
  }

  /// 构造函数
  ///
  /// [_preUpdateJs] 是否为预更新JS模式（对应原项目 AnalyzeRule(book, bookSource, true) 的第三个参数），
  /// 仅在 preUpdateJs 中调用 reGetBook() 和 refreshTocUrl() 时需要设为 true
  AnalyzeRule({
    RuleDataInterface? ruleData,
    dynamic source,
    this._preUpdateJs = false,
  }) {
    _ruleData = ruleData;
    _source = source;
  }

  // ==================== 链式调用方法 ====================

  /// 设置内容
  ///
  /// [content] 待解析的内容
  /// [baseUrl] 基础URL
  AnalyzeRule setContent(dynamic content, {String? baseUrl}) {
    if (content == null) {
      throw Exception('内容不可空（Content cannot be null）');
    }

    _content = content;

    // 对齐原项目：isJSON 自动检测
    // 如果 content 是 HTML/XML Node，isJSON = false
    // 否则通过 content.toString().isJson() 自动检测
    _isJSON = content is! html.Element && content.toString().isJson();

    setBaseUrl(baseUrl);

    // 清空解析器缓存
    _analyzeByXPath = null;
    _analyzeByJSoup = null;
    _analyzeByJSonPath = null;

    return this;
  }

  /// 设置基础URL
  AnalyzeRule setBaseUrl(String? baseUrl) {
    if (baseUrl != null) {
      _baseUrl = baseUrl;
    }
    return this;
  }

  /// 设置重定向URL
  String? setRedirectUrl(String url) {
    if (_isDataUrl(url)) {
      return _redirectUrl;
    }

    try {
      _redirectUrl = url;
    } catch (e) {
      // URL处理异常，返回原URL
    }

    return _redirectUrl;
  }

  /// 设置规则数据
  AnalyzeRule setRuleData(RuleDataInterface ruleData) {
    _ruleData = ruleData;
    return this;
  }

  // ==================== 核心解析方法 ====================

  /// 获取文本列表（异步版本 - 支持ajax/webView等异步操作）
  ///
  /// 当规则中可能包含 ajax/webView 等异步 JS 调用时，必须使用此异步版本，
  /// 否则同步版本 _evalJS 检测到异步调用会静默返回 null。
  Future<List<String>?> getStringListAsync(
    String? rule, {
    dynamic mContent,
    bool isUrl = false,
  }) async {
    if (rule == null || rule.isEmpty) return null;

    final ruleList = splitSourceRule(rule);
    return await getStringListFromRulesAsync(
      ruleList,
      mContent: mContent,
      isUrl: isUrl,
    );
  }

  /// 从规则列表获取文本列表（异步版本）
  Future<List<String>?> getStringListFromRulesAsync(
    List<SourceRule> ruleList, {
    dynamic mContent,
    bool isUrl = false,
  }) async {
    dynamic result;
    final content = mContent ?? _content;

    if (content != null && ruleList.isNotEmpty) {
      result = content;

      // 处理 NativeObject 特殊情况（与原项目对齐）
      if (result is Map) {
        final sourceRule = ruleList.first;
        _putRule(sourceRule.putMap);
        await sourceRule.makeUpRuleAsync(result);

        if (sourceRule.getParamSize() > 1) {
          // get {{}} 模式
          result = sourceRule.rule;
        } else {
          // 键值直接访问
          result = result[sourceRule.rule];
        }

        // 处理替换
        if (sourceRule.replaceRegex.isNotEmpty) {
          if (result is List) {
            result = result
                .map((o) => _replaceRegex(o.toString(), sourceRule))
                .toList();
          } else if (result != null) {
            result = _replaceRegex(result.toString(), sourceRule);
          }
        }
      } else {
        // 正常规则处理流程
        for (final sourceRule in ruleList) {
          _putRule(sourceRule.putMap);
          await sourceRule.makeUpRuleAsync(result);

          if (result == null) continue;

          final rule = sourceRule.rule;
          if (rule.isNotEmpty) {
            result = await _executeRuleAsync(
              sourceRule,
              rule,
              result,
              webJsKind: WebJsResultKind.stringList,
            );
          }

          // 处理替换
          if (sourceRule.replaceRegex.isNotEmpty) {
            if (result is List) {
              result = result
                  .map((item) => _replaceRegex(item.toString(), sourceRule))
                  .toList();
            } else if (result != null) {
              result = _replaceRegex(result.toString(), sourceRule);
            }
          }
        }
      }
    }

    if (result == null) return null;

    // 转换为字符串列表
    List<String> resultList;
    if (result is String) {
      resultList = result.split('\n').where((s) => s.isNotEmpty).toList();
    } else if (result is List) {
      resultList = result.map((e) => e.toString()).toList();
    } else {
      resultList = [result.toString()];
    }

    // 如果是URL，转换为绝对路径
    if (isUrl) {
      resultList = resultList
          .map((url) => _getAbsoluteURL(_redirectUrl ?? _baseUrl ?? '', url))
          .where((url) => url.isNotEmpty)
          .toSet()
          .toList();
    }

    return resultList;
  }

  /// 获取单个文本（异步版本 - 支持ajax/webView等异步操作）
  ///
  /// 当规则中可能包含 ajax/webView 等异步 JS 调用时，必须使用此异步版本，
  /// 否则同步版本 _evalJS 检测到异步调用会静默返回 null。
  Future<String> getStringAsync(
    String? ruleStr, {
    dynamic mContent,
    bool isUrl = false,
    bool unescape = true,
  }) async {
    if (ruleStr == null || ruleStr.isEmpty) return '';

    final ruleList = splitSourceRule(ruleStr);
    return await getStringFromRulesAsync(
      ruleList,
      mContent: mContent,
      isUrl: isUrl,
      unescape: unescape,
    );
  }

  /// 从规则列表获取单个文本（异步版本）
  Future<String> getStringFromRulesAsync(
    List<SourceRule> ruleList, {
    dynamic mContent,
    bool isUrl = false,
    bool unescape = true,
  }) async {
    dynamic result;
    final content = mContent ?? _content;

    if (content != null && ruleList.isNotEmpty) {
      result = content;

      // 处理 NativeObject 特殊情况（与原项目对齐）
      if (result is Map) {
        final sourceRule = ruleList.first;
        _putRule(sourceRule.putMap);
        await sourceRule.makeUpRuleAsync(result);

        // 对于Map类型，直接访问键值
        if (sourceRule.getParamSize() > 1) {
          // get {{}} 模式
          result = sourceRule.rule;
        } else {
          final key = sourceRule.rule;
          // 规则形如 `$.name` 时是 JSONPath，必须按路径取值。
          // 若把它当字面键查（map['$.name']）必然取不到——
          // 而 `@js:` 列表规则常返回 Map 数组、再用 $.xxx 逐项取值，
          // 这种写法在书源里非常普遍。
          if (key.startsWith(r'$.') || key.startsWith(r'$[')) {
            result = _getAnalyzeByJSonPath(result).getString(key);
          } else {
            // 键值直接访问
            result = result[key]?.toString();
          }
        }

        // 处理替换
        if (sourceRule.replaceRegex.isNotEmpty && result != null) {
          result = _replaceRegex(result.toString(), sourceRule);
        }
      } else {
        // 正常规则处理流程
        for (final sourceRule in ruleList) {
          _putRule(sourceRule.putMap);
          await sourceRule.makeUpRuleAsync(result);

          if (result == null) continue;

          final rule = sourceRule.rule;
          if (rule.isNotEmpty || sourceRule.replaceRegex.isEmpty) {
            result = await _executeRuleAsync(
              sourceRule,
              rule,
              result,
              isUrl: isUrl,
            );
          }

          // 处理替换
          if (result != null && sourceRule.replaceRegex.isNotEmpty) {
            result = _replaceRegex(result.toString(), sourceRule);
          }
        }
      }
    }

    if (result == null) return '';

    // 多个匹配拼接（对齐上游 `AnalyzeByJSoup.getString`）。
    //
    // **URL 字段不能走这里**：上游为此单独提供了 `getString0`（只取第一个），
    // 由 `_executeRule` 在 `isUrl: true` 时调用——否则
    // "http://.../a.jpg\nhttps://.../b.png" 这种多行值必然加载失败。
    // 详情页的 coverUrl 就是因为没传 `isUrl: true` 才踩到这个坑。
    String resultStr = result is List ? result.join('\n') : result.toString();

    // HTML实体解码（与原项目对齐）
    if (unescape && resultStr.contains('&')) {
      resultStr = _htmlUnescape(resultStr);
    }

    // 如果是URL，转换为绝对路径
    if (isUrl) {
      resultStr = _getAbsoluteURL(_redirectUrl ?? _baseUrl ?? '', resultStr);
    }

    return resultStr;
  }

  /// 获取单个元素（异步版本）
  Future<dynamic> getElementAsync(String ruleStr) async {
    if (ruleStr.isEmpty) return null;

    dynamic result;
    final content = _content;
    final ruleList = splitSourceRule(ruleStr, getElements: true);

    if (content != null && ruleList.isNotEmpty) {
      result = content;

      for (final sourceRule in ruleList) {
        _putRule(sourceRule.putMap);
        await sourceRule.makeUpRuleAsync(result);

        if (result == null) continue;

        final rule = sourceRule.rule;
        result = await _executeRuleForElementAsync(sourceRule, rule, result);

        // 替换正则
        if (result != null && sourceRule.replaceRegex.isNotEmpty) {
          result = _replaceRegex(result.toString(), sourceRule);
        }
      }
    }

    return result;
  }

  /// 获取元素列表（异步版本）
  ///
  /// 与原项目 getElements 的四点差异见 [getElements] 的注释。
  Future<List<dynamic>> getElementsAsync(String ruleStr) async {
    dynamic result;
    final content = _content;
    final ruleList = splitSourceRule(ruleStr, getElements: true);

    if (content != null && ruleList.isNotEmpty) {
      result = content;

      for (final sourceRule in ruleList) {
        _putRule(sourceRule.putMap);

        if (result == null) continue;

        final rule = sourceRule.rule;
        result = await _executeRuleForElementsAsync(sourceRule, rule, result);
      }
    }

    if (result == null) return [];
    if (result is List) return _normalizeElementItems(result);

    // `@js:` 规则返回数组时，evalJSAsync 取的是 stringResult（字符串），
    // 这里会退化成「1 个元素」，而书源普遍依赖返回逐项数组
    //（如返回 JSON 字符串数组，再用 $.name 逐项取值）。
    // 故把 JSON 数组字符串还原成真正的列表。
    if (result is String) {
      if (kDebugMode) {
        final text = result;
        debugPrint(
          '[getElementsAsync] result=String len=${text.length} '
          'head=${text.length > 80 ? text.substring(0, 80) : text}',
        );
      }
      final decoded = _tryDecodeJsonList(result);
      if (decoded != null) return decoded;
    }

    return [result];
  }

  /// 尝试把字符串解析为 JSON 数组，失败返回 null
  static List<dynamic>? _tryDecodeJsonList(String s) {
    final t = s.trim();
    if (!t.startsWith('[')) return null;
    try {
      final decoded = jsonDecode(t);
      return decoded is List ? decoded : null;
    } catch (e) {
      return null;
    }
  }

  /// 获取文本列表
  ///
  /// [rule] 规则字符串
  /// [mContent] 可选的内容（如果不提供则使用当前内容）
  /// [isUrl] 是否为URL（需要转换为绝对路径）
  List<String>? getStringList(
    String? rule, {
    dynamic mContent,
    bool isUrl = false,
  }) {
    if (rule == null || rule.isEmpty) return null;

    final ruleList = splitSourceRule(rule);
    return getStringListFromRules(ruleList, mContent: mContent, isUrl: isUrl);
  }

  /// 从规则列表获取文本列表
  ///
  /// 与原项目 AnalyzeRule.getStringList 对齐
  List<String>? getStringListFromRules(
    List<SourceRule> ruleList, {
    dynamic mContent,
    bool isUrl = false,
  }) {
    dynamic result;
    final content = mContent ?? _content;

    if (content != null && ruleList.isNotEmpty) {
      result = content;

      // 处理 NativeObject 特殊情况（与原项目对齐）
      if (result is Map) {
        final sourceRule = ruleList.first;
        _putRule(sourceRule.putMap);
        sourceRule.makeUpRule(result);

        if (sourceRule.getParamSize() > 1) {
          // get {{}} 模式
          result = sourceRule.rule;
        } else {
          // 键值直接访问
          result = result[sourceRule.rule];
        }

        // 处理替换
        if (sourceRule.replaceRegex.isNotEmpty) {
          if (result is List) {
            result = result
                .map((o) => _replaceRegex(o.toString(), sourceRule))
                .toList();
          } else if (result != null) {
            result = _replaceRegex(result.toString(), sourceRule);
          }
        }
      } else {
        // 正常规则处理流程
        for (final sourceRule in ruleList) {
          _putRule(sourceRule.putMap);
          sourceRule.makeUpRule(result);

          if (result == null) continue;

          final rule = sourceRule.rule;
          if (rule.isNotEmpty) {
            result = _executeRule(
              sourceRule,
              rule,
              result,
              webJsKind: WebJsResultKind.stringList,
            );
          }

          // 处理替换
          if (sourceRule.replaceRegex.isNotEmpty) {
            if (result is List) {
              result = result
                  .map((item) => _replaceRegex(item.toString(), sourceRule))
                  .toList();
            } else if (result != null) {
              result = _replaceRegex(result.toString(), sourceRule);
            }
          }
        }
      }
    }

    if (result == null) return null;

    // 转换为字符串列表
    List<String> resultList;
    if (result is String) {
      resultList = result.split('\n').where((s) => s.isNotEmpty).toList();
    } else if (result is List) {
      resultList = result.map((e) => e.toString()).toList();
    } else {
      resultList = [result.toString()];
    }

    // 如果是URL，转换为绝对路径
    if (isUrl) {
      resultList = resultList
          .map((url) => _getAbsoluteURL(_redirectUrl ?? _baseUrl ?? '', url))
          .where((url) => url.isNotEmpty)
          .toSet()
          .toList();
    }

    return resultList;
  }

  /// 执行 JS（对应原项目 AnalyzeRule.evalJS）
  ///
  /// [jsStr] JS 代码字符串
  /// [result] 要注入到 JS 上下文中的 result 变量
  /// [extraBindings] 额外注入的 JS 变量（对应原项目 buildScriptBindings 里
  /// AnalyzeUrl 追加的 page/key/speakText 等）。`result` 键会被忽略——
  /// 它由 [result] 专门处理，避免把绑定的 Map 自身当成 result 注入。
  /// [normalizeResponseResult] 为 true 时，脚本返回响应对象（含 body/code）
  /// 会先 JSON 化再返回，供调用方还原成 StrResponse（loginCheckJs 用）。
  ///
  /// 返回: JS 执行结果
  dynamic evalJS(
    String jsStr, {
    dynamic result,
    Map<String, dynamic>? extraBindings,
    bool normalizeResponseResult = false,
  }) {
    return _evalJS(
      jsStr,
      result,
      extraBindings: extraBindings,
      normalizeResponseResult: normalizeResponseResult,
    );
  }

  /// 获取单个文本
  ///
  /// [ruleStr] 规则字符串
  /// [mContent] 可选的内容
  /// [isUrl] 是否为URL
  /// [unescape] 是否进行HTML实体解码，对应原项目 AnalyzeRule.getString(ruleStr, unescape)
  String getString(
    String? ruleStr, {
    dynamic mContent,
    bool isUrl = false,
    bool unescape = true,
  }) {
    if (ruleStr == null || ruleStr.isEmpty) return '';

    final ruleList = splitSourceRule(ruleStr);
    return getStringFromRules(
      ruleList,
      mContent: mContent,
      isUrl: isUrl,
      unescape: unescape,
    );
  }

  /// 从规则列表获取单个文本
  ///
  /// 与原项目 AnalyzeRule.getString 对齐
  String getStringFromRules(
    List<SourceRule> ruleList, {
    dynamic mContent,
    bool isUrl = false,
    bool unescape = true,
  }) {
    dynamic result;
    final content = mContent ?? _content;

    if (content != null && ruleList.isNotEmpty) {
      result = content;

      // 处理 NativeObject 特殊情况（与原项目对齐）
      if (result is Map) {
        final sourceRule = ruleList.first;
        _putRule(sourceRule.putMap);
        sourceRule.makeUpRule(result);

        // 对于Map类型，直接访问键值
        if (sourceRule.getParamSize() > 1) {
          // get {{}} 模式
          result = sourceRule.rule;
        } else {
          // 键值直接访问
          result = result[sourceRule.rule]?.toString();
        }

        // 处理替换
        if (sourceRule.replaceRegex.isNotEmpty && result != null) {
          result = _replaceRegex(result.toString(), sourceRule);
        }
      } else {
        // 正常规则处理流程
        for (final sourceRule in ruleList) {
          _putRule(sourceRule.putMap);
          sourceRule.makeUpRule(result);

          if (result == null) continue;

          final rule = sourceRule.rule;
          if (rule.isNotEmpty || sourceRule.replaceRegex.isEmpty) {
            result = _executeRule(sourceRule, rule, result, isUrl: isUrl);
          }

          // 处理替换
          if (result != null && sourceRule.replaceRegex.isNotEmpty) {
            result = _replaceRegex(result.toString(), sourceRule);
          }
        }
      }
    }

    if (result == null) return '';

    String resultStr = result is List ? result.join('\n') : result.toString();

    // HTML实体解码（与原项目对齐）
    if (unescape && resultStr.contains('&')) {
      resultStr = _htmlUnescape(resultStr);
    }

    // 如果是URL，转换为绝对路径
    if (isUrl) {
      resultStr = _getAbsoluteURL(_redirectUrl ?? _baseUrl ?? '', resultStr);
    }

    return resultStr;
  }

  /// 获取单个元素
  ///
  /// [ruleStr] 规则字符串
  /// 返回：解析后的元素，失败返回 null
  ///
  /// 对齐原项目 AnalyzeRule.getElement（L332 / LegadoTeam 版 L387）。
  /// 与 [getElements] 的差异是原项目刻意的三处，见 [getElements] 的注释。
  /// 唯一的调用点是「详情页初始化规则」：原项目 BookInfo.kt:62
  /// `analyzeRule.setContent(analyzeRule.getElement(infoRule.init))`。
  dynamic getElement(String ruleStr) {
    if (ruleStr.isEmpty) return null;

    dynamic result;
    final content = _content;
    final ruleList = splitSourceRule(ruleStr, getElements: true);

    if (content != null && ruleList.isNotEmpty) {
      result = content;

      for (final sourceRule in ruleList) {
        _putRule(sourceRule.putMap);
        sourceRule.makeUpRule(result);

        if (result == null) continue;

        final rule = sourceRule.rule;
        result = _executeRuleForElement(sourceRule, rule, result);

        // 替换正则
        if (result != null && sourceRule.replaceRegex.isNotEmpty) {
          result = _replaceRegex(result.toString(), sourceRule);
        }
      }
    }

    return result;
  }

  /// 获取元素列表
  ///
  /// [ruleStr] 规则字符串
  ///
  /// 对齐原项目 AnalyzeRule.getElements（L367 / LegadoTeam 版 L453）。
  /// 与 [getElement] 的差异是原项目**刻意**的，搬运时别再抹平：
  /// 1. 不调 `sourceRule.makeUpRule(result)` —— 所以列表规则里的
  ///    `{{...}}` / `@get:{...}` / `$N` **不会被替换**，保留字面量。
  ///    两份独立 legado 源码（`legado/`、`LegadoTeam/legado`）都是这样，
  ///    不是漏写。`@put:` 仍然生效（`_putRule` 照常调用）。
  ///    若列表规则需要动态拼装，书源应该用 `<js>...</js>` / `@js:`
  ///    ——那会被 [splitSourceRule] 切成独立的 Mode.Js 规则，与本方法无关。
  /// 2. JSON 模式用 `getList`（取列表）而不是 `getObject`（取单个对象）。
  /// 3. 不应用 `replaceRegex`。
  /// 4. 结果强制归一化成 List（原项目 `result as? List<Any>`）。
  List<dynamic> getElements(String ruleStr) {
    dynamic result;
    final content = _content;
    final ruleList = splitSourceRule(ruleStr, getElements: true);

    if (content != null && ruleList.isNotEmpty) {
      result = content;

      for (final sourceRule in ruleList) {
        _putRule(sourceRule.putMap);

        if (result == null) continue;

        final rule = sourceRule.rule;
        result = _executeRuleForElements(sourceRule, rule, result);
      }
    }

    if (result == null) return [];
    if (result is List) return _normalizeElementItems(result);
    return [result];
  }

  /// 把 JS 列表规则返回的 outerHtml 字符串还原成 [html.Element]
  ///
  /// QuickJS 拿不到 Dart 对象，`doc.select('a')` 返回的 Elements 只能逐项
  /// 转成 outerHtml 字符串（见 `__legadoNormalizeSyncResult`）。下游的字段
  /// 规则（`.size15@text` / `href` / `img@src`）是按 Element 写的：
  /// 传字符串时 `AnalyzeByJSoup` 会把它当整篇文档解析，`href` 这类
  /// **属性名规则**取不到值（实测 `href` 恒为空，最终拼成 baseUrl）。
  ///
  /// 这里还原成 Element，让 JS 列表规则与 CSS 列表规则走完全相同的下游路径。
  /// 只处理「看起来是 HTML 片段」的字符串，JSON 之类的原样保留。
  static List<dynamic> _normalizeElementItems(List<dynamic> items) {
    return items.map((item) {
      if (item is String) {
        final s = item.trimLeft();
        if (s.startsWith('<') && s.endsWith('>')) {
          try {
            final frag = parser.parseFragment(item);
            if (frag.children.isNotEmpty) return frag.children.first;
          } catch (_) {
            // 解析失败就保持原样
          }
        }
      }
      return item;
    }).toList();
  }

  // ==================== 规则分割 ====================

  /// JS嵌入规则正则（对应原项目 AppPattern.JS_PATTERN）
  /// 匹配两种嵌入JS的格式：
  /// 1. `<js>...</js>` - 标签式嵌入（对应原项目 JS_PATTERN group(1)）
  /// 2. `@js:...` - 冒号式嵌入（对应原项目 JS_PATTERN group(2)）
  static final RegExp _jsPattern = RegExp(
    r'<js>([\w\W]*?)</js>|@js:([\w\W]*)',
    caseSensitive: false,
  );

  /// WebView JS 规则（对应上游 AppPattern.WebJS_PATTERN）
  ///
  /// 上游要求 `@webjs:` 后至少 5 个字符，且贪婪匹配到规则末尾
  ///（WebView 里的 JS 通常是多语句，不能按 `&&` 等切分）。
  static final RegExp _webJsPattern = RegExp(
    r'@webjs:([\w\W]{5,})',
    caseSensitive: false,
  );

  /// 分割源规则
  ///
  /// 对齐原项目 AnalyzeRule.splitSourceRule()：
  /// 1. 处理 allInOne 模式（首字符为:时为Regex模式）
  /// 2. 使用 JS_PATTERN 分离嵌入的 JS 代码
  /// 3. JS 代码作为独立的 SourceRule（Mode.Js）
  /// 4. 非 JS 部分按当前模式创建 SourceRule
  ///
  /// [ruleStr] 规则字符串
  /// [getElements] 是否用于获取元素（allInOne模式）
  List<SourceRule> splitSourceRule(
    String? ruleStr, {
    bool getElements = false,
  }) {
    if (ruleStr == null || ruleStr.isEmpty) {
      return [];
    }

    // 检查缓存
    final cacheKey = '$ruleStr|$getElements';
    if (_stringRuleCache.containsKey(cacheKey)) {
      return _stringRuleCache[cacheKey]!;
    }

    final ruleList = <SourceRule>[];
    var mMode = AnalyzeMode.defaultMode;
    var start = 0;

    // 仅首字符为:时为AllInOne（Regex模式）
    // 对齐原项目: if (allInOne && ruleStr.startsWith(":"))
    if (getElements && ruleStr.startsWith(':')) {
      mMode = AnalyzeMode.regex;
      _isRegex = true;
      start = 1;
    } else if (_isRegex) {
      mMode = AnalyzeMode.regex;
    }

    // 使用 JS_PATTERN 分离嵌入的 JS 代码（对齐原项目核心逻辑）
    final jsMatcher = _jsPattern.allMatches(ruleStr);
    for (final match in jsMatcher) {
      // JS匹配之前的非JS部分
      if (match.start > start) {
        final tmp = ruleStr.substring(start, match.start).trim();
        if (tmp.isNotEmpty) {
          ruleList.add(SourceRule(this, tmp, mode: mMode, isJSON: _isJSON));
        }
      }

      // JS代码作为独立规则（对应原项目: SourceRule(jsMatcher.group(2) ?: jsMatcher.group(1), Mode.Js)）
      // group(1): <js>...</js> 中的内容
      // group(2): @js:... 中的内容
      final jsCode = match.group(2) ?? match.group(1) ?? '';
      ruleList.add(
        SourceRule(this, jsCode, mode: AnalyzeMode.js, isJSON: _isJSON),
      );

      start = match.end;
    }

    // 对应上游 AnalyzeRule.splitSourceRule Line 618-628：
    // JS_PATTERN 之后再用 WebJS_PATTERN 扫一遍，共享同一个 start 游标。
    // `@webjs:` 不以前缀形式交给 SourceRule（否则会落到 JSoup 的 CSS 解析），
    // 而是提取 group(1) 直接以 webJs 模式构造，rule 里不含前缀。
    for (final match in _webJsPattern.allMatches(ruleStr)) {
      if (match.start > start) {
        final tmp = ruleStr.substring(start, match.start).trim();
        if (tmp.isNotEmpty) {
          ruleList.add(SourceRule(this, tmp, mode: mMode, isJSON: _isJSON));
        }
      }
      ruleList.add(
        SourceRule(
          this,
          match.group(1) ?? '',
          mode: AnalyzeMode.webJs,
          isJSON: _isJSON,
        ),
      );
      start = match.end;
    }

    // 处理最后一个JS匹配之后的剩余部分
    if (ruleStr.length > start) {
      final tmp = ruleStr.substring(start).trim();
      if (tmp.isNotEmpty) {
        ruleList.add(SourceRule(this, tmp, mode: mMode, isJSON: _isJSON));
      }
    }

    // 如果没有JS匹配，且规则列表为空，整个作为一个规则
    if (ruleList.isEmpty) {
      ruleList.add(SourceRule(this, ruleStr.trim(), mode: mMode));
    }

    // 缓存结果
    _stringRuleCache[cacheKey] = ruleList;

    return ruleList;
  }

  /// 获取或创建单个源规则（带缓存）
  ///
  /// 对应原项目: private fun getOrCreateSingleSourceRule(rule: String):        List< SourceRule >
  ///
  /// [rule] 规则字符串
  /// 返回：包含单个 SourceRule 的列表
  List<SourceRule> getOrCreateSingleSourceRule(String rule) {
    // 使用 getOrPutLimit 限制缓存大小为 16（对应原项目 stringRuleCache.getOrPutLimit）
    return _stringRuleCache.getOrPutLimit(rule, 16, () {
      return [SourceRule(this, rule, isJSON: _isJSON)];
    });
  }

  // ==================== 内部方法 ====================

  /// `@webjs:` 执行所需的上下文（对应上游 getWebJsResult 的参数）
  ///
  /// 上游用 `getSource()?.getKey()` 作 tag、`getHeaderMap(true)` 作请求头，
  /// 并把 `GSON.toJson(result)` 注入 `window.result`。本端把这些集中在这里，
  /// 避免 8 个执行分支各自拼装时漏掉某个字段。
  Map<String, String>? get _webJsHeaderMap {
    final source = _source;
    if (source == null) return null;
    try {
      // BaseSource.getHeaderMap 对书源/订阅源都可用；dynamic 调用保持兼容
      final dynamic headers = source.getHeaderMap(hasLoginHeader: true);
      if (headers is Map) {
        return headers.map((k, v) => MapEntry('$k', '$v'));
      }
    } catch (_) {
      // 源不提供请求头时按空处理
    }
    return null;
  }

  String get _webJsTag {
    final source = _source;
    if (source == null) return '';
    try {
      return source.getKey()?.toString() ?? '';
    } catch (_) {
      return '';
    }
  }

  String get _webJsSourceJson {
    final source = _source;
    if (source == null) return '{}';
    try {
      // 上游用 GSON 序列化 BaseSource，字段是 camelCase；本端 toJson 是
      // snake_case，注入前转成 camelCase 才能让书源 JS 读到同名属性。
      return jsonEncode(JsonUtils.snakeToCamelKeys(source.toJson()));
    } catch (_) {
      return '{}';
    }
  }

  String get _webJsSourceUrl => _baseUrl ?? '';

  /// 同步路径执行 `@webjs:`
  dynamic _webJsSync(String rule, dynamic content, WebJsResultKind kind) {
    final body = evalWebJsRuleSync(
      rule,
      content: _content ?? content,
      previousResult: content,
      baseUrl: _baseUrl,
      sourceUrl: _webJsSourceUrl,
    );
    return parseWebJsResult(body, kind: kind);
  }

  /// 异步路径执行 `@webjs:`（书源解析主链路）
  Future<dynamic> _webJsAsync(
    String rule,
    dynamic content,
    WebJsResultKind kind,
  ) async {
    final body = await evalWebJsRule(
      rule,
      content: _content ?? content,
      previousResult: content,
      baseUrl: _baseUrl,
      sourceJson: _webJsSourceJson,
      tag: _webJsTag,
      sourceUrl: _webJsSourceUrl,
      headerMap: _webJsHeaderMap,
    );
    return parseWebJsResult(body, kind: kind);
  }

  /// 执行规则
  dynamic _executeRule(
    SourceRule sourceRule,
    String rule,
    dynamic content, {
    bool isUrl = false,
    WebJsResultKind webJsKind = WebJsResultKind.string,
  }) {
    switch (sourceRule.mode) {
      case AnalyzeMode.webJs:
        // 同步通道不能阻塞等 WebView（会自锁），按既有 java.webView 惯例降级。
        return _webJsSync(rule, content, webJsKind);
      case AnalyzeMode.js:
        return _evalJS(rule, content);
      case AnalyzeMode.json:
        // JSON / XPath 模式的 getString 会把多值拼成多行；URL 字段只要第一个，
        // 否则 "a\nb" 这种地址拼上 baseUrl 后必然打不开。
        return _firstIfUrl(
          _getAnalyzeByJSonPath(content).getString(rule),
          isUrl,
        );
      case AnalyzeMode.xpath:
        return _firstIfUrl(
          _getAnalyzeByXPath(content).getString(rule),
          isUrl,
        );
      case AnalyzeMode.regex:
        // 对齐原项目：getString / getStringList 的 `when (sourceRule.mode)`
        // **没有** Mode.Regex 分支，会落到 `else -> rule`——返回规则本身
        //（`$1`/`$2` 已由 makeUpRule 用上一次的分组替换过），
        // 即「把分组拼成一个字符串」而不是拿它再去匹配内容。
        //
        // 早期这里无条件跑正则：像 `第$1章` 拼成 `第$1章` 后，`$` 是行尾锚点，
        // 必然匹配不到，字段就空了；而原项目直接返回 `第$1章`。
        //
        // 只有显式 `@regex:` 前缀（legava 扩展，原项目没有）才真的跑正则。
        if (!sourceRule.isExplicitRegex) return rule;
        return _getAnalyzeByRegex(content.toString(), rule);
      default: // AnalyzeMode.defaultMode
        // 对齐原项目：isUrl 时使用 getString0 只取第一个结果
        // 注意: 不传 cssMode: true, 由 AnalyzeByJSoup.SourceRule.isCss 决定是否使用 CSS 模式
        // 原项目仅当规则以 @CSS: 开头时才使用 CSS 模式, 其余使用 getResultList (非CSS模式)
        // 非CSS模式支持 class.xxx / tag.xxx / id.xxx 等自定义选择器
        if (isUrl) {
          return _getAnalyzeByJSoup(content).getString0(rule);
        }
        return _getAnalyzeByJSoup(content).getString(rule);
    }
  }

  /// URL 字段只保留第一行
  ///
  /// JSON / XPath 模式的 `getString` 对多值是拼接（与 JSoup 的 getString 一致），
  /// 而 URL 一旦带换行就是废值。这里只对 `isUrl` 的调用方取首行，
  /// 不影响普通文本字段的拼接行为。
  static String? _firstIfUrl(String? value, bool isUrl) {
    if (!isUrl || value == null || !value.contains('\n')) return value;
    final first = value.split('\n').first.trim();
    return first.isEmpty ? null : first;
  }

  /// 执行规则获取元素
  dynamic _executeRuleForElements(
    SourceRule sourceRule,
    String rule,
    dynamic content,
  ) {
    switch (sourceRule.mode) {
      case AnalyzeMode.webJs:
        return _webJsSync(rule, content, WebJsResultKind.elements);
      case AnalyzeMode.regex:
        final patterns = rule.split('&&').map((p) => p.trim()).toList();
        return AnalyzeByRegex.getElements(content.toString(), patterns);
      case AnalyzeMode.json:
        return _getAnalyzeByJSonPath(content).getElements(rule);
      case AnalyzeMode.xpath:
        return _getAnalyzeByXPath(content).getElements(rule);
      case AnalyzeMode.js:
        // JS模式不返回元素列表
        return _evalJS(rule, content);
      default: // AnalyzeMode.defaultMode
        return _getAnalyzeByJSoup(content).getElements(rule);
    }
  }

  /// 执行规则获取**单个**元素
  ///
  /// 对齐原项目 AnalyzeRule.getElement 的 `when (sourceRule.mode)` 分支。
  /// 与 [_executeRuleForElements] 的唯一差异在 JSON 模式：原项目用
  /// `getAnalyzeByJSonPath(result).getObject(rule)`（取单个对象），
  /// 而 getElements 用 `getList(rule)`（取列表）。
  ///
  /// 实测影响：原项目 BookInfo.kt:62 用
  /// `analyzeRule.setContent(analyzeRule.getElement(infoRule.init))` 处理
  /// 「详情页初始化规则」。若 JSON 模式返回 List，
  /// 后续所有字段规则都作用在 List 上而取不到值。
  dynamic _executeRuleForElement(
    SourceRule sourceRule,
    String rule,
    dynamic content,
  ) {
    if (sourceRule.mode == AnalyzeMode.json) {
      return _getAnalyzeByJSonPath(content).getObject(rule);
    }
    // 上游 getElement 的 WebJs 分支用 fromJsonObject，与 getElements 的
    // fromJsonArray 不同，不能走 _executeRuleForElements 的解析。
    if (sourceRule.mode == AnalyzeMode.webJs) {
      return _webJsSync(rule, content, WebJsResultKind.element);
    }
    return _executeRuleForElements(sourceRule, rule, content);
  }

  /// 执行规则（异步版本 - 支持ajax/webView等异步操作）
  Future<dynamic> _executeRuleAsync(
    SourceRule sourceRule,
    String rule,
    dynamic content, {
    bool isUrl = false,
    WebJsResultKind webJsKind = WebJsResultKind.string,
  }) async {
    switch (sourceRule.mode) {
      case AnalyzeMode.webJs:
        return await _webJsAsync(rule, content, webJsKind);
      case AnalyzeMode.js:
        return await evalJSAsync(rule, result: content);
      case AnalyzeMode.json:
        return _firstIfUrl(
          _getAnalyzeByJSonPath(content).getString(rule),
          isUrl,
        );
      case AnalyzeMode.xpath:
        return _firstIfUrl(
          _getAnalyzeByXPath(content).getString(rule),
          isUrl,
        );
      case AnalyzeMode.regex:
        // 与同步版本同因，见 _executeRule 里的说明
        if (!sourceRule.isExplicitRegex) return rule;
        return _getAnalyzeByRegex(content.toString(), rule);
      default: // AnalyzeMode.defaultMode
        // 对齐原项目：isUrl 时使用 getString0 只取第一个结果
        // 不传 cssMode: true, 由 sourceRule.isCss 决定 (仅 @CSS: 前缀使用 CSS 模式)
        if (isUrl) {
          return _getAnalyzeByJSoup(content).getString0(rule);
        }
        return _getAnalyzeByJSoup(content).getString(rule);
    }
  }

  /// 执行规则获取元素（异步版本）
  Future<dynamic> _executeRuleForElementsAsync(
    SourceRule sourceRule,
    String rule,
    dynamic content,
  ) async {
    switch (sourceRule.mode) {
      case AnalyzeMode.webJs:
        return await _webJsAsync(rule, content, WebJsResultKind.elements);
      case AnalyzeMode.regex:
        final patterns = rule.split('&&').map((p) => p.trim()).toList();
        return AnalyzeByRegex.getElements(content.toString(), patterns);
      case AnalyzeMode.json:
        return _getAnalyzeByJSonPath(content).getElements(rule);
      case AnalyzeMode.xpath:
        return _getAnalyzeByXPath(content).getElements(rule);
      case AnalyzeMode.js:
        // JS模式不返回元素列表
        // 必须把 content 作为 result 传进去。
        //
        // 此前这里**不传** result（怕 142KB 的发现页 HTML 撑坏 JS 堆），
        // 但目录规则大量依赖它：素书卷的 chapterList 第一行就是
        // `var h = String(result)`，拿不到 result 时 `String(undefined)`
        // 变成 "undefined"，正则一条都匹配不上，最终 `列表大小:0` →
        // TocEmptyException，而日志里看不到任何错误。
        //
        // 「避免注入大字符串」的顾虑由 _buildBindingsScript 兜底：
        // 它只在 `script.contains('result')` 时才真正拼进绑定脚本，
        // 不提 result 的规则（发现页那类）不受影响。
        final jsOut = await evalJSAsync(rule, result: content);
        return jsOut;
      default: // AnalyzeMode.defaultMode
        return _getAnalyzeByJSoup(content).getElements(rule);
    }
  }

  /// 执行规则获取**单个**元素（异步版本）
  ///
  /// 与 [_executeRuleForElementsAsync] 的差异见 [_executeRuleForElement]。
  Future<dynamic> _executeRuleForElementAsync(
    SourceRule sourceRule,
    String rule,
    dynamic content,
  ) async {
    if (sourceRule.mode == AnalyzeMode.json) {
      return _getAnalyzeByJSonPath(content).getObject(rule);
    }
    if (sourceRule.mode == AnalyzeMode.webJs) {
      return await _webJsAsync(rule, content, WebJsResultKind.element);
    }
    return await _executeRuleForElementsAsync(sourceRule, rule, content);
  }

  /// 获取XPath解析器（带缓存）
  AnalyzeByXPath _getAnalyzeByXPath(dynamic o) {
    if (o != _content) {
      return AnalyzeByXPath(o);
    } else {
      _analyzeByXPath ??= AnalyzeByXPath(_content);
      return _analyzeByXPath!;
    }
  }

  /// 获取JSoup解析器（带缓存）
  AnalyzeByJSoup _getAnalyzeByJSoup(dynamic o) {
    if (o != _content) {
      return AnalyzeByJSoup(o);
    } else {
      _analyzeByJSoup ??= AnalyzeByJSoup(_content);
      return _analyzeByJSoup!;
    }
  }

  /// 获取JSONPath解析器（带缓存）
  AnalyzeByJSonPath _getAnalyzeByJSonPath(dynamic o) {
    if (o != _content) {
      return AnalyzeByJSonPath(o);
    } else {
      _analyzeByJSonPath ??= AnalyzeByJSonPath(o);
      return _analyzeByJSonPath!;
    }
  }

  /// 获取正则解析结果
  String? _getAnalyzeByRegex(String content, String pattern) {
    final patterns = pattern.split('&&').map((p) => p.trim()).toList();
    final result = AnalyzeByRegex.getElement(content, patterns);
    return result?.join('\n');
  }

  /// 执行JavaScript（异步版本 - 支持ajax/webView等异步操作）
  ///
  /// 注：这是 public API（lib/ 多个文件与 test/ 都会调 `analyzeRule.evalJSAsync(...)`），
  /// 必须留在类里——私有 extension 的成员外部库看不到。
  /// 同组的 `_evalJS` / `_ensureJsEngine` / `_triggerAsyncCache*` 已抽到
  /// `analyze_rule_tool_parts.dart` 的 [_AnalyzeRuleJsEngineX]。
  ///
  /// [script] JavaScript脚本
  /// [result] 传入的结果对象
  ///
  /// 返回: 脚本执行结果的Future
  ///
  /// 当JS脚本中包含 java.ajax()、java.webView() 等异步调用时，
  /// 必须使用此异步版本，否则异步操作无法正确完成。
  /// 读取本运行时收集到的「未实现 Packages 路径」清单
  ///
  /// 对应 JS 侧的 `pkgMissingReport()`。书源常把 `Packages.xxx` 调用包在
  /// try/catch 里，缺实现的错误被静默吞掉；批量检查时会调用本方法把每个
  /// 书源的兼容缺口汇总出来，免去人工在控制台逐个执行。
  ///
  /// 返回 null 表示没有缺口或引擎不可用。
  String? missingPackages() {
    try {
      _ensureJsEngine();
      final r = _jsRuntime?.evaluate('pkgMissingReport()');
      if (r == null || r.isError) return null;
      final text = r.stringResult.trim();
      if (text.isEmpty || text == '（无）') return null;
      return text;
    } catch (_) {
      return null;
    }
  }

  /// jsLib 里是否封装了 HTTP / WebView 调用（扫描结果缓存）
  bool? _jsLibUsesAjaxCache;

  /// 书源的 jsLib 是否内含 ajax / webView 调用
  ///
  /// 规则字符串经常只调用 jsLib 里的函数（番茄是 `FQ_pickBooks(...)`），
  /// 真正的 `jv.ajax(...)` 藏在 jsLib 中，`_containsAsyncCall` 扫不到。
  /// 这类脚本若留在同步分支，求值期间发生的同步桥调用会让
  /// `evaluate()` 拿不到返回值（列表恒为空），因此必须走异步分支。
  ///
  /// jsLib 可达数 MB，扫描结果按实例缓存，只算一次。
  bool _jsLibUsesAjax() {
    final cached = _jsLibUsesAjaxCache;
    if (cached != null) return cached;
    final jsLib = _sourceJsLibOf(_source);
    if (jsLib == null || jsLib.isEmpty) {
      _jsLibUsesAjaxCache = false;
      return false;
    }
    final result =
        jsLib.contains('ajax(') ||
        jsLib.contains('ajax (') ||
        jsLib.contains('webView(') ||
        jsLib.contains('webview(');
    _jsLibUsesAjaxCache = result;
    return result;
  }

  /// 把整段脚本（含 bindings / java 对象）交给 worker isolate 求值。
  ///
  /// 主 isolate 上当前绑定的实例级桥通过 `JsBridge.exportCallbacks` 一并
  /// 转发，保证 `java.getString` / `java.getElements` 这类依赖当前
  /// result / content 的方法在 worker 里仍指向正确的 AnalyzeRule 实例。
  ///
  /// 返回 `ok=false` 表示 worker 侧异常，调用方回落到原来的主 isolate
  /// 同步求值，避免一次引擎级改造让书源规则直接失败。
  Future<({bool ok, dynamic value})> _tryEvalJsInWorker(
    String wrappedScript,
  ) async {
    try {
      final key = _jsScopeKeyCache ?? _debugSourceKey() ?? '';
      final worker = await WorkerJsEvaluator.forScopeWithGrace(
        key,
        source: _source,
      );
      final lib = _sourceJsLibOf(_source);
      final runtime = _jsRuntime;
      final value = await worker.evaluate(
        normalizeArrowParams(wrappedScript),
        scopeKey: key,
        // jsLib 顶层可能调用 java.*/source.*；先注入稳定 bindings，
        // 再在 worker 内求值 jsLib，最后才跑规则脚本。
        prelude: _buildBindingsScript(null, script: ''),
        setup: (lib == null || lib.isEmpty)
            ? null
            : normalizeArrowParams(
                normalizeInlineJsLib(
                  lib,
                  resolveUrl: SharedJsScope.getCachedJsSync,
                ),
              ),
        bridgeOverrides:
            runtime == null ? null : JsBridge.exportCallbacks(runtime),
      );
      if (value is String) {
        return (ok: true, value: _decodeJsStringResult(value));
      }
      return (ok: true, value: value);
    } on TimeoutException {
      if (kDebugMode) {
        debugPrint(
          '[evalJSAsync] worker 启动 ${WorkerJsEvaluator.startGrace.inSeconds}s '
          '内未就绪，先回落主 isolate（后台继续启动）',
        );
      }
      return (ok: false, value: null);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[evalJSAsync] worker 求值失败，回落主 isolate: $e');
      }
      return (ok: false, value: null);
    }
  }

  /// 把 async IIFE 整段脚本交给 worker 求值。
  ///
  /// 结果通过一次性通道 [resultHandler] 转发回主 isolate 的 [channelHandler]，
  /// 与原来主 isolate 的 `sendMessage + Completer` 语义一致。返回 false
  /// 表示 worker 侧失败或没拿到结果，由调用方回落到原路径。
  Future<bool> _tryEvalAsyncInWorker(
    String script, {
    required String resultHandler,
    required void Function(dynamic) channelHandler,
  }) async {
    try {
      final key = _jsScopeKeyCache ?? _debugSourceKey() ?? '';
      final worker = await WorkerJsEvaluator.forScopeWithGrace(
        key,
        source: _source,
      );
      final lib = _sourceJsLibOf(_source);
      final runtime = _jsRuntime;
      await worker.evaluate(
        normalizeArrowParams(script),
        scopeKey: key,
        prelude: _buildBindingsScript(null, script: ''),
        setup: (lib == null || lib.isEmpty)
            ? null
            : normalizeArrowParams(
                normalizeInlineJsLib(
                  lib,
                  resolveUrl: SharedJsScope.getCachedJsSync,
                ),
              ),
        bridgeOverrides:
            runtime == null ? null : JsBridge.exportCallbacks(runtime),
        channelHandlers: <String, void Function(dynamic)>{
          resultHandler: channelHandler,
        },
      );
      return true;
    } on TimeoutException {
      if (kDebugMode) {
        debugPrint(
          '[evalJSAsync] worker 启动 ${WorkerJsEvaluator.startGrace.inSeconds}s '
          '内未就绪，先回落主 isolate（后台继续启动）',
        );
      }
      return false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[evalJSAsync] worker 异步求值失败，回落主 isolate: $e');
      }
      return false;
    }
  }

  Future<dynamic> evalJSAsync(
    String script, {
    dynamic result,
    Map<String, dynamic>? extraBindings,
    bool normalizeResponseResult = false,
    /// 强制走异步求值链（async IIFE + await）。
    ///
    /// 脚本里用到的异步能力可能写在 jsLib 中（如番茄的 `jv.ajax(...)`），
    /// `_containsAsyncCall` 只看脚本本身，检测不到。留在同步分支时，
    /// 同步桥调用之后 IIFE 的完成值传不回 Dart（恒为 null）。
    bool forceAsync = false,
  }) async {
    // jsLib 的 JSON 形式可能引用远程 JS，先落缓存（同步建引擎时无法下载）
    await SharedJsScope.prefetchRemoteJsLib(_sourceJsLibOf(_source));

    // 懒初始化引擎（会按情况借用共享作用域）
    _ensureJsEngine();

    // 共享作用域内必须串行：bindings（result / java 回调）是按实例注入的，
    // 并发求值会互相覆盖，故同一作用域排队执行。
    final scopeKey = _jsScopeKeyCache;
    if (scopeKey == null) {
      return _evalJSAsyncUnlocked(
        script,
        result: result,
        extraBindings: extraBindings,
        normalizeResponseResult: normalizeResponseResult,
        forceAsync: forceAsync,
      );
    }
    return SharedJsScope.withRuleLock(
      scopeKey,
      () => _evalJSAsyncUnlocked(
        script,
        result: result,
        extraBindings: extraBindings,
        normalizeResponseResult: normalizeResponseResult,
        forceAsync: forceAsync,
      ),
    );
  }

  /// [evalJSAsync] 的实现体（调用方保证已在共享作用域锁内）
  Future<dynamic> _evalJSAsyncUnlocked(
    String script, {
    dynamic result,
    Map<String, dynamic>? extraBindings,
    bool normalizeResponseResult = false,
    bool forceAsync = false,
  }) async {
    final profile = beginJsEvalProfile();
    String? asyncResultId;
    try {
      _ensureBridgeBound();

      // 规则里用到 CryptoJS 时异步装入（同步路径见 _ensureJsEngine 的惰性注入）
      if (SharedJsScope.needsCryptoJs(script)) {
        await SharedJsScope.installCryptoJs(_jsRuntime);
      }

      // 注入所有 bindings 变量
      _lastJsResult = result; // 供 java.getString 按当前结果求值
      final bindingsScript = _buildBindingsScript(
        result,
        extraBindings: extraBindings,
        script: script,
      );

      // 检测并预处理异步操作
      //
      // 第三项 `_jsLibUsesAjax()`：书源常把 HTTP 调用封装进 jsLib
      //（番茄是 `FQ_api` 里的 `jv.ajax(...)`），规则字符串本身只有
      // `FQ_pickBooks(...)`，_containsAsyncCall 检测不到。若留在同步分支，
      // 脚本内发生同步桥调用之后 evaluate() 的返回值会丢失（恒为 null）。
      // worker 求值覆盖两类脚本：
      // 1) 动态 URL 的 java.webView：求值前预渲染覆盖不到，worker 里 JS
      //    线程阻塞等桥结果、主 isolate 空闲渲染，单次同步调用即拿到渲染
      //    后 HTML；已经是同步等价的，不必再包 async IIFE / await。
      // 2) 其余纯同步规则：整体交给 worker，主 isolate 不再跑 QuickJS。
      // 含 ajax / 强制异步 / jsLib 异步的脚本仍走原来的异步链。
      final asyncChain =
          _containsAsyncCall(script) || forceAsync || _jsLibUsesAjax();
      final hasAjax =
          forceAsync || _jsLibUsesAjax() || script.contains('ajax');
      final webViewWorker = WorkerJsEvaluator.enabled &&
          script.contains('webView') &&
          WebViewPrerender.collectUrls(script).isEmpty &&
          !hasAjax;
      final plainWorker =
          WorkerJsEvaluator.enabled && !asyncChain && !hasAjax;
      final workerPath = webViewWorker || plainWorker;
      final needsAsync = webViewWorker ? false : asyncChain;
      String finalScript;
      if (needsAsync) {
        finalScript = _preprocessJsForAsync(script);
      } else {
        finalScript = script;
      }

      // 同步分支需要把「响应对象」先 JSON 化（QuickJS 对对象结果只给
      // 非 JSON 的 toString 文本）；异步分支的 JSON.stringify 已覆盖该语义。
      //
      // 同一条同步路径还要规范化 Elements/Element（→ 带标记的 JSON 数组 /
      // outerHtml 字符串），与 `_evalJS` 保持一致，否则
      // `evalJSAsync("result.select('a')")` 会把包装对象拼成
      // "[{text: function(){...}}, …]" 这样的文本。
      final String wrappedScript;
      if (needsAsync) {
        wrappedScript = '$bindingsScript$finalScript';
      } else if (normalizeResponseResult) {
        wrappedScript = _wrapScriptForResponseResult(bindingsScript, script);
      } else {
        wrappedScript = _wrapScriptForSyncResult(bindingsScript, script);
      }

      if (needsAsync) {
        // 异步脚本：使用 Promise + sendMessage 机制获取结果
        final completer = Completer<dynamic>();

        // 注册固定结果通道；请求 ID 由 JS 回传后分发给当前 completer。
        const resultHandler = _asyncResultChannel;
        asyncResultId = 'async_${_asyncResultSeq++}';
        _asyncResultWaiters[asyncResultId] = completer;
        _jsBridge!.register(resultHandler, _completeAsyncResult);

        // 包装异步脚本：执行完成后通过 sendMessage 返回结果
        //
        // 关键：sendMessage 的 Dart 侧会对 message 调用 jsonDecode，
        // 所以必须发送有效 JSON 字符串：
        // - JSON.stringify(null) 返回 "null"，jsonDecode("null") 返回 Dart null
        // - JSON.stringify("hello") 返回 '"hello"'，jsonDecode 返回 Dart "hello"
        // - JSON.stringify(undefined) 返回 **undefined**（不是字符串），
        //   Dart 侧接收参数声明为 String，会直接抛 TypeError，故显式转 null。
        //
        // 对齐原项目：evalJS 返回后调用 result.toString()，
        // 当 JS 返回 JSoup Element/Elements 对象时，toString() 返回 outer HTML。
        // Flutter 中 JS 返回 _wrapElement/_wrapElements 包装对象时，
        // 需调用 toString() 转为 HTML 字符串后再 JSON.stringify。
        //
        // bindings 必须在**全局作用域**求值：脚本通过 new Function 执行，
        // 看不到外层函数作用域里的变量。
        _jsRuntime!.evaluate(bindingsScript);

        // 关键：脚本的「完成值」必须显式 return 才拿得到。
        //
        // 原实现写成 `await (async function(){ SCRIPT })()`——语句块的完成值
        // 不会成为函数返回值，于是结果恒为 undefined；而
        // JSON.stringify(undefined) 返回的是 undefined（不是字符串），
        // sendMessage 的 Dart 侧参数声明为 String，直接抛
        // "type 'Null' is not a subtype of type 'String' of 'message'"。
        // 结果就是所有异步脚本（如 loginCheckJs 里 java.ajax 刷新 token）
        // 一律返回 null。
        //
        // 因此改为按「表达式 / 多语句」两种方式编译：
        // 1. 单表达式或 IIFE（绝大多数脚本）：`return (表达式)`；
        // 2. 多语句：给最后一条表达式补 `return` 后再当函数体执行。
        //    规则里 `java.ajax(...)` 只在多语句脚本中出现，若不给末尾
        //    表达式补 return，函数完成值恒为 undefined，Dart 侧拿到 null
        //    （「明月书阁」等把数据拼在最后一条 map/filter 表达式的源全挂）。
        final asyncBody = _stripTrailingSemicolons(finalScript);
        final asyncBodyWithReturn = _withImplicitAsyncReturn(asyncBody);
        final asyncWrappedScript =
            '''
          (async function() {
            try {
              var __body = ${jsonEncode(asyncBody)};
              var __bodyReturn = ${jsonEncode(asyncBodyWithReturn)};
              var __fn;
              try {
                __fn = new Function('return (async function(){ return (' + __body + '\\n); })()');
              } catch (__err) {
                __fn = new Function('return (async function(){ ' + __bodyReturn + '\\n })()');
              }
              var __asyncResult = await __fn();
              // 转换 Element/Elements 包装对象为字符串（对齐原项目 result.toString()）
              if (__asyncResult && typeof __asyncResult === 'object' && typeof __asyncResult.outerHtml === 'function') {
                __asyncResult = __asyncResult.outerHtml();
              } else if (Array.isArray(__asyncResult)) {
                // Elements/数组：逐项取 outerHtml，避免 JSON.stringify 把
                // 包装对象（方法在闭包里）序列化成 [{},{}]。
                var __arr = [];
                for (var __i = 0; __i < __asyncResult.length; __i++) {
                  var __it = __asyncResult[__i];
                  __arr.push((__it && typeof __it === 'object' &&
                              typeof __it.outerHtml === 'function')
                      ? __it.outerHtml() : __it);
                }
                __asyncResult = __arr;
              }
              sendMessage('$resultHandler', JSON.stringify(['$asyncResultId', __asyncResult === undefined ? null : __asyncResult]));
            } catch (e) {
              sendMessage('$resultHandler', JSON.stringify(['$asyncResultId', '$_asyncJsErrorMarker' + String(e)]));
            }
          })();
        ''';

        // 求值前预渲染只在主 isolate 求值时需要：worker 路径由
        // java.webView 的 renderNow 按运行时真实 URL 渲染，提前渲染既重复
        // 又覆盖不到动态地址。
        if (!WorkerJsEvaluator.enabled) {
          await WebViewPrerender.run(script, tag: _source?.getKey());
        }

        // worker 求值：bindings + async IIFE 整体在 worker isolate 执行，
        // 一次性结果通道转发回主 isolate 的 completer。主 isolate 在等待
        // 期间让出事件循环，java.ajax / java.webView 的桥都能正常完成。
        var usedWorker = false;
        if (WorkerJsEvaluator.enabled) {
          usedWorker = await _tryEvalAsyncInWorker(
            '$bindingsScript$asyncWrappedScript',
            resultHandler: resultHandler,
            channelHandler: _completeAsyncResult,
          );
          // worker 跑完却没触发结果通道时回落原路径，避免白等 30s
          if (usedWorker && !completer.isCompleted) usedWorker = false;
        }
        if (!usedWorker) {
          // 书源校验期间禁止回落主 isolate：同步 QuickJS 会冻结 UI，
          // 多个并发任务连续回落时表现为「校验卡死」。
          if (WorkerJsEvaluator.avoidMainIsolateFallback) {
            throw const NoStackTraceException('校验期间 JS worker 不可用，跳过主 isolate 回落');
          }
          // worker 失败回落主 isolate：此时才需要求值前预渲染
          if (WorkerJsEvaluator.enabled) {
            await WebViewPrerender.run(script, tag: _source?.getKey());
          }
          _jsRuntime!.evaluate(normalizeArrowParams(asyncWrappedScript));

          // QuickJS 的同步 evaluate 只跑同步代码：async IIFE 的续体是微任务，
          // 不冲刷就永远走不到 sendMessage（结果只能等 30s 超时变 null）。
          _flushJsJobs();
        }

        // 等待异步结果（超时30秒）
        final asyncResult = await completer.future.timeout(
          const Duration(seconds: 30),
          onTimeout: () => null,
        );
        // JSON.stringify(null) 经 sendMessage 的 jsonDecode 后为 Dart null
        if (asyncResult == null) {
          return null;
        }
        // 脚本执行异常：对齐原项目「抛异常」，这里记到调试面板并返回 null
        if (asyncResult is String &&
            asyncResult.startsWith(_asyncJsErrorMarker)) {
          Debug.log(
            sourceUrl: _debugSourceKey(),
            msg:
                '≡JS执行失败: ${asyncResult.substring(_asyncJsErrorMarker.length)}',
          );
          // 诊断详情：受设置项 jsErrorDetail 控制（默认关闭）
          if (AppConfig.instance.jsErrorDetail) {
            final detail = JsErrorReporter.enhance(
              asyncResult.substring(_asyncJsErrorMarker.length),
              script: script,
              jsLib: _sourceJsLibOf(_source),
            );
            if (detail != null) {
              Debug.log(
                sourceUrl: _debugSourceKey(),
                msg: '≡JS执行失败(诊断):\n$detail',
              );
            }
          }
          return null;
        }
        return asyncResult;
      } else {
        // 动态 URL 的 java.webView：worker 求值时 JS 线程阻塞等桥结果、
        // 主 isolate 空闲做真实 WebView 渲染，单次同步调用就拿到渲染后
        // HTML（对齐上游 runBlocking + WebView）。开关见
        // WorkerJsEvaluator.enabled；worker 异常时回落到下面的原路径。
        if (workerPath) {
          final workerResult = await _tryEvalJsInWorker(wrappedScript);
          if (workerResult.ok) return workerResult.value;
          // 校验期间不回落到同步 QuickJS，否则冻结主 isolate 造成卡死
          if (WorkerJsEvaluator.avoidMainIsolateFallback) {
            throw const NoStackTraceException('校验期间 JS worker 不可用，跳过主 isolate 回落');
          }
        }

        // 同步脚本：直接执行
        // 同步结果的备用通道：脚本末尾会经 sendMessage 送一份规范化结果。
        //
        // 起因：JS 列表规则返回 Elements 对象时（`...; doc.select('a');`），
        // evaluate 的返回值恒为 null，但结果其实已经算出来了——长度、转义、
        // 桥调用次数都排除过（16000 字符 / 4401 字符含转义 / 69 次桥调用均正常）。
        // sendMessage 能稳定传大字符串（result 就是这么注入的），故用它兜底。
        String? syncOut;
        _jsBridge?.register('__legadoSyncOut', (args) {
          syncOut = args?.toString();
          return null;
        });

        final jsResult = _jsRuntime!.evaluate(normalizeArrowParams(wrappedScript));
        // 对齐原项目 Rhino 行为：JS 执行错误时返回 null
        // flutter_js 的 evaluate 不会抛出异常，而是通过 isError 标记错误，
        // 需检查 isError 避免错误消息字符串（如 "SyntaxError:..."）进入搜索结果
        if (jsResult.isError) {
          _logJsError(jsResult);
          // 诊断详情：受设置项 jsErrorDetail 控制（默认关闭）
          if (AppConfig.instance.jsErrorDetail) {
            _logJsErrorDetail(jsResult, script: wrappedScript);
          }
          return null;
        }
        // 对齐原项目 Rhino 行为：JS 返回 null/undefined 时应返回 Dart null
        // flutter_js 的 stringResult 对 null/undefined 返回字面字符串 "null"，
        // 需通过 rawResult 判断真实 null
        if (jsResult.rawResult == null) {
          // ① 优先用脚本末尾 sendMessage 送回来的结果（Elements 返回值的兜底）
          if (syncOut != null && syncOut!.isNotEmpty) {
            final decoded = _decodeJsStringResult(syncOut!);
            if (decoded != null) return decoded;
          }
          // ② 其次读全局变量（脚本里若发生过同步桥调用，返回值会丢）
          try {
            final fallback = _jsRuntime!.evaluate('__legadoNormResult');
            if (fallback.rawResult != null) {
              return _decodeJsStringResult(fallback.stringResult);
            }
          } catch (_) {
            // 取不到就按原语义返回 null
          }
          return null;
        }
        return _decodeJsStringResult(jsResult.stringResult);
      }
    } catch (e) {
      // 此前静默吞掉，导致「规则没产出内容」无从定位
      if (kDebugMode) {
        debugPrint('[evalJSAsync] 执行异常: $e');
      }
      return null;
    } finally {
      if (asyncResultId != null) {
        _asyncResultWaiters.remove(asyncResultId);
      }
      finishJsEvalProfile(
        profile,
        kind: 'async',
        script: script,
        sourceUrl: _debugSourceKey(),
      );
    }
  }

  /// 释放本实例独占的 JS runtime。
  ///
  /// 批量校验会为无 jsLib 的书源创建大量私有 runtime；不释放会持续占用
  /// 原生内存，最终导致进程被系统杀掉。共享 runtime 不在这里释放。
  void dispose() {
    if (_ownsPrivateRuntime) {
      final runtime = _jsRuntime;
      _ownsPrivateRuntime = false;
      _jsRuntime = null;
      _bridgeBoundRuntime = null;
      if (runtime != null) {
        try {
          runtime.dispose();
        } catch (_) {}
      }
    }
    _stringRuleCache.clear();
    _regexCache.clear();
    _scriptCache.clear();
  }

  /// 清除缓存
  void clearCache() {
    _stringRuleCache.clear();
    _regexCache.clear();
    _scriptCache.clear();
  }

  // ==================== 链式调用设置方法 ====================

  /// 设置下一章URL
  AnalyzeRule setNextChapterUrl(String? nextChapterUrl) {
    _nextChapterUrl = nextChapterUrl;
    return this;
  }

  /// 设置当前章节
  AnalyzeRule setChapter(BookChapter? chapter) {
    _chapter = chapter;
    return this;
  }

  /// 设置协程上下文（对应原项目 AnalyzeRule.setCoroutineContext L885-888）
  ///
  /// 原项目使用 Kotlin CoroutineContext 实现取消和超时机制：
  /// ```kotlin
  /// fun AnalyzeRule.setCoroutineContext(context: CoroutineContext): AnalyzeRule {
  ///     coroutineContext = context.minusKey(ContinuationInterceptor)
  ///     return this
  /// }
  /// ```
  ///
  /// Dart 不需要 CoroutineContext，使用超时机制替代。
  /// 设置的超时时长将用于 reGetBook、refreshTocUrl 等异步操作。
  ///
  /// [timeout] 超时时长，默认 30 分钟（对应原项目 withTimeout(1800000)）
  AnalyzeRule setCoroutineContext({Duration? timeout}) {
    _coroutineTimeout = timeout ?? const Duration(minutes: 30);
    return this;
  }

  // ==================== 数据存取方法 ====================

  /// 获取书源（对应原项目 AnalyzeRule.getSource L812-814）
  ///
  /// 返回当前 AnalyzeRule 关联的书源对象
  /// 原项目: override fun getSource(): BaseSource? { return source }
  dynamic getSource() {
    return _source;
  }

  /// 设置局部变量（对应上游 `setLocal`）
  ///
  /// 不落库、不写书籍/章节变量表，只作用于当前实例；`get()` 与 JS
  /// bindings 优先读它。段评的 paraIndex/paraData/page 就用它。
  AnalyzeRule setLocal(String key, String value) {
    _localBindings[key] = value;
    return this;
  }

  /// 批量设置局部变量（对应上游多次 `setLocal`）
  AnalyzeRule setLocals(Map<String, String> values) {
    _localBindings.addAll(values);
    return this;
  }

  /// 保存数据
  ///
  /// [key] 键
  /// [value] 值
  /// 返回：保存的值
  String put(String key, String value) {
    if (key == 'bookName' || key == 'title') {
      // 变量在特定情况下会被覆盖
    }

    // 对齐上游：`chapter ?: book ?: ruleData ?: source`，只写第一个非空对象。
    //
    // 此前 chapter 与 ruleData 都写，章节变量会被同时复制进书籍变量表
    // 并随书籍持久化（一本书读几十章后变量表里全是章节级脏数据）。
    if (_chapter != null) {
      _chapter!.putVariable(key, value);
    } else if (_ruleData != null) {
      _ruleData!.putVariable(key, value);
    } else if (_source is Map) {
      (_source as Map)[key] = value;
    } else if (_source is BaseSource) {
      (_source as BaseSource).put(key, value);
    }

    return value;
  }

  /// 获取保存的数据（同步方法 - 对齐原项目 fun get(key: String): String）
  ///
  /// [key] 键
  /// 返回：保存的值，不存在返回空字符串
  String get(String key) {
    // 局部变量优先级最高（对应上游 `localBindings[key]?.let { return it }`）
    final local = _localBindings[key];
    if (local != null) return local;

    // 特殊处理 bookName 和 title
    if (key == 'bookName') {
      // 只有 Book / SearchBook 有 name 字段，RssArticle、BookChapter、
      // RuleData 都没有。此前写成 (_ruleData as dynamic).name —— 对没有
      // name 的实现者会抛 NoSuchMethodError，而 dynamic 让编译器无法发现
      // 这个问题（RSS 规则里取 bookName 就会崩）。
      // 改为按类型取；取不到则继续走下面的查找链，不再抛异常。
      final data = _ruleData;
      final String? name = switch (data) {
        Book() => data.name,
        SearchBook() => data.name,
        _ => null,
      };
      if (name != null && name.isNotEmpty) return name;
    }

    if (key == 'title') {
      if (_chapter != null && _chapter!.title.isNotEmpty) {
        return _chapter!.title;
      }
    }

    // 按优先级查找（与原项目对齐：chapter -> book -> ruleData -> source）
    String? value;

    if (_chapter != null) {
      value = _chapter!.getVariable(key);
      if (value.isNotEmpty) return value;
    }

    // 与 put() 同理：此前先用 dynamic 调一次 getVariable，再用
    // `_ruleData is RuleDataInterface` 调第二次，二者完全等价。
    // _ruleData 静态类型已是 RuleDataInterface?，直接强类型调用即可。
    if (_ruleData != null) {
      value = _ruleData!.getVariable(key);
      if (value.isNotEmpty) return value;
    }

    if (_source != null && _source is Map) {
      value = (_source as Map)[key]?.toString();
      if (value != null && value.isNotEmpty) return value;
    }

    return '';
  }

  // ==================== preUpdateJs 专用方法（对应原项目 reGetBook / refreshTocUrl）===================

  /// 重新获取book（对应原项目 AnalyzeRule.reGetBook）
  ///
  /// 只能在 preUpdateJs 中调用，通过精确搜索重新获取书籍信息
  /// 原项目使用 runBlocking 同步执行，Flutter 改为异步实现
  /// 原项目使用 withTimeout(1800000) 实现超时，Flutter 使用 _coroutineTimeout 替代
  Future<void> reGetBook() async {
    if (!_preUpdateJs) {
      throw const NoStackTraceException('只能在 preUpdateJs 中调用');
    }
    final bookSource = _source is BookSource ? _source as BookSource : null;
    final book = _ruleData is Book ? _ruleData as Book : null;
    if (bookSource == null || book == null) return;

    // 对应原项目 withTimeout(1800000) = 30 分钟
    // 使用 _coroutineTimeout（可通过 setCoroutineContext 设置）实现超时
    await _reGetBookInner(bookSource, book).timeout(
      _coroutineTimeout,
      onTimeout: () {
        throw NoStackTraceException(AppI18n.t('re_get_book_timeout'));
      },
    );
  }

  /// reGetBook 内部实现（分离以便应用超时）
  Future<void> _reGetBookInner(BookSource bookSource, Book book) async {
    // 精确搜索书籍
    //
    // 对应上游 AnalyzeRule.kt:995 的 `.getOrThrow()`：
    // 搜不到就把 `未搜索到 $name($author) 书籍` 抛出去，不静默跳过。
    final searchResult = await WebBook.preciseSearchAwait(
      bookSource,
      book.name,
      book.author,
    );
    book.bookUrl = searchResult.bookUrl;
    // 复制 variableMap（对应原项目 it.variableMap.forEach）
    searchResult.variableMap.forEach((key, value) {
      book.putVariable(key, value);
    });
    // 获取书籍详情（对应原项目 WebBook.getBookInfoAwait(bookSource, book, false)）
    await WebBook.getBookInfoAwait(bookSource, book, canReName: false);
  }

  /// 更新tocUrl（对应原项目 AnalyzeRule.refreshTocUrl）
  ///
  /// 只能在 preUpdateJs 中调用，有些书源目录url定期更新,可以在js调用更新
  /// 原项目使用 runBlocking 同步执行，Flutter 改为异步实现
  /// 原项目使用 withTimeout(1800000) 实现超时，Flutter 使用 _coroutineTimeout 替代
  Future<void> refreshTocUrl() async {
    if (!_preUpdateJs) {
      throw NoStackTraceException(AppI18n.t('only_in_pre_update_js'));
    }
    final bookSource = _source is BookSource ? _source as BookSource : null;
    final book = _ruleData is Book ? _ruleData as Book : null;
    if (bookSource == null || book == null) return;

    // 对应原项目 withTimeout(1800000) = 30 分钟
    // 使用 _coroutineTimeout（可通过 setCoroutineContext 设置）实现超时
    await WebBook.getBookInfoAwait(bookSource, book, canReName: false).timeout(
      _coroutineTimeout,
      onTimeout: () {
        throw NoStackTraceException(AppI18n.t('refresh_toc_url_timeout'));
      },
    );
  }
}
