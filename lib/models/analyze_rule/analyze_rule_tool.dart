/// 规则解析引擎工具类 - 对应原 Android 项目的 model/analyzeRule/AnalyzeRule.kt
///
/// 负责解析书源规则，从网页/JSON/XML中提取数据
///
/// 这是一个普通类（非Riverpod），可在业务逻辑中直接使用
library;

import 'dart:async';
import 'dart:convert'; // jsonEncode
import 'dart:collection';

import 'package:quickjs_engine/quickjs_engine.dart'; // JavascriptRuntime, QuickJsRuntime2
import '../../utils/js_engine/js_engine_manager.dart'; // JsEngineManager

import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as parser;

import '../../data/entities/book_chapter.dart'; // BookChapter
import '../../data/entities/book.dart'; // Book
import '../../data/entities/search_book.dart'; // SearchBook
import '../../data/entities/book_source.dart'; // BookSource
import '../../data/entities/rss_article.dart'; // RssArticle
import '../../exceptions/no_stack_trace_exception.dart'; // NoStackTraceException
import '../../helpers/cache_manager.dart'; // cachePutMemory, cacheGetFromMemory 等
import '../../helpers/http/str_response.dart'; // StrResponse
import '../../helpers/http/cookie_store.dart';
import '../../helpers/js_bridge.dart';
import '../../helpers/js_extensions.dart';
import '../../helpers/js_packages.dart'; // JsPackages（Packages.java.* 兼容层）
import '../../utils/json_extensions.dart';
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
import 'package:legava/utils/app_navigator.dart'; // AppNavigator
import 'analyze_by_jsonpath.dart';
import 'analyze_by_jsoup.dart' hide SourceRule;
import 'analyze_by_regex.dart';
import 'analyze_by_xpath.dart';
import 'rule_data_interface.dart';
import 'source_rule.dart';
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
  JsBridge? _jsBridge;

  /// 最近一次传给 JS 的 result，供 javaGetString 桥接按当前结果求值规则
  dynamic _lastJsResult;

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
            result = await _executeRuleAsync(sourceRule, rule, result);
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
    if (result is List) return result;

    // `@js:` 规则返回数组时，evalJSAsync 取的是 stringResult（字符串），
    // 这里会退化成「1 个元素」，而书源普遍依赖返回逐项数组
    //（如返回 JSON 字符串数组，再用 $.name 逐项取值）。
    // 故把 JSON 数组字符串还原成真正的列表。
    if (result is String) {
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
            result = _executeRule(sourceRule, rule, result);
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
  ///
  /// 返回: JS 执行结果
  dynamic evalJS(String jsStr, {dynamic result}) {
    return _evalJS(jsStr, result);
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
    if (result is List) return result;
    return [result];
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

  /// 执行规则
  dynamic _executeRule(
    SourceRule sourceRule,
    String rule,
    dynamic content, {
    bool isUrl = false,
  }) {
    switch (sourceRule.mode) {
      case AnalyzeMode.js:
        return _evalJS(rule, content);
      case AnalyzeMode.json:
        return _getAnalyzeByJSonPath(content).getString(rule);
      case AnalyzeMode.xpath:
        return _getAnalyzeByXPath(content).getString(rule);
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

  /// 执行规则获取元素
  dynamic _executeRuleForElements(
    SourceRule sourceRule,
    String rule,
    dynamic content,
  ) {
    switch (sourceRule.mode) {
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
    return _executeRuleForElements(sourceRule, rule, content);
  }

  /// 执行规则（异步版本 - 支持ajax/webView等异步操作）
  Future<dynamic> _executeRuleAsync(
    SourceRule sourceRule,
    String rule,
    dynamic content, {
    bool isUrl = false,
  }) async {
    switch (sourceRule.mode) {
      case AnalyzeMode.js:
        return await evalJSAsync(rule, result: content);
      case AnalyzeMode.json:
        return _getAnalyzeByJSonPath(content).getString(rule);
      case AnalyzeMode.xpath:
        return _getAnalyzeByXPath(content).getString(rule);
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
      case AnalyzeMode.regex:
        final patterns = rule.split('&&').map((p) => p.trim()).toList();
        return AnalyzeByRegex.getElements(content.toString(), patterns);
      case AnalyzeMode.json:
        return _getAnalyzeByJSonPath(content).getElements(rule);
      case AnalyzeMode.xpath:
        return _getAnalyzeByXPath(content).getElements(rule);
      case AnalyzeMode.js:
        // JS模式不返回元素列表
        return await evalJSAsync(rule, result: content);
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
  Future<dynamic> evalJSAsync(String script, {dynamic result}) async {
    try {
      // 懒初始化：首次使用时创建引擎并注册JsExtensions
      _ensureJsEngine();

      // 注入所有 bindings 变量
      _lastJsResult = result; // 供 java.getString 按当前结果求值
      final bindingsScript = _buildBindingsScript(result);

      // 检测并预处理异步操作
      final needsAsync = _containsAsyncCall(script);
      String finalScript;
      if (needsAsync) {
        finalScript = _preprocessJsForAsync(script);
      } else {
        finalScript = script;
      }

      final wrappedScript = '$bindingsScript$finalScript';

      if (needsAsync) {
        // 异步脚本：使用 Promise + sendMessage 机制获取结果
        final completer = Completer<dynamic>();

        // 注册一次性结果回调
        final resultHandler =
            '_evalAsyncResult_${DateTime.now().millisecondsSinceEpoch}';
        _jsBridge!.register(resultHandler, (args) {
          if (!completer.isCompleted) {
            completer.complete(args);
          }
        });

        // 包装异步脚本：执行完成后通过 sendMessage 返回结果
        //
        // 关键：flutter_js 的 sendMessage 会对 message 调用 jsonDecode，
        // 所以必须发送有效 JSON 字符串。
        // - JSON.stringify(null) 返回 "null"，jsonDecode("null") 返回 Dart null
        // - JSON.stringify("hello") 返回 '"hello"'，jsonDecode 返回 Dart "hello"
        // 因此无需特殊 null 标记，直接 stringify 所有值即可。
        // 错误时也发送 null，对齐同步分支 isError 返回 null 的行为。
        //
        // 对齐原项目：原项目 evalJS 返回后调用 result.toString()，
        // 当 JS 返回 JSoup Element/Elements 对象时，toString() 返回 outer HTML。
        // Flutter 中 JS 返回 _wrapElement/_wrapElements 包装对象时，
        // 需调用 toString() 转为 HTML 字符串后再 JSON.stringify。
        final asyncWrappedScript =
            '''
          (async function() {
            try {
              var __asyncResult = await (async function() {
                $wrappedScript
              })();
              // 转换 Element/Elements 包装对象为字符串（对齐原项目 result.toString()）
              if (__asyncResult && typeof __asyncResult === 'object' && typeof __asyncResult.outerHtml === 'function') {
                __asyncResult = __asyncResult.outerHtml();
              }
              sendMessage('$resultHandler', JSON.stringify(__asyncResult));
            } catch (e) {
              sendMessage('$resultHandler', JSON.stringify(null));
            }
          })();
        ''';

        _jsRuntime!.evaluate(asyncWrappedScript);

        // 等待异步结果（超时30秒）
        final asyncResult = await completer.future.timeout(
          const Duration(seconds: 30),
          onTimeout: () => null,
        );
        // JSON.stringify(null) 经 sendMessage 的 jsonDecode 后为 Dart null
        if (asyncResult == null) {
          return null;
        }
        return asyncResult;
      } else {
        // 同步脚本：直接执行
        final jsResult = _jsRuntime!.evaluate(wrappedScript);
        // 对齐原项目 Rhino 行为：JS 执行错误时返回 null
        // flutter_js 的 evaluate 不会抛出异常，而是通过 isError 标记错误，
        // 需检查 isError 避免错误消息字符串（如 "SyntaxError:..."）进入搜索结果
        if (jsResult.isError) {
          _logJsError(jsResult);
          return null;
        }
        // 对齐原项目 Rhino 行为：JS 返回 null/undefined 时应返回 Dart null
        // flutter_js 的 stringResult 对 null/undefined 返回字面字符串 "null"，
        // 需通过 rawResult 判断真实 null
        if (jsResult.rawResult == null) {
          return null;
        }
        return jsResult.stringResult;
      }
    } catch (e) {
      return null;
    }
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

  /// 保存数据
  ///
  /// [key] 键
  /// [value] 值
  /// 返回：保存的值
  String put(String key, String value) {
    if (key == 'bookName' || key == 'title') {
      // 变量在特定情况下会被覆盖
    }

    // 尝试保存到各个对象
    //
    // 此前这里先 `(_ruleData as dynamic).putVariable(...)`，紧接着又
    // `_ruleData?.putVariable(...)` —— 同一对象、同一方法被写了两次。
    // dynamic 版本还多了个 `book.putVariable != null` 判断，而 _ruleData 的
    // 静态类型就是 RuleDataInterface?，方法必然存在，该判断恒真。
    // 删掉冗余的 dynamic 分支，保留强类型调用。
    _chapter?.putVariable(key, value);
    _ruleData?.putVariable(key, value);

    if (_source != null && _source is Map) {
      (_source as Map)[key] = value;
    }

    return value;
  }

  /// 获取保存的数据（同步方法 - 对齐原项目 fun get(key: String): String）
  ///
  /// [key] 键
  /// 返回：保存的值，不存在返回空字符串
  String get(String key) {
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
    final searchResult = await WebBook.preciseSearchAwait(
      bookSource,
      book.name,
      book.author,
    );
    if (searchResult != null) {
      book.bookUrl = searchResult.bookUrl;
      // 复制 variableMap（对应原项目 it.variableMap.forEach）
      searchResult.variableMap.forEach((key, value) {
        book.putVariable(key, value);
      });
    }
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
