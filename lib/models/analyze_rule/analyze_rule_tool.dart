/// 规则解析引擎工具类 - 对应原 Android 项目的 model/analyzeRule/AnalyzeRule.kt
///
/// 负责解析书源规则，从网页/JSON/XML中提取数据
///
/// 这是一个普通类（非Riverpod），可在业务逻辑中直接使用
library;

import 'dart:async';
import 'dart:collection';

import 'package:flutter_js/flutter_js.dart'; // JavascriptRuntime, QuickJsRuntime2

import '../../data/entities/book_chapter.dart'; // BookChapter
import '../../helpers/http/cookie_store.dart';
import '../../helpers/js_bridge.dart';
import '../../helpers/js_extensions.dart';
import '../../utils/json_extensions.dart';
import 'analyze_by_jsonpath.dart';
import 'analyze_by_jsoup.dart' hide SourceRule;
import 'analyze_by_regex.dart';
import 'analyze_by_xpath.dart';
import 'rule_data_interface.dart';
import 'source_rule.dart';

/// JsExtensions 的包装类，用于实例化
class _JsExtensionsWrapper with JsExtensions {
  @override
  dynamic source;

  _JsExtensionsWrapper({this.source});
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

  /// JavaScript引擎（同步模式 - 与原项目Rhino对齐）
  JavascriptRuntime? _jsRuntime;
  JsBridge? _jsBridge;

  /// 构造函数
  AnalyzeRule({
    RuleDataInterface? ruleData,
    dynamic source,
    bool preUpdateJs = false,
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
      print('URL($url) error: $e');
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
    return await getStringListFromRulesAsync(ruleList, mContent: mContent, isUrl: isUrl);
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
            } else {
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
  Future<String> getStringAsync(String? ruleStr, {dynamic mContent, bool isUrl = false}) async {
    if (ruleStr == null || ruleStr.isEmpty) return '';

    final ruleList = splitSourceRule(ruleStr);
    return await getStringFromRulesAsync(ruleList, mContent: mContent, isUrl: isUrl);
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
          await sourceRule.makeUpRuleAsync(result);

          if (result == null) continue;

          final rule = sourceRule.rule;
          if (rule.isNotEmpty || sourceRule.replaceRegex.isEmpty) {
            result = await _executeRuleAsync(sourceRule, rule, result, isUrl: isUrl);
          }

          // 处理替换
          if (sourceRule.replaceRegex.isNotEmpty) {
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
        result = await _executeRuleForElementsAsync(sourceRule, rule, result);

        // 替换正则
        if (sourceRule.replaceRegex.isNotEmpty) {
          result = _replaceRegex(result.toString(), sourceRule);
        }
      }
    }

    return result;
  }

  /// 获取元素列表（异步版本）
  Future<List<dynamic>> getElementsAsync(String ruleStr) async {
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
        result = await _executeRuleForElementsAsync(sourceRule, rule, result);
      }
    }

    if (result == null) return [];
    if (result is List) return result;
    return [result];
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
            } else {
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
  String getString(String? ruleStr, {dynamic mContent, bool isUrl = false}) {
    if (ruleStr == null || ruleStr.isEmpty) return '';

    final ruleList = splitSourceRule(ruleStr);
    return getStringFromRules(ruleList, mContent: mContent, isUrl: isUrl);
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
          if (sourceRule.replaceRegex.isNotEmpty) {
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

  /// HTML实体解码（对应原项目 StringEscapeUtils.unescapeHtml4）
  String _htmlUnescape(String str) {
    return str
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
  }

  /// 获取单个元素
  ///
  /// [ruleStr] 规则字符串
  /// 返回：解析后的元素，失败返回 null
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
        result = _executeRuleForElements(sourceRule, rule, result);

        // 替换正则
        if (sourceRule.replaceRegex.isNotEmpty) {
          result = _replaceRegex(result.toString(), sourceRule);
        }
      }
    }

    return result;
  }

  /// 获取元素列表
  ///
  /// [ruleStr] 规则字符串
  List<dynamic> getElements(String ruleStr) {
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
        result = _executeRuleForElements(sourceRule, rule, result);
      }
    }

    if (result == null) return [];
    if (result is List) return result;
    return [result];
  }

  // ==================== 规则分割 ====================

  /// JS嵌入规则正则（对应原项目 AppPattern.JS_PATTERN）
  /// 匹配三种嵌入JS的格式：
  /// 1. `<js>...</js>` - 标签式嵌入（对应原项目 JS_PATTERN group(1)）
  /// 2. `@js:...` - 冒号式嵌入（对应原项目 JS_PATTERN group(2)）
  /// 3. `@js(...)` - 括号式嵌入（Flutter扩展，与 `<js>...</js>` 等效）
  static final RegExp _jsPattern = RegExp(
    r'<js>([\w\W]*?)</js>|@js:([\w\W]*)|@js\(([\w\W]*?)\)',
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
    var mMode = AnalyzeMode.Default;
    var start = 0;

    // 仅首字符为:时为AllInOne（Regex模式）
    // 对齐原项目: if (allInOne && ruleStr.startsWith(":"))
    if (getElements && ruleStr.startsWith(':')) {
      mMode = AnalyzeMode.Regex;
      _isRegex = true;
      start = 1;
    } else if (_isRegex) {
      mMode = AnalyzeMode.Regex;
    }

    // 使用 JS_PATTERN 分离嵌入的 JS 代码（对齐原项目核心逻辑）
    final jsMatcher = _jsPattern.allMatches(ruleStr);
    for (final match in jsMatcher) {
      // JS匹配之前的非JS部分
      if (match.start > start) {
        final tmp = ruleStr.substring(start, match.start).trim();
        if (tmp.isNotEmpty) {
          ruleList.add(SourceRule(this, tmp, mode: mMode));
        }
      }

      // JS代码作为独立规则（对应原项目: SourceRule(jsMatcher.group(2) ?: jsMatcher.group(1), Mode.Js)）
      // group(1): <js>...</js> 中的内容
      // group(2): @js:... 中的内容
      // group(3): @js(...) 中的内容
      final jsCode = match.group(2) ?? match.group(1) ?? match.group(3) ?? '';
      ruleList.add(SourceRule(this, jsCode, mode: AnalyzeMode.Js));

      start = match.end;
    }

    // 处理最后一个JS匹配之后的剩余部分
    if (ruleStr.length > start) {
      final tmp = ruleStr.substring(start).trim();
      if (tmp.isNotEmpty) {
        ruleList.add(SourceRule(this, tmp, mode: mMode));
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
    // 检查缓存
    if (_stringRuleCache.containsKey(rule)) {
      return _stringRuleCache[rule]!;
    }

    // 创建新的 SourceRule
    final sourceRule = SourceRule(this, rule);
    final rules = [sourceRule];

    // 缓存（限制最多 16 个）
    if (_stringRuleCache.length < 16) {
      _stringRuleCache[rule] = rules;
    }

    return rules;
  }

  // ==================== 内部方法 ====================

  /// 执行规则
  dynamic _executeRule(SourceRule sourceRule, String rule, dynamic content, {bool isUrl = false}) {
    switch (sourceRule.mode) {
      case AnalyzeMode.Js:
        return _evalJS(rule, content);
      case AnalyzeMode.Json:
        return _getAnalyzeByJSonPath(content).getString(rule);
      case AnalyzeMode.XPath:
        return _getAnalyzeByXPath(content).getString(rule);
      case AnalyzeMode.Regex:
        return _getAnalyzeByRegex(content.toString(), rule);
      default: // AnalyzeMode.Default
        // 对齐原项目：isUrl 时使用 getString0 只取第一个结果
        if (isUrl) {
          return _getAnalyzeByJSoup(content).getString0(rule, cssMode: true);
        }
        return _getAnalyzeByJSoup(content).getString(rule, cssMode: true);
    }
  }

  /// 执行规则获取元素
  dynamic _executeRuleForElements(
    SourceRule sourceRule,
    String rule,
    dynamic content,
  ) {
    switch (sourceRule.mode) {
      case AnalyzeMode.Regex:
        final patterns = rule.split('&&').map((p) => p.trim()).toList();
        return AnalyzeByRegex.getElements(content.toString(), patterns);
      case AnalyzeMode.Json:
        return _getAnalyzeByJSonPath(content).getElements(rule);
      case AnalyzeMode.XPath:
        return _getAnalyzeByXPath(content).getElements(rule);
      case AnalyzeMode.Js:
        // JS模式不返回元素列表
        return _evalJS(rule, content);
      default: // AnalyzeMode.Default
        return _getAnalyzeByJSoup(content).getElements(rule, cssMode: true);
    }
  }

  /// 执行规则（异步版本 - 支持ajax/webView等异步操作）
  Future<dynamic> _executeRuleAsync(SourceRule sourceRule, String rule, dynamic content, {bool isUrl = false}) async {
    switch (sourceRule.mode) {
      case AnalyzeMode.Js:
        return await evalJSAsync(rule, result: content);
      case AnalyzeMode.Json:
        return _getAnalyzeByJSonPath(content).getString(rule);
      case AnalyzeMode.XPath:
        return _getAnalyzeByXPath(content).getString(rule);
      case AnalyzeMode.Regex:
        return _getAnalyzeByRegex(content.toString(), rule);
      default: // AnalyzeMode.Default
        // 对齐原项目：isUrl 时使用 getString0 只取第一个结果
        if (isUrl) {
          return _getAnalyzeByJSoup(content).getString0(rule, cssMode: true);
        }
        return _getAnalyzeByJSoup(content).getString(rule, cssMode: true);
    }
  }

  /// 执行规则获取元素（异步版本）
  Future<dynamic> _executeRuleForElementsAsync(
    SourceRule sourceRule,
    String rule,
    dynamic content,
  ) async {
    switch (sourceRule.mode) {
      case AnalyzeMode.Regex:
        final patterns = rule.split('&&').map((p) => p.trim()).toList();
        return AnalyzeByRegex.getElements(content.toString(), patterns);
      case AnalyzeMode.Json:
        return _getAnalyzeByJSonPath(content).getElements(rule);
      case AnalyzeMode.XPath:
        return _getAnalyzeByXPath(content).getElements(rule);
      case AnalyzeMode.Js:
        // JS模式不返回元素列表
        return await evalJSAsync(rule, result: content);
      default: // AnalyzeMode.Default
        return _getAnalyzeByJSoup(content).getElements(rule, cssMode: true);
    }
  }

  /// 获取XPath解析器（带缓存）
  AnalyzeByXPath _getAnalyzeByXPath(dynamic o) {
    if (o != _content) {
      return AnalyzeByXPath(o);
    } else {
      _analyzeByXPath ??= AnalyzeByXPath(_content!);
      return _analyzeByXPath!;
    }
  }

  /// 获取JSoup解析器（带缓存）
  AnalyzeByJSoup _getAnalyzeByJSoup(dynamic o) {
    if (o != _content) {
      return AnalyzeByJSoup(o);
    } else {
      _analyzeByJSoup ??= AnalyzeByJSoup(_content!);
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

  /// 执行JavaScript（同步 - 与原项目Rhino完全对齐）
  ///
  /// [script] JavaScript脚本
  /// [result] 传入的结果对象
  ///
  /// 返回: 脚本执行结果
  ///
  /// 对齐原项目 AnalyzeRule.evalJS 的 bindings：
  /// java, cookie, cache, source, book, result, baseUrl,
  /// chapter, title, src, nextChapterUrl, rssArticle
  dynamic _evalJS(String script, dynamic result) {
    try {
      // 懒初始化：首次使用时创建引擎并注册JsExtensions
      _ensureJsEngine();

      // 注入所有 bindings 变量（对齐原项目 buildScriptBindings）
      final bindingsScript = _buildBindingsScript(result);

      // 检测脚本是否包含异步操作（ajax/webView等）
      final needsAsync = _containsAsyncCall(script);

      if (needsAsync) {
        // 包含异步操作的脚本：
        // 由于 _evalJS 是同步方法，无法真正 await 异步结果，
        // 这里将脚本包装为 async IIFE 执行，但同步返回值会是 Promise 对象。
        // 调用方如需获取异步结果，应使用 evalJSAsync() 方法。
        final preprocessed = _preprocessJsForAsync(script);
        final wrappedScript = '$bindingsScript$preprocessed';

        // 将脚本包装在 async IIFE 中以支持 await 语法
        final asyncWrappedScript = '(async function() { $wrappedScript })();';

        // 执行异步脚本（evaluate 会立即返回，结果为 Promise）
        _jsRuntime!.evaluate(asyncWrappedScript);

        // 同步上下文下无法等待 Promise 完成
        // 返回 null，调用方应使用 evalJSAsync() 获取异步结果
        return null;
      }

      // 同步脚本：直接执行
      final wrappedScript = '$bindingsScript$script';
      final jsResult = _jsRuntime!.evaluate(wrappedScript);

      // 获取返回值
      // flutter_js 的 evaluate 不会抛出异常，而是通过 isError 标记错误
      // 对齐原项目：JS 执行错误时返回 null
      if (jsResult.isError) {
        print('JS执行错误: ${jsResult.stringResult}');
        return null;
      }
      return jsResult.stringResult;
    } catch (e) {
      print('JS执行错误: $e');
      return null;
    }
  }

  /// 执行JavaScript（异步版本 - 支持ajax/webView等异步操作）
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
        final resultHandler = '_evalAsyncResult_${DateTime.now().millisecondsSinceEpoch}';
        _jsBridge!.register(resultHandler, (args) {
          if (!completer.isCompleted) {
            completer.complete(args);
          }
        });

        // 包装异步脚本：执行完成后通过 sendMessage 返回结果
        final asyncWrappedScript = '''
          (async function() {
            try {
              var __asyncResult = await (async function() {
                $wrappedScript
              })();
              sendMessage('$resultHandler', JSON.stringify(__asyncResult));
            } catch (e) {
              sendMessage('$resultHandler', JSON.stringify('ERROR: ' + e));
            }
          })();
        ''';

        _jsRuntime!.evaluate(asyncWrappedScript);

        // 等待异步结果（超时30秒）
        final asyncResult = await completer.future.timeout(
          const Duration(seconds: 30),
          onTimeout: () => null,
        );
        return asyncResult;
      } else {
        // 同步脚本：直接执行
        final jsResult = _jsRuntime!.evaluate(wrappedScript);
        return jsResult.stringResult;
      }
    } catch (e) {
      print('JS异步执行错误: $e');
      return null;
    }
  }

  /// 确保JS引擎已初始化并注册了所有桥接方法
  void _ensureJsEngine() {
    if (_jsRuntime != null) return;

    // 创建QuickJsRuntime2（同步引擎）
    _jsRuntime = getJavascriptRuntime(forceJavascriptCoreOnAndroid: false);

    // 同步注册JsExtensions
    final jsExt = _source != null
        ? _createJsExtensionsWithSource(_source)
        : _JsExtensionsWrapper();
    _jsBridge = JsBridge(_jsRuntime!, jsExt: jsExt);
    _jsBridge!.registerAllSync(); // 同步注册！

    // 注册 java.put 和 java.get 桥接方法
    _jsBridge!.register('javaPut', (args) {
      if (args is List && args.length >= 2) {
        final key = args[0].toString();
        final value = args[1].toString();
        return put(key, value);
      }
      return '';
    });

    _jsBridge!.register('javaGet', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        return get(key);
      }
      return '';
    });

    // 注册 cookie 桥接方法
    _jsBridge!.register('cookieGetCookie', (args) {
      if (args is List && args.isNotEmpty) {
        final domain = args[0].toString();
        return cookieStore.getCookie(domain) ?? '';
      }
      return '';
    });

    _jsBridge!.register('cookieSetCookie', (args) {
      if (args is List && args.length >= 2) {
        final url = args[0].toString();
        final cookie = args[1].toString();
        cookieStore.setCookie(url, cookie);
        return true;
      }
      return false;
    });
  }

  /// 构建 bindings 脚本（对齐原项目 buildScriptBindings）
  String _buildBindingsScript(dynamic result) {
    final bindingsScript = StringBuffer();

    // bindings["java"] = JsExtensions 实例
    // 对齐原项目：java 变量提供所有 JsExtensions 方法
    bindingsScript.writeln('''
      var java = {
        put: function(key, value) { return javaPut(key, value); },
        get: function(key) { return javaGet(key); },
        ajax: function(url) { return ajax(url); },
        ajaxAsync: function(url) { return ajaxAsync(url); },
        webView: function(html, url, js) { return webView(html, url, js); },
        webViewAsync: function(html, url, js) { return webViewAsync(html, url, js); },
        base64Encode: function(str) { return base64Encode(str); },
        base64Decode: function(str) { return base64Decode(str); },
        md5: function(str) { return md5(str); },
        sha256: function(str) { return sha256(str); },
        sha1: function(str) { return sha1(str); },
        encodeURI: function(str) { return encodeURI(str); },
        decodeURI: function(str) { return decodeURI(str); },
        escape: function(str) { return escape(str); },
        htmlEncode: function(str) { return htmlEncode(str); },
        htmlDecode: function(str) { return htmlDecode(str); },
        unicodeEscape: function(str) { return unicodeEscape(str); },
        unicodeUnescape: function(str) { return unicodeUnescape(str); },
        isJson: function(str) { return isJson(str); },
        log: function(msg) { return log(msg); },
        uuid: function() { return uuid(); },
        timestamp: function() { return timestamp(); },
        formatDate: function(ts, fmt) { return formatDate(ts, fmt); },
        getCookie: function(tag) { return cookieGetCookie(tag); },
        setCookie: function(url, cookie) { return cookieSetCookie(url, cookie); }
      };
    ''');

    // bindings["cookie"] = CookieStore（提供 getCookie 和 setCookie 方法）
    bindingsScript.writeln('''
      var cookie = {
        getCookie: function(domain) { return cookieGetCookie(domain); },
        setCookie: function(url, cookie) { return cookieSetCookie(url, cookie); }
      };
    ''');

    // bindings["cache"] = CacheManager（简化：注入空对象，复杂操作通过java.get/put）
    bindingsScript.writeln('var cache = {};');

    // bindings["baseUrl"] = baseUrl
    if (_baseUrl != null && _baseUrl!.isNotEmpty) {
      bindingsScript.writeln('var baseUrl = ${_toJsonString(_baseUrl)};');
    }

    // bindings["source"] = source
    if (_source != null) {
      try {
        final sourceJson = JsonExtensions.encodeCompact(_source);
        bindingsScript.writeln('var source = $sourceJson;');
      } catch (e) {
        bindingsScript.writeln('var source = ${_toJsonString(_source.toString())};');
      }
    }

    // bindings["book"] = ruleData as? Book
    final book = _ruleData;
    if (book != null) {
      try {
        final bookJson = JsonExtensions.encodeCompact(book);
        bindingsScript.writeln('var book = $bookJson;');
      } catch (e) {
        bindingsScript.writeln('var book = {};');
      }
    }

    // bindings["result"] = result
    bindingsScript.writeln('var result = ${_toJsonString(result)};');

    // bindings["chapter"] = chapter
    if (_chapter != null) {
      try {
        final chapterJson = JsonExtensions.encodeCompact(_chapter);
        bindingsScript.writeln('var chapter = $chapterJson;');
      } catch (e) {
        bindingsScript.writeln('var chapter = {};');
      }
    }

    // bindings["title"] = chapter?.title
    if (_chapter != null && _chapter!.title.isNotEmpty) {
      bindingsScript.writeln('var title = ${_toJsonString(_chapter!.title)};');
    }

    // bindings["src"] = content
    if (_content != null) {
      bindingsScript.writeln('var src = ${_toJsonString(_content.toString())};');
    }

    // bindings["nextChapterUrl"] = nextChapterUrl
    if (_nextChapterUrl != null && _nextChapterUrl!.isNotEmpty) {
      bindingsScript.writeln('var nextChapterUrl = ${_toJsonString(_nextChapterUrl)};');
    }

    // bindings["rssArticle"] = rssArticle
    final rssArticle = _ruleData;
    if (rssArticle != null) {
      try {
        final articleJson = JsonExtensions.encodeCompact(rssArticle);
        bindingsScript.writeln('var rssArticle = $articleJson;');
      } catch (e) {
        // rssArticle 可能不是 RssArticle 类型，跳过
      }
    }

    return bindingsScript.toString();
  }

  /// 检测JS脚本是否包含异步调用（ajax/webView等）
  bool _containsAsyncCall(String script) {
    // 检测 java.ajax()、java.webView() 等异步调用
    // 也检测直接的 ajax()、webView() 调用
    // 使用简单模式匹配，避免复杂 lookbehind
    if (script.contains(RegExp(r'java\s*\.\s*ajax\s*\('))) return true;
    if (script.contains(RegExp(r'java\s*\.\s*webView\s*\('))) return true;
    if (script.contains(RegExp(r'\bajaxAsync\s*\('))) return true;
    if (script.contains(RegExp(r'\bwebViewAsync\s*\('))) return true;
    // 检测独立的 ajax()/webView() 调用（不在 java. 后面的）
    // 通过排除 java.ajax 模式来检测
    final ajaxMatches = RegExp(r'\bajax\s*\(').allMatches(script);
    final javaAjaxMatches = RegExp(r'java\s*\.\s*ajax\s*\(').allMatches(script);
    if (ajaxMatches.length > javaAjaxMatches.length) return true;
    final webViewMatches = RegExp(r'\bwebView\s*\(').allMatches(script);
    final javaWebViewMatches =
        RegExp(r'java\s*\.\s*webView\s*\(').allMatches(script);
    if (webViewMatches.length > javaWebViewMatches.length) return true;
    return false;
  }

  /// 预处理JS代码，将同步ajax/webView调用转换为异步模式
  ///
  /// 原项目的Rhino引擎支持 runBlocking 同步调用，
  /// Flutter的QuickJS引擎不支持同步阻塞，因此需要：
  /// 1. 在 java.ajax() 前添加 await
  /// 2. 在 java.webView() 前添加 await
  /// 3. 将整个脚本包装在 async IIFE 中
  String _preprocessJsForAsync(String script) {
    var processed = script;

    // 替换 java.ajax(...) 为 await java.ajax(...)
    // 注意：避免重复添加 await（已经是 await java.ajax 的情况）
    processed = processed.replaceAllMapped(
      RegExp(r'(?<!await\s)java\.ajax\('),
      (match) => 'await java.ajax(',
    );

    // 替换 java.webView(...) 为 await java.webView(...)
    processed = processed.replaceAllMapped(
      RegExp(r'(?<!await\s)java\.webView\('),
      (match) => 'await java.webView(',
    );

    // 替换 java.ajaxAsync(...) 为 await java.ajaxAsync(...)
    processed = processed.replaceAllMapped(
      RegExp(r'(?<!await\s)java\.ajaxAsync\('),
      (match) => 'await java.ajaxAsync(',
    );

    // 替换 java.webViewAsync(...) 为 await java.webViewAsync(...)
    processed = processed.replaceAllMapped(
      RegExp(r'(?<!await\s)java\.webViewAsync\('),
      (match) => 'await java.webViewAsync(',
    );

    // 替换独立的 ajax(...) 调用（不在 java. 后面的）
    // 使用负向零宽断言避免匹配 java.ajax
    processed = processed.replaceAllMapped(
      RegExp(r'(?<!\.)(?<!\w)ajax\s*\('),
      (match) => 'await ajax(',
    );

    // 替换独立的 webView(...) 调用
    processed = processed.replaceAllMapped(
      RegExp(r'(?<!\.)(?<!\w)webView\s*\('),
      (match) => 'await webView(',
    );

    // 替换独立的 ajaxAsync(...) 调用
    processed = processed.replaceAllMapped(
      RegExp(r'(?<!\.)(?<!\w)ajaxAsync\s*\('),
      (match) => 'await ajaxAsync(',
    );

    // 替换独立的 webViewAsync(...) 调用
    processed = processed.replaceAllMapped(
      RegExp(r'(?<!\.)(?<!\w)webViewAsync\s*\('),
      (match) => 'await webViewAsync(',
    );

    return processed;
  }

  /// 正则替换
  String _replaceRegex(String text, SourceRule sourceRule) {
    if (sourceRule.replaceRegex.isEmpty) return text;

    // 检查缓存
    RegExp? regex = _regexCache[sourceRule.replaceRegex];
    if (regex == null) {
      try {
        regex = RegExp(sourceRule.replaceRegex);
        _regexCache[sourceRule.replaceRegex] = regex;
      } catch (e) {
        return text;
      }
    }

    if (sourceRule.replaceFirst) {
      return text.replaceFirst(regex, sourceRule.replacement);
    } else {
      return text.replaceAll(regex, sourceRule.replacement);
    }
  }

  /// 存储变量
  void _putRule(Map<String, String> putMap) {
    if (putMap.isEmpty) return;

    // 遍历并存储所有变量
    for (final entry in putMap.entries) {
      put(entry.key, entry.value);
    }
  }

  /// 判断是否为Data URL
  bool _isDataUrl(String url) {
    return url.startsWith('data:');
  }

  /// 获取绝对URL
  String _getAbsoluteURL(String baseUrl, String url) {
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    if (url.startsWith('//')) {
      return 'https:$url';
    }
    if (url.startsWith('/')) {
      final uri = Uri.parse(baseUrl);
      return '${uri.scheme}://${uri.host}$url';
    }
    // 相对路径
    final lastSlash = baseUrl.lastIndexOf('/');
    if (lastSlash > 0) {
      return '${baseUrl.substring(0, lastSlash + 1)}$url';
    }
    return url;
  }

  /// 转换为JSON字符串
  String _toJsonString(dynamic value) {
    if (value == null) return 'null';
    if (value is String) return '"${value.replaceAll('"', '\\"')}"';
    if (value is num) return value.toString();
    if (value is bool) return value.toString();
    return value.toString();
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

  // ==================== 数据存取方法 ====================

  /// 保存数据
  ///
  /// [key] 键
  /// [value] 值
  /// 返回：保存的值
  String put(String key, String value) {
    if (key == 'bookName' || key == 'title') {
      print('≡变量 $key 在特定情况下会被覆盖，建议使用其他键名');
    }

    // 尝试保存到各个对象
    _chapter?.putVariable(key, value);
    final book = _ruleData as dynamic;
    if (book != null && book.putVariable != null) {
      book.putVariable(key, value);
    }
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
      final book = _ruleData as dynamic;
      if (book != null && book.name != null) {
        return book.name.toString();
      }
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

    final book = _ruleData as dynamic;
    if (book != null && book.getVariable != null) {
      value = book.getVariable(key);
      if (value != null && value.isNotEmpty) return value;
    }

    if (_ruleData is RuleDataInterface) {
      value = (_ruleData as RuleDataInterface).getVariable(key);
      if (value.isNotEmpty) return value;
    }

    if (_source != null && _source is Map) {
      value = (_source as Map)[key]?.toString();
      if (value != null && value.isNotEmpty) return value;
    }

    return '';
  }
}
