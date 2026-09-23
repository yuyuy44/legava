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
import '../../data/entities/book_source.dart'; // BookSource
import '../../exceptions/no_stack_trace_exception.dart'; // NoStackTraceException
import '../../helpers/cache_manager.dart'; // cachePutMemory, cacheGetFromMemory 等
import '../../helpers/http/str_response.dart'; // StrResponse
import '../../helpers/http/cookie_store.dart';
import '../../helpers/js_bridge.dart';
import '../../helpers/js_extensions.dart';
import '../../helpers/js_packages.dart'; // JsPackages（Packages.java.* 兼容层）
import '../../utils/json_extensions.dart';
import '../../utils/map_extensions.dart';
import '../../utils/network_utils.dart'; // NetworkUtils
import '../../utils/string_extensions.dart';
import '../../utils/app_i18n.dart'; // AppI18n
import '../web_book/web_book.dart'; // WebBook
import 'analyze_by_jsonpath.dart';
import 'analyze_by_jsoup.dart' hide SourceRule;
import 'analyze_by_regex.dart';
import 'analyze_by_xpath.dart';
import 'rule_data_interface.dart';
import 'source_rule.dart';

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
    _isJSON = content is html.Element ? false : content.toString().isJson();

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
        result = await _executeRuleForElementsAsync(sourceRule, rule, result);

        // 替换正则
        if (result != null && sourceRule.replaceRegex.isNotEmpty) {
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

  /// HTML实体解码（对应原项目 StringEscapeUtils.unescapeHtml4）
  ///
  /// 支持完整的 HTML4 实体集：
  /// - 数字实体引用：&#123; 和 &#x1A;
  /// - 命名实体引用：&nbsp;, &lt;, &gt;, &amp;, &quot;, &apos;, &copy; 等 200+ 个 HTML4 实体
  String _htmlUnescape(String str) {
    final result = StringBuffer();
    int i = 0;
    while (i < str.length) {
      if (str[i] == '&' && i + 1 < str.length) {
        // 尝试找到分号结束
        int semiIndex = str.indexOf(';', i + 1);
        if (semiIndex != -1 && semiIndex - i <= 12) {
          // 实体长度一般不超过12
          final entity = str.substring(i, semiIndex + 1);
          final decoded = _decodeEntity(entity);
          if (decoded != null) {
            result.write(decoded);
            i = semiIndex + 1;
            continue;
          }
        }
      }
      result.write(str[i]);
      i++;
    }
    return result.toString();
  }

  /// 解码单个HTML实体
  static String? _decodeEntity(String entity) {
    if (entity.length < 3 || !entity.endsWith(';')) return null;

    final content = entity.substring(1, entity.length - 1); // 去掉 & 和 ;

    // 数字实体引用 &#123; 或 &#x1A;
    if (content.startsWith('#')) {
      final numPart = content.substring(1);
      if (numPart.isEmpty) return null;
      int? codePoint;
      if (numPart.toLowerCase().startsWith('x')) {
        // 十六进制 &#x1A;
        codePoint = int.tryParse(numPart.substring(1), radix: 16);
      } else {
        // 十进制 &#123;
        codePoint = int.tryParse(numPart, radix: 10);
      }
      if (codePoint != null && codePoint > 0 && codePoint <= 0x10FFFF) {
        return String.fromCharCode(codePoint);
      }
      return null;
    }

    // 命名实体引用 - 查表
    final codePoint = _htmlEntityMap[content];
    if (codePoint != null) {
      return String.fromCharCode(codePoint);
    }
    return null;
  }

  /// HTML4 命名实体映射表（对应 org.apache.commons.text.StringEscapeUtils.unescapeHtml4 支持的实体集）
  static const Map<String, int> _htmlEntityMap = {
    // ISO 8859-1 symbols
    'nbsp': 0x00A0,
    'iexcl': 0x00A1,
    'cent': 0x00A2,
    'pound': 0x00A3,
    'curren': 0x00A4,
    'yen': 0x00A5,
    'brvbar': 0x00A6,
    'sect': 0x00A7,
    'uml': 0x00A8,
    'copy': 0x00A9,
    'ordf': 0x00AA,
    'laquo': 0x00AB,
    'not': 0x00AC,
    'shy': 0x00AD,
    'reg': 0x00AE,
    'macr': 0x00AF,
    'deg': 0x00B0,
    'plusmn': 0x00B1,
    'sup2': 0x00B2,
    'sup3': 0x00B3,
    'acute': 0x00B4,
    'micro': 0x00B5,
    'para': 0x00B6,
    'middot': 0x00B7,
    'cedil': 0x00B8,
    'sup1': 0x00B9,
    'ordm': 0x00BA,
    'raquo': 0x00BB,
    'frac14': 0x00BC,
    'frac12': 0x00BD,
    'frac34': 0x00BE,
    'iquest': 0x00BF,
    // ISO 8859-1 characters
    'Agrave': 0x00C0,
    'Aacute': 0x00C1,
    'Acirc': 0x00C2,
    'Atilde': 0x00C3,
    'Auml': 0x00C4,
    'Aring': 0x00C5,
    'AElig': 0x00C6,
    'Ccedil': 0x00C7,
    'Egrave': 0x00C8,
    'Eacute': 0x00C9,
    'Ecirc': 0x00CA,
    'Euml': 0x00CB,
    'Igrave': 0x00CC,
    'Iacute': 0x00CD,
    'Icirc': 0x00CE,
    'Iuml': 0x00CF,
    'ETH': 0x00D0,
    'Ntilde': 0x00D1,
    'Ograve': 0x00D2,
    'Oacute': 0x00D3,
    'Ocirc': 0x00D4,
    'Otilde': 0x00D5,
    'Ouml': 0x00D6,
    'times': 0x00D7,
    'Oslash': 0x00D8,
    'Ugrave': 0x00D9,
    'Uacute': 0x00DA,
    'Ucirc': 0x00DB,
    'Uuml': 0x00DC,
    'Yacute': 0x00DD,
    'THORN': 0x00DE,
    'szlig': 0x00DF,
    'agrave': 0x00E0,
    'aacute': 0x00E1,
    'acirc': 0x00E2,
    'atilde': 0x00E3,
    'auml': 0x00E4,
    'aring': 0x00E5,
    'aelig': 0x00E6,
    'ccedil': 0x00E7,
    'egrave': 0x00E8,
    'eacute': 0x00E9,
    'ecirc': 0x00EA,
    'euml': 0x00EB,
    'igrave': 0x00EC,
    'iacute': 0x00ED,
    'icirc': 0x00EE,
    'iuml': 0x00EF,
    'eth': 0x00F0,
    'ntilde': 0x00F1,
    'ograve': 0x00F2,
    'oacute': 0x00F3,
    'ocirc': 0x00F4,
    'otilde': 0x00F5,
    'ouml': 0x00F6,
    'divide': 0x00F7,
    'oslash': 0x00F8,
    'ugrave': 0x00F9,
    'uacute': 0x00FA,
    'ucirc': 0x00FB,
    'uuml': 0x00FC,
    'yacute': 0x00FD,
    'thorn': 0x00FE,
    'yuml': 0x00FF,
    // Math symbols (HTML4)
    'fnof': 0x0192,
    'Alpha': 0x0391,
    'Beta': 0x0392,
    'Gamma': 0x0393,
    'Delta': 0x0394,
    'Epsilon': 0x0395,
    'Zeta': 0x0396,
    'Eta': 0x0397,
    'Theta': 0x0398,
    'Iota': 0x0399,
    'Kappa': 0x039A,
    'Lambda': 0x039B,
    'Mu': 0x039C,
    'Nu': 0x039D,
    'Xi': 0x039E,
    'Omicron': 0x039F,
    'Pi': 0x03A0,
    'Rho': 0x03A1,
    'Sigma': 0x03A3,
    'Tau': 0x03A4,
    'Upsilon': 0x03A5,
    'Phi': 0x03A6,
    'Chi': 0x03A7,
    'Psi': 0x03A8,
    'Omega': 0x03A9,
    'alpha': 0x03B1,
    'beta': 0x03B2,
    'gamma': 0x03B3,
    'delta': 0x03B4,
    'epsilon': 0x03B5,
    'zeta': 0x03B6,
    'eta': 0x03B7,
    'theta': 0x03B8,
    'iota': 0x03B9,
    'kappa': 0x03BA,
    'lambda': 0x03BB,
    'mu': 0x03BC,
    'nu': 0x03BD,
    'xi': 0x03BE,
    'omicron': 0x03BF,
    'pi': 0x03C0,
    'rho': 0x03C1,
    'sigmaf': 0x03C2,
    'sigma': 0x03C3,
    'tau': 0x03C4,
    'upsilon': 0x03C5,
    'phi': 0x03C6,
    'chi': 0x03C7,
    'psi': 0x03C8,
    'omega': 0x03C9,
    'thetasym': 0x03D1,
    'upsih': 0x03D2,
    'piv': 0x03D6,
    // General punctuation
    'bull': 0x2022,
    'hellip': 0x2026,
    'prime': 0x2032,
    'Prime': 0x2033,
    'oline': 0x203E,
    'frasl': 0x2044,
    // Letterlike symbols
    'weierp': 0x2118,
    'image': 0x2111,
    'real': 0x211C,
    'trade': 0x2122,
    'alefsym': 0x2135,
    // Arrows
    'larr': 0x2190,
    'uarr': 0x2191,
    'rarr': 0x2192,
    'darr': 0x2193,
    'harr': 0x2194,
    'crarr': 0x21B5,
    'lArr': 0x21D0,
    'uArr': 0x21D1,
    'rArr': 0x21D2,
    'dArr': 0x21D3,
    'hArr': 0x21D4,
    // Mathematical operators
    'forall': 0x2200,
    'part': 0x2202,
    'exist': 0x2203,
    'empty': 0x2205,
    'nabla': 0x2207,
    'isin': 0x2208,
    'notin': 0x2209,
    'ni': 0x220B,
    'prod': 0x220F,
    'sum': 0x2211,
    'minus': 0x2212,
    'lowast': 0x2217,
    'radic': 0x221A,
    'prop': 0x221D,
    'infin': 0x221E,
    'ang': 0x2220,
    'and': 0x2227,
    'or': 0x2228,
    'cap': 0x2229,
    'cup': 0x222A,
    'int': 0x222B,
    'there4': 0x2234,
    'sim': 0x223C,
    'cong': 0x2245,
    'asymp': 0x2248,
    'ne': 0x2260,
    'equiv': 0x2261,
    'le': 0x2264,
    'ge': 0x2265,
    'sub': 0x2282,
    'sup': 0x2283,
    'nsub': 0x2284,
    'sube': 0x2286,
    'supe': 0x2287,
    'oplus': 0x2295,
    'otimes': 0x2297,
    'perp': 0x22A5,
    'sdot': 0x22C5,
    // Miscellaneous technical
    'lceil': 0x2308,
    'rceil': 0x2309,
    'lfloor': 0x230A,
    'rfloor': 0x230B,
    'lang': 0x2329,
    'rang': 0x232A,
    // Geometric shapes
    'loz': 0x25CA,
    // Miscellaneous symbols
    'spades': 0x2660,
    'clubs': 0x2663,
    'hearts': 0x2665,
    'diams': 0x2666,
    // Latin Extended-B
    'OElig': 0x0152,
    'oelig': 0x0153,
    'Scaron': 0x0160,
    'scaron': 0x0161,
    'Yuml': 0x0178,
    // Spacing Modifier Letters
    'circ': 0x02C6,
    'tilde': 0x02DC,
    // General Punctuation
    'ensp': 0x2000,
    'emsp': 0x2001,
    'thinsp': 0x2009,
    'zwnj': 0x200C,
    'zwj': 0x200D,
    'lrm': 0x200E,
    'rlm': 0x200F,
    'ndash': 0x2013,
    'mdash': 0x2014,
    'lsquo': 0x2018,
    'rsquo': 0x2019,
    'sbquo': 0x201A,
    'ldquo': 0x201C,
    'rdquo': 0x201D,
    'bdquo': 0x201E,
    'dagger': 0x2020,
    'Dagger': 0x2021,
    'permil': 0x2030,
    'lsaquo': 0x2039,
    'rsaquo': 0x203A,
    // XML predefined entities
    'lt': 0x003C,
    'gt': 0x003E,
    'amp': 0x0026,
    'apos': 0x0027,
    'quot': 0x0022,
  };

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
      _lastJsResult = result; // 供 java.getString 按当前结果求值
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
        return null;
      }
      // 对齐原项目 Rhino 行为：JS 返回 null/undefined 时应返回 Dart null
      // flutter_js 的 stringResult 对 null/undefined 返回字面字符串 "null"，
      // 需通过 rawResult 判断真实 null，避免搜索解析出现 "null" 字面条目
      if (jsResult.rawResult == null) {
        return null;
      }
      return jsResult.stringResult;
    } catch (e) {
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

  /// 确保JS引擎已初始化并注册了所有桥接方法
  void _ensureJsEngine() {
    if (_jsRuntime != null) return;

    // 创建QuickJsRuntime2（同步引擎）
    // 走 JsEngineManager.createRuntime()，确保与别处一致地具备
    // XMLHttpRequest + fetch 能力。
    _jsRuntime = JsEngineManager.createRuntime();

    // 预先求值书源的 jsLib（对应原项目 source.getShareScope()）。
    //
    // 原项目会把 jsLib 执行进一个共享作用域，规则脚本在该作用域内运行，
    // 因此可直接调用 jsLib 定义的函数与变量（如七猫源的 QM_TAGS、qmTag()）。
    // 此处若不求值，所有依赖 jsLib 的规则都会因「函数未定义」而失败——
    // 这类书源的发现页/搜索/目录会整块不可用。
    final jsLib = _source?.jsLib;
    if (jsLib != null && jsLib.trim().isNotEmpty) {
      try {
        _jsRuntime!.evaluate(jsLib);
      } catch (e) {
        // jsLib 本身求值失败不应阻断后续规则执行
      }
    }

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

    // java.getString(rule)：以当前 result 为内容求值一条规则。
    //
    // 书源规则里常见 `java.getString('$.update_time')` 这类写法
    //（如七猫源的书籍信息规则），缺少它时相关字段会取不到值。
    _jsBridge!.register('javaGetString', (args) {
      if (args is List && args.isNotEmpty) {
        return getString(args[0].toString(), mContent: _lastJsResult);
      }
      return '';
    });

    // 注册 Rhino `Packages.java.*` 兼容层。
    //
    // 大量真实书源的 jsLib / 规则直接使用 Java 类
    //（MessageDigest、Base64、Cipher、Inflater、org.jsoup.Jsoup 等），
    // QuickJS 无 Java 互操作能力，缺少兼容层这些书源会整块不可用。
    JsPackages.registerTo(_jsBridge!);
    _jsRuntime!.evaluate(JsPackages.jsSource);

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

    // 注册 cache 桥接方法（对齐原项目 bindings["cache"] = CacheManager）
    // 由于 JS 引擎无法直接调用 Dart 方法，通过桥接注册 cache.get/put/getFile/putFile/delete
    // 注意：原项目 CacheManager 方法是同步的，Flutter 中数据库操作必须异步，
    // 因此采用"同步写内存 + 异步写磁盘"策略（与 cachePutSync 一致）
    _jsBridge!.register('cacheGet', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        // 同步从内存缓存获取（对应原项目 CacheManager.get 的快速路径）
        final memoryValue = cacheGetFromMemory(key);
        if (memoryValue != null) {
          return memoryValue.toString();
        }
        // 内存未命中时返回空字符串（异步数据库读取无法在同步方法中完成）
        // 触发异步读取到内存，下次调用可命中
        _triggerAsyncCacheGet(key);
      }
      return '';
    });

    _jsBridge!.register('cachePut', (args) {
      if (args is List && args.length >= 2) {
        final key = args[0].toString();
        final value = args[1].toString();
        final saveTime = args.length >= 3 ? (args[2] as num).toInt() : 0;
        // 同步写入内存缓存 + 异步写入磁盘（对应原项目 CacheManager.put）
        cachePutSync(key, value, saveTime: saveTime);
        return true;
      }
      return false;
    });

    _jsBridge!.register('cacheGetFile', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        // 同步从内存缓存获取
        final memoryValue = cacheGetFromMemory(key);
        if (memoryValue != null) {
          return memoryValue.toString();
        }
        // 内存未命中时返回 null（异步文件读取无法在同步方法中完成）
      }
      return null;
    });

    _jsBridge!.register('cachePutFile', (args) {
      if (args is List && args.length >= 2) {
        final key = args[0].toString();
        final value = args[1].toString();
        final saveTime = args.length >= 3 ? (args[2] as num).toInt() : 0;
        // 同步写入内存缓存 + 异步写入文件（对应原项目 CacheManager.putFile）
        cachePutSync(key, value, saveTime: saveTime);
        return true;
      }
      return false;
    });

    _jsBridge!.register('cacheDelete', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        // 同步删除内存缓存 + 异步删除磁盘缓存（对应原项目 CacheManager.delete）
        cacheDeleteMemory(key);
        _triggerAsyncCacheDelete(key);
        return true;
      }
      return false;
    });

    // 注册 reGetBook 和 refreshTocUrl 桥接方法（对应原项目 java.reGetBook / java.refreshTocUrl）
    // 这两个方法只能在 preUpdateJs 中调用，涉及网络请求，使用异步注册
    _jsBridge!.registerAsync('javaReGetBook', (args) async {
      await reGetBook();
      return null;
    });

    _jsBridge!.registerAsync('javaRefreshTocUrl', (args) async {
      await refreshTocUrl();
      return null;
    });

    // 注册 result 元素桥接方法（对齐原项目 JS 中 result 为 JSoup Element/Elements 对象）
    //
    // 原项目中 bindings["result"] = result 直接将 JSoup Element/Elements Java 对象传入 JS，
    // JS 代码可调用 result.text()、result.select()、result.attr() 等方法。
    // Flutter 的 QuickJS 无法直接暴露 Dart 对象，因此通过桥接方法提供等效能力。
    _jsBridge!.register('_resultText', (args) {
      if (args is List && args.isNotEmpty) {
        return _bridgeElementText(args[0].toString());
      }
      return '';
    });

    _jsBridge!.register('_resultOwnText', (args) {
      if (args is List && args.isNotEmpty) {
        return _bridgeElementOwnText(args[0].toString());
      }
      return '';
    });

    _jsBridge!.register('_resultSelect', (args) {
      if (args is List && args.length >= 2) {
        final htmlStr = args[0].toString();
        final cssSelector = args[1].toString();
        return _bridgeElementSelect(htmlStr, cssSelector);
      }
      return <String>[];
    });

    _jsBridge!.register('_resultAttr', (args) {
      if (args is List && args.length >= 2) {
        final htmlStr = args[0].toString();
        final attrName = args[1].toString();
        return _bridgeElementAttr(htmlStr, attrName);
      }
      return '';
    });

    _jsBridge!.register('_resultHtml', (args) {
      if (args is List && args.isNotEmpty) {
        return _bridgeElementHtml(args[0].toString());
      }
      return '';
    });
  }

  /// 触发异步缓存读取（fire-and-forget，结果写入内存供下次同步读取）
  void _triggerAsyncCacheGet(String key) {
    unawaited(cacheGet(key)
        .then((value) {
          if (value != null && value.isNotEmpty) {
            cachePutMemory(key, value);
          }
        })
        .catchError((_) {}));
  }

  /// 触发异步缓存删除（fire-and-forget）
  void _triggerAsyncCacheDelete(String key) {
    unawaited(cacheDelete(key).catchError((_) {}));
  }

  // ==================== result 元素桥接方法 ====================
  //
  // 对齐原项目 JS 中 result 为 JSoup Element/Elements 对象的行为。
  // 原项目 bindings["result"] = result 直接将 Java 对象传入 JS，
  // JS 可调用 .text()、.select()、.attr() 等 JSoup 方法。
  // Flutter 通过桥接方法在 Dart 侧解析 HTML，提供等效能力。

  /// 解析 HTML 字符串，返回文本内容（对齐 JSoup Element.text()）
  String _bridgeElementText(String htmlStr) {
    try {
      final doc = parser.parse(htmlStr);
      final body = doc.body;
      if (body == null) return '';
      // 移除 script 和 style 标签内容（对齐 JSoup Element.text() 行为）
      body.querySelectorAll('script').forEach((el) => el.remove());
      body.querySelectorAll('style').forEach((el) => el.remove());
      final text = body.text.trim();
      return text;
    } catch (e) {
      return '';
    }
  }

  /// 解析 HTML 字符串，返回直接文本内容（对齐 JSoup Element.ownText()）
  String _bridgeElementOwnText(String htmlStr) {
    try {
      final doc = parser.parse(htmlStr);
      final body = doc.body;
      if (body == null) return '';
      // ownText 返回元素直接文本节点（不含子元素的文本）
      // body 的直接子节点中，第一个元素是原始元素，需从该元素获取 ownText
      final rootElement = body.children.isNotEmpty ? body.children.first : null;
      if (rootElement != null) {
        final directTexts = rootElement.nodes
            .whereType<html.Text>()
            .map((n) => n.text.trim())
            .where((t) => t.isNotEmpty);
        return directTexts.join(' ');
      }
      // 没有子元素，返回 body 的直接文本
      final directTexts = body.nodes
          .whereType<html.Text>()
          .map((n) => n.text.trim())
          .where((t) => t.isNotEmpty);
      return directTexts.join(' ');
    } catch (e) {
      return '';
    }
  }

  /// 解析 HTML 字符串，应用 CSS 选择器，返回匹配元素的外部 HTML 列表
  /// （对齐 JSoup Element.select() 返回 Elements 对象）
  ///
  /// JSoup 的 Element.select() 搜索元素的后代（不含元素自身），
  /// 因此从根元素的第一个子元素开始搜索，而非从 body 开始。
  List<String> _bridgeElementSelect(String htmlStr, String cssSelector) {
    try {
      final doc = parser.parse(htmlStr);
      final body = doc.body;
      if (body == null) return <String>[];
      // 从根元素（body 的第一个元素子节点）搜索后代，对齐 JSoup Element.select()
      final rootElement = body.children.isNotEmpty ? body.children.first : null;
      if (rootElement != null) {
        final elements = rootElement.querySelectorAll(cssSelector);
        return elements.map((e) => e.outerHtml).toList();
      }
      // 没有根元素（纯文本内容），返回空
      return <String>[];
    } catch (e) {
      return <String>[];
    }
  }

  /// 解析 HTML 字符串，返回第一个元素的属性值
  /// （对齐 JSoup Element.attr()）
  String _bridgeElementAttr(String htmlStr, String attrName) {
    try {
      final doc = parser.parse(htmlStr);
      final body = doc.body;
      if (body == null) return '';
      // 从根元素获取属性
      final rootElement = body.children.isNotEmpty ? body.children.first : null;
      if (rootElement != null) {
        return rootElement.attributes[attrName] ?? '';
      }
      return '';
    } catch (e) {
      return '';
    }
  }

  /// 解析 HTML 字符串，返回内部 HTML（对齐 JSoup Element.html()）
  String _bridgeElementHtml(String htmlStr) {
    try {
      final doc = parser.parse(htmlStr);
      final body = doc.body;
      if (body == null) return '';
      // 返回根元素的内部 HTML
      final rootElement = body.children.isNotEmpty ? body.children.first : null;
      if (rootElement != null) {
        return rootElement.innerHtml;
      }
      return body.innerHtml;
    } catch (e) {
      return '';
    }
  }

  /// 构建 bindings 脚本（对齐原项目 buildScriptBindings）
  String _buildBindingsScript(dynamic result) {
    final bindingsScript = StringBuffer();

    // 补齐引擎缺失的内置对象。
    //
    // structuredClone：QuickJS-ng 未提供（实测 typeof 为 undefined）。
    // 这里用 JSON 深拷贝近似——足以覆盖书源规则里常见的纯数据对象，
    // 不支持循环引用、Date/Map/Set 等类型（原项目 Rhino 亦无此函数，
    // 书源规则极少使用）。
    bindingsScript.writeln('''
      if (typeof structuredClone === 'undefined') {
        var structuredClone = function(v) {
          return (v === null || typeof v !== 'object')
            ? v : JSON.parse(JSON.stringify(v));
        };
      }
    ''');

    // bindings["java"] = JsExtensions 实例
    // 对齐原项目：java 变量提供所有 JsExtensions 方法
    //
    // 其中 getString 以当前 result 为内容求值一条规则，
    // 供书源里 java.getString('...') 这类写法使用。
    bindingsScript.writeln('''
      var java = {
        put: function(key, value) { return javaPut(key, value); },
        get: function(key) { return javaGet(key); },
        getString: function(rule) { return javaGetString(rule); },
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
        setCookie: function(url, cookie) { return cookieSetCookie(url, cookie); },
        reGetBook: function() { return javaReGetBook(); },
        refreshTocUrl: function() { return javaRefreshTocUrl(); }
      };
    ''');

    // bindings["cookie"] = CookieStore（提供 getCookie 和 setCookie 方法）
    bindingsScript.writeln('''
      var cookie = {
        getCookie: function(domain) { return cookieGetCookie(domain); },
        setCookie: function(url, cookie) { return cookieSetCookie(url, cookie); }
      };
    ''');

    // bindings["cache"] = CacheManager（对齐原项目 bindings["cache"] = CacheManager）
    // 通过桥接方法调用 Dart 端的 CacheManager 实现
    bindingsScript.writeln('''
      var cache = {
        get: function(key) {
          var args = Array.prototype.slice.call(arguments);
          return cacheGet(args);
        },
        put: function(key, value) {
          var args = Array.prototype.slice.call(arguments);
          return cachePut(args);
        },
        getFile: function(key) {
          var args = Array.prototype.slice.call(arguments);
          return cacheGetFile(args);
        },
        putFile: function(key, value) {
          var args = Array.prototype.slice.call(arguments);
          return cachePutFile(args);
        },
        delete: function(key) {
          var args = Array.prototype.slice.call(arguments);
          return cacheDelete(args);
        }
      };
    ''');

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
        bindingsScript.writeln(
          'var source = ${_toJsonString(_source.toString())};',
        );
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
    //
    // 对齐原项目：原项目 bindings["result"] = result 直接将 JSoup Element/Elements Java 对象传入 JS，
    // JS 代码可调用 result.text()、result.select()、result.attr() 等方法。
    // Flutter 的 QuickJS 无法直接暴露 Dart 对象，因此：
    // - 当 result 是 html.Element 时，创建 JS 包装对象提供 JSoup Element 接口
    // - 当 result 是 List<html.Element> 时，创建 JS 包装数组提供 JSoup Elements 接口
    // - 其他类型直接序列化（对齐原项目行为）
    bindingsScript.writeln('''
      // JSoup Element 包装函数（对齐 JSoup org.jsoup.nodes.Element）
      function _wrapElement(htmlStr) {
        var _h = htmlStr;
        var obj = {
          text: function() { return _resultText([_h]); },
          ownText: function() { return _resultOwnText([_h]); },
          select: function(cssSelector) { return _wrapElements(_resultSelect([_h, cssSelector])); },
          attr: function(name) { return _resultAttr([_h, name]); },
          html: function() { return _resultHtml([_h]); },
          outerHtml: function() { return _h; },
          toString: function() { return _h; },
          valueOf: function() { return _h; }
        };
        return obj;
      }
      // JSoup Elements 包装函数（对齐 JSoup org.jsoup.select.Elements，继承 ArrayList<Element>）
      function _wrapElements(htmlStrs) {
        var arr = htmlStrs || [];
        var elements = arr.map(function(h) { return _wrapElement(h); });
        // 添加 JSoup Elements 方法
        elements.text = function() {
          return this.map(function(e) { return e.text(); }).filter(function(t) { return t.length > 0; }).join('');
        };
        elements.eachText = function() {
          return this.map(function(e) { return e.text(); }).filter(function(t) { return t.length > 0; });
        };
        elements.select = function(cssSelector) {
          var results = [];
          for (var i = 0; i < this.length; i++) {
            var subs = this[i].select(cssSelector);
            for (var j = 0; j < subs.length; j++) {
              results.push(subs[j]);
            }
          }
          return _wrapElementsFromWrappers(results);
        };
        elements.attr = function(name) {
          if (this.length === 0) return '';
          return this[0].attr(name);
        };
        elements.html = function() {
          return this.map(function(e) { return e.html(); }).join('');
        };
        elements.outerHtml = function() {
          return this.map(function(e) { return e.outerHtml(); }).join('');
        };
        elements.first = function() {
          return this.length > 0 ? this[0] : null;
        };
        elements.size = function() {
          return this.length;
        };
        elements.isEmpty = function() {
          return this.length === 0;
        };
        elements.toString = function() {
          return this.map(function(e) { return e.outerHtml(); }).join('');
        };
        elements.valueOf = function() {
          return this.toString();
        };
        return elements;
      }
      // 从已包装的 Element 数组创建 Elements（内部使用）
      function _wrapElementsFromWrappers(wrappers) {
        var elements = wrappers || [];
        elements.text = function() {
          return this.map(function(e) { return e.text(); }).filter(function(t) { return t.length > 0; }).join('');
        };
        elements.eachText = function() {
          return this.map(function(e) { return e.text(); }).filter(function(t) { return t.length > 0; });
        };
        elements.select = function(cssSelector) {
          var results = [];
          for (var i = 0; i < this.length; i++) {
            var subs = this[i].select(cssSelector);
            for (var j = 0; j < subs.length; j++) {
              results.push(subs[j]);
            }
          }
          return _wrapElementsFromWrappers(results);
        };
        elements.attr = function(name) {
          if (this.length === 0) return '';
          return this[0].attr(name);
        };
        elements.html = function() {
          return this.map(function(e) { return e.html(); }).join('');
        };
        elements.outerHtml = function() {
          return this.map(function(e) { return e.outerHtml(); }).join('');
        };
        elements.first = function() {
          return this.length > 0 ? this[0] : null;
        };
        elements.size = function() {
          return this.length;
        };
        elements.isEmpty = function() {
          return this.length === 0;
        };
        elements.toString = function() {
          return this.map(function(e) { return e.outerHtml(); }).join('');
        };
        elements.valueOf = function() {
          return this.toString();
        };
        return elements;
      }
    ''');

    if (result is html.Element) {
      // 单个 html.Element：创建 JSoup Element 包装
      final htmlStr = jsonEncode(result.outerHtml);
      bindingsScript.writeln('var result = _wrapElement($htmlStr);');
    } else if (result is List && result.isNotEmpty && result.every((e) => e is html.Element)) {
      // List<html.Element>：创建 JSoup Elements 包装
      final htmlStrs = jsonEncode(result.map((e) => (e as html.Element).outerHtml).toList());
      bindingsScript.writeln('var result = _wrapElements($htmlStrs);');
    } else if (result is StrResponse) {
      // 注入为对象而非字符串。
      //
      // 原项目（Rhino）把响应对象直接放入 bindings，书源规则普遍通过
      // `result.body` 访问响应体（尤其 loginCheckJs，如「77读书」源）。
      // 而通用的 _toJsonString 分支会把对象转成其 toString() 字符串，
      // 导致 `result.body` 取到 undefined，规则失效。
      bindingsScript.writeln(
        'var result = ${jsonEncode(result.toJsonBindings())};',
      );
    } else {
      bindingsScript.writeln('var result = ${_toJsonString(result)};');
    }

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
      bindingsScript.writeln(
        'var src = ${_toJsonString(_content.toString())};',
      );
    }

    // bindings["nextChapterUrl"] = nextChapterUrl
    if (_nextChapterUrl != null && _nextChapterUrl!.isNotEmpty) {
      bindingsScript.writeln(
        'var nextChapterUrl = ${_toJsonString(_nextChapterUrl)};',
      );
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

  // ==================== 异步调用检测/预处理正则（static final 避免重复编译）====================
  // 原项目 Rhino 引擎使用 runBlocking 同步调用，无需检测；
  // Flutter QuickJS 引擎不支持同步阻塞，需检测并预处理为 async/await

  /// java.ajax( / java.webView( （允许 java 与方法名之间有空格）
  static final RegExp _javaAjaxRegex = RegExp(r'java\s*\.\s*ajax\s*\(');
  static final RegExp _javaWebViewRegex = RegExp(r'java\s*\.\s*webView\s*\(');

  /// 独立 ajaxAsync( / webViewAsync( / ajax( / webView(
  static final RegExp _ajaxAsyncRegex = RegExp(r'\bajaxAsync\s*\(');
  static final RegExp _webViewAsyncRegex = RegExp(r'\bwebViewAsync\s*\(');
  static final RegExp _ajaxRegex = RegExp(r'\bajax\s*\(');
  static final RegExp _webViewRegex = RegExp(r'\bwebView\s*\(');

  /// 预处理：在 java.ajax( / java.webView( 等前添加 await（避免重复添加）
  static final RegExp _awaitJavaAjaxRegex = RegExp(r'(?<!await\s)java\.ajax\(');
  static final RegExp _awaitJavaWebViewRegex = RegExp(r'(?<!await\s)java\.webView\(');
  static final RegExp _awaitJavaAjaxAsyncRegex = RegExp(r'(?<!await\s)java\.ajaxAsync\(');
  static final RegExp _awaitJavaWebViewAsyncRegex = RegExp(r'(?<!await\s)java\.webViewAsync\(');

  /// 预处理：独立 ajax( / webView( / ajaxAsync( / webViewAsync(（不在 java. 后面）
  static final RegExp _standaloneAjaxRegex = RegExp(r'(?<!\.)(?<!\w)ajax\s*\(');
  static final RegExp _standaloneWebViewRegex = RegExp(r'(?<!\.)(?<!\w)webView\s*\(');
  static final RegExp _standaloneAjaxAsyncRegex = RegExp(r'(?<!\.)(?<!\w)ajaxAsync\s*\(');
  static final RegExp _standaloneWebViewAsyncRegex = RegExp(r'(?<!\.)(?<!\w)webViewAsync\s*\(');

  /// 检测JS脚本是否包含异步调用（ajax/webView等）
  bool _containsAsyncCall(String script) {
    // 检测 java.ajax()、java.webView() 等异步调用
    // 也检测直接的 ajax()、webView() 调用
    if (script.contains(_javaAjaxRegex)) return true;
    if (script.contains(_javaWebViewRegex)) return true;
    if (script.contains(_ajaxAsyncRegex)) return true;
    if (script.contains(_webViewAsyncRegex)) return true;
    // 检测独立的 ajax()/webView() 调用（不在 java. 后面的）
    // 通过排除 java.ajax 模式来检测
    final ajaxMatches = _ajaxRegex.allMatches(script);
    final javaAjaxMatches = _javaAjaxRegex.allMatches(script);
    if (ajaxMatches.length > javaAjaxMatches.length) return true;
    final webViewMatches = _webViewRegex.allMatches(script);
    final javaWebViewMatches = _javaWebViewRegex.allMatches(script);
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
      _awaitJavaAjaxRegex,
      (match) => 'await java.ajax(',
    );

    // 替换 java.webView(...) 为 await java.webView(...)
    processed = processed.replaceAllMapped(
      _awaitJavaWebViewRegex,
      (match) => 'await java.webView(',
    );

    // 替换 java.ajaxAsync(...) 为 await java.ajaxAsync(...)
    processed = processed.replaceAllMapped(
      _awaitJavaAjaxAsyncRegex,
      (match) => 'await java.ajaxAsync(',
    );

    // 替换 java.webViewAsync(...) 为 await java.webViewAsync(...)
    processed = processed.replaceAllMapped(
      _awaitJavaWebViewAsyncRegex,
      (match) => 'await java.webViewAsync(',
    );

    // 替换独立的 ajax(...) 调用（不在 java. 后面的）
    // 使用负向零宽断言避免匹配 java.ajax
    processed = processed.replaceAllMapped(
      _standaloneAjaxRegex,
      (match) => 'await ajax(',
    );

    // 替换独立的 webView(...) 调用
    processed = processed.replaceAllMapped(
      _standaloneWebViewRegex,
      (match) => 'await webView(',
    );

    // 替换独立的 ajaxAsync(...) 调用
    processed = processed.replaceAllMapped(
      _standaloneAjaxAsyncRegex,
      (match) => 'await ajaxAsync(',
    );

    // 替换独立的 webViewAsync(...) 调用
    processed = processed.replaceAllMapped(
      _standaloneWebViewAsyncRegex,
      (match) => 'await webViewAsync(',
    );

    return processed;
  }

  /// 正则替换
  String _replaceRegex(String text, SourceRule sourceRule) {
    if (sourceRule.replaceRegex.isEmpty) return text;

    // 检查缓存（对齐原项目 compileRegexCache，使用 getOrPutLimit 限制大小为 16）
    final regex = _compileRegexCache(sourceRule.replaceRegex);
    if (regex == null) {
      // 对齐原项目: regex 编译失败时, replaceFirst 返回 replacement, 非 first 返回原文本
      // 但原项目 replaceFirst 分支中 regex==null 时走不到, 因为前面已 return text
      // 这里保持与原项目一致: regex 为 null 时返回原文本
      return text;
    }

    if (sourceRule.replaceFirst) {
      // 对齐原项目: ##match##replace### 获取第一个匹配到的结果并进行替换
      // 原项目: matcher.find() ? matcher.group(0)!!.replaceFirst(regex, replacement) : ""
      // 即: 找到第一个匹配, 返回 replacement (展开 $1,$2 回引); 未找到返回空串
      try {
        final match = regex.firstMatch(text);
        if (match == null) {
          return '';
        }
        // matcher.group(0)!!.replaceFirst(regex, replacement) 相当于:
        // 对整个匹配文本应用替换, 结果就是 replacement 展开 $1,$2 回引
        return _expandReplacement(sourceRule.replacement, match);
      } catch (e) {
        // 对齐原项目 runCatching 失败时返回 replacement
        return sourceRule.replacement;
      }
    } else {
      // 对齐原项目: ##match##replace 替换所有匹配
      // 原项目: result.replace(regex, replacement)
      // 注意: Java/Kotlin 的 replace 会展开 $1,$2 回引, Dart 的 replaceAll 不会
      // 需要使用 replaceAllMapped 手动展开回引
      try {
        return text.replaceAllMapped(
          regex,
          (match) => _expandReplacement(sourceRule.replacement, match),
        );
      } catch (e) {
        // 对齐原项目 runCatching 失败时使用字符串替换 (不展开回引)
        return text.replaceAll(sourceRule.replaceRegex, sourceRule.replacement);
      }
    }
  }

  /// 展开替换字符串中的 $1, $2 等回引
  /// 对齐 Java/Kotlin 的 Matcher.appendReplacement 行为
  /// 支持: $0 (完整匹配), $1-$9 (捕获组), $$ (字面$)
  String _expandReplacement(String replacement, Match match) {
    if (!replacement.contains('\$')) {
      return replacement;
    }
    // 处理 $$ (字面$) 和 $0-$9 (回引)
    final result = StringBuffer();
    final backrefRegex = RegExp(r'\$(\$|\d+)');
    var lastEnd = 0;
    for (final m in backrefRegex.allMatches(replacement)) {
      result.write(replacement.substring(lastEnd, m.start));
      final token = m.group(1)!;
      if (token == '\$') {
        result.write('\$');
      } else {
        final groupIndex = int.parse(token);
        if (groupIndex <= match.groupCount) {
          result.write(match.group(groupIndex) ?? '');
        } else {
          // 回引超出范围, 保留原样
          result.write(m.group(0));
        }
      }
      lastEnd = m.end;
    }
    result.write(replacement.substring(lastEnd));
    return result.toString();
  }

  /// 编译正则并缓存（对应原项目 compileRegexCache）
  ///
  /// 使用 getOrPutLimit 限制缓存大小为 16，避免内存泄漏
  /// 同时缓存编译失败的正则（null），避免重复尝试编译
  RegExp? _compileRegexCache(String regexStr) {
    return _regexCache.getOrPutLimit(regexStr, 16, () {
      try {
        return RegExp(regexStr);
      } catch (e) {
        return null;
      }
    });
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
  ///
  /// 对齐原项目 AnalyzeRule.kt Line 234/323: 直接调用 NetworkUtils.getAbsoluteURL
  /// 复用 NetworkUtils.getAbsoluteURL 中已有的 HTML 内容、@js:、javascript: 等特殊情况处理，
  /// 避免 Dart Uri.parse/Uri.resolve 比 Java URL 类更严格而抛出 FormatException。
  String _getAbsoluteURL(String baseUrl, String url) {
    return NetworkUtils.getAbsoluteURL(baseUrl, url);
  }

  /// 转换为JSON字符串
  ///
  /// 使用 jsonEncode 正确转义所有特殊字符（反斜杠、双引号、换行符、制表符等），
  /// 避免注入到 JS 中时导致 SyntaxError: unexpected end of string。
  /// 对齐原项目 Rhino 的 ScriptableObject.putProperty 行为（自动处理转义）。
  String _toJsonString(dynamic value) {
    if (value == null) return 'null';
    if (value is String) return jsonEncode(value);
    if (value is num) return value.toString();
    if (value is bool) return value.toString();
    return jsonEncode(value.toString());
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
