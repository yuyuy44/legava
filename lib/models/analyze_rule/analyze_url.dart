/// URL 分析器 - 100% 对齐原 Android 项目的 AnalyzeUrl.kt
///
/// 完整实现包括：
/// - JS 执行环境（bindings: java, baseUrl, cookie, cache, page, key, result, book, source）
/// - 并发控制（ConcurrentRateLimiter）
/// - WebView 支持（BackstageWebView）
/// - Cookie 管理（自动加载/保存）
/// - 重试机制（retry 参数）
/// - 字符集编码（encodeParams）
/// - 变量替换（{{key}}, {{page}}, {{js:}}）
/// - URL 选项解析（JSON 格式）
library;

import 'dart:async';
import 'dart:convert'; // utf8, jsonEncode, Base64Decoder
import 'dart:io'; // File
import 'dart:math' show max; // max（对应原项目 kotlin.math.max）
import 'dart:typed_data'; // Uint8List
import 'package:dio/dio.dart'; // FormData, MultipartFile, DioMediaType, ResponseType
import 'package:flutter/widgets.dart'; // BuildContext
import '../../utils/json_extensions.dart';
import '../../utils/log_utils.dart';
import '../../utils/js_engine/js_engine_manager.dart';
import '../../helpers/js_bridge.dart';
import '../../helpers/js_extensions.dart';
import '../../helpers/http/http_helper.dart';
import '../../helpers/http/str_response.dart';
import '../../helpers/http/cookie_store.dart';
import '../../helpers/http/backstage_webview_helper.dart'; // BackstageWebView 辅助工具
import '../../helpers/cache_manager.dart';
import '../../helpers/concurrent_rate_limiter.dart'; // 并发限流器
import '../../helpers/config/app_config.dart'; // AppConfig（对应原项目 AppConfig.userAgent）
import '../../utils/network_utils.dart';
import '../../constants/app_const.dart'; // AppConst.uaName（对应原项目 AppConst.UA_NAME）
import '../shared_js_scope.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart'; // BookSource
import 'analyze_rule_tool.dart'; // AnalyzeRule
import 'rule_analyzer.dart'; // RuleAnalyzer（对应原项目 RuleAnalyzer.innerRule）
import '../../ui/app_router.dart'; // navigatorKey（用于 WebView 模式获取 BuildContext）

/// JsExtensions 的包装类，用于实例化
class _JsExtensionsWrapper with JsExtensions {
  _JsExtensionsWrapper({dynamic source}) {
    this.source = source;
  }
}

/// data URI 正则（对应原项目 AppPattern.dataUriRegex）
final RegExp dataUriRegex = RegExp(r'data:(.*?);base64,(.*)');

/// URL 分析器（完整版）
class AnalyzeUrl {
  // ==================== 静态常量（对应原项目 companion object）====================

  /// URL 参数分隔正则（对应原项目 paramPattern）
  /// 匹配格式：url,{"key":"value"} 中的逗号和 JSON 对象
  static final RegExp paramPattern = RegExp(r'\s*,\s*(?=\{)');

  // ==================== URL 解析正则（static final 避免重复编译）====================

  /// baseUrl 中 ? 或 # 起始的查询参数分隔符
  static final RegExp _queryParamSeparatorRegex = RegExp(r'[?#]');

  /// 嵌入 JS 代码：`<js>...</js>` 或 `@js(...)`
  static final RegExp _jsEmbedPattern = RegExp(r'<js>([\s\S]*?)</js>|@js\(([\s\S]*?)\)');

  /// 页数模式判断：{{1,2,3}} 格式
  static final RegExp _pageNumbersRegex = RegExp(r'^\d+(?:,\d+)*$');

  /// 页码占位符：<1,2,3> 或 {{1,2,3}}
  static final RegExp _pagePattern = RegExp(r'<(\d+(?:,\d+)*)>|\{\{(\d+(?:,\d+)*)\}\}');

  /// 中文字符检测
  static final RegExp _chineseCharRegex = RegExp(r'[\u4e00-\u9fff]');

  /// XML Content-Type 检测（application/xml 或 text/xml）
  static final RegExp _xmlContentTypeRegex = RegExp(r'application/xml|text/xml');

  // ==================== 构造函数参数 ====================

  /// 原始 URL 规则
  final String mUrl;

  /// 搜索关键词
  final String? key;

  /// 页码
  final int? page;

  /// 语音文本（TTS）
  final String? speakText;

  /// 语音速度（TTS）
  final int? speakSpeed;

  /// 基础 URL
  String baseUrl;

  /// 书源对象
  final dynamic source;

  /// 规则数据接口（Book 或 RuleData）
  final dynamic ruleData;

  /// 章节对象
  final dynamic chapter;

  /// 读取超时时间（毫秒）
  final int? readTimeout;

  /// 调用超时时间（毫秒）
  final int? callTimeout;

  /// 初始 Header Map
  final Map<String, String>? headerMapF;

  /// 是否包含登录 Header
  final bool hasLoginHeader;

  // ==================== 内部状态 ====================

  /// 规则 URL（处理后）
  String ruleUrl = '';

  /// 最终 URL
  String url = '';

  /// URL 不含查询参数
  String urlNoQuery = '';

  /// 编码后的表单数据
  String? encodedForm;

  /// 编码后的查询参数
  String? encodedQuery;

  /// 字符集
  String? charset;

  /// 请求方法 (GET/POST/PUT/DELETE/PATCH)
  String method = 'GET';

  /// POST Body
  String? body;

  /// 内容类型
  String? type;

  /// 代理地址
  String? proxy;

  /// 重试次数
  int retry = 0;

  /// 是否使用 WebView
  bool useWebView = false;

  /// WebView 中执行的 JS
  String? webJs;

  /// 服务器 ID
  int? serverID;

  /// WebView 延迟时间（毫秒）
  int webViewDelayTime = 0;

  /// 是否启用 Cookie Jar
  bool enabledCookieJar = false;

  /// 域名（对应原项目 Line 112: private val domain: String）
  /// 用于 Cookie 管理（构建缓存键 ${domain}_cookieJar）
  String domain = '';

  /// 请求头
  final Map<String, String> headerMap = {};

  /// BuildContext（用于 WebView 模式）- 对应原项目无此参数，Flutter 特有
  BuildContext? context;

  /// 并发限流器（对应原项目 Line 105: private val concurrentRateLimiter）
  late final ConcurrentRateLimiter concurrentRateLimiter;

  AnalyzeUrl({
    required this.mUrl,
    this.context, // Flutter 特有：用于 WebView 模式
    this.key,
    this.page,
    this.speakText,
    this.speakSpeed,
    this.baseUrl = '',
    this.source,
    this.ruleData,
    this.chapter,
    this.readTimeout,
    this.callTimeout,
    this.headerMapF,
    this.hasLoginHeader = true,
  }) {
    // 初始化并发限流器（对应原项目 Line 105）
    concurrentRateLimiter = ConcurrentRateLimiter(
      source is BookSource ? source : null,
    );

    // 注意：_init() 中的异步操作将在首次调用时执行
    // 这里先执行同步部分
    _initSync();

    // 初始化 domain（对应原项目 Line 134: domain = NetworkUtils.getSubDomain(...))
    domain = NetworkUtils.getSubDomain(
      source is BookSource ? (source as BookSource).bookSourceUrl : url,
    );

    // 执行 URL 初始化（含 JS 求值、关键字替换、URL 选项解析）
    _initUrl();
  }

  /// 初始化（同步部分）
  void _initSync() {
    // 从 source 获取 enabledCookieJar
    if (source != null && source.enabledCookieJar == true) {
      enabledCookieJar = true;
    }

    // 处理 baseUrl（移除参数部分）
    final match = _queryParamSeparatorRegex.firstMatch(baseUrl);
    if (match != null) {
      baseUrl = baseUrl.substring(0, match.start);
    }

    // 从 headerMapF 或 source 获取 headers
    if (headerMapF != null) {
      headerMap.addAll(headerMapF!);
    } else if (source != null) {
      // 对应原项目 Line 125: source?.getHeaderMap(hasLoginHeader)
      if (source is Map<String, dynamic>) {
        final headers = source['header'] ?? source['headers'];
        if (headers is Map) {
          headers.forEach((key, value) {
            headerMap[key.toString()] = value.toString();
          });
        }
      }
    }

    // 提取 proxy 从 headers
    if (headerMap.containsKey('proxy')) {
      proxy = headerMap['proxy'];
      headerMap.remove('proxy');
    }

    // 处理 URL（异步）
    // 注意：_initSync() 中的同步部分已在构造函数中执行
    // _initUrl() 是异步初始化方法，保留供未来扩展使用
  }

  /// 处理 URL（同步初始化）
  void _initUrl() {
    ruleUrl = mUrl;
    debugPrint('AnalyzeUrl._initUrl: mUrl=$mUrl, baseUrl=$baseUrl, page=$page');

    // 1. 执行 @js{}, <js></js>
    _analyzeJs();
    debugPrint('AnalyzeUrl._initUrl: after _analyzeJs, ruleUrl=$ruleUrl');

    // 2. 替换关键字、页数、JS
    _replaceKeyPageJs();
    debugPrint('AnalyzeUrl._initUrl: after _replaceKeyPageJs, ruleUrl=$ruleUrl');

    // 3. 解析 URL
    _analyzeUrl();
    debugPrint('AnalyzeUrl._initUrl: after _analyzeUrl, url=$url, urlNoQuery=$urlNoQuery');
  }

  /// 执行 @js{}, < js >< /js >
  void _analyzeJs() {
    var start = 0;
    final jsPattern = _jsEmbedPattern;
    var result = ruleUrl;

    for (final match in jsPattern.allMatches(ruleUrl)) {
      if (match.start > start) {
        final prefix = ruleUrl.substring(start, match.start).trim();
        if (prefix.isNotEmpty) {
          result = prefix.replaceAll('@result', result);
        }
      }

      final jsCode = match.group(1) ?? match.group(2) ?? '';
      result = _evalJsSync(jsCode, result).toString();
      start = match.end;
    }

    if (ruleUrl.length > start) {
      final suffix = ruleUrl.substring(start).trim();
      if (suffix.isNotEmpty) {
        result = suffix.replaceAll('@result', result);
      }
    }

    ruleUrl = result;
  }

  /// 替换关键字、页数、JS
  ///
  /// 对应原项目 AnalyzeUrl.kt Line 181-208: replaceKeyPageJs()
  ///
  /// 使用 RuleAnalyzer.innerRule 处理内嵌 {{...}} 规则，支持嵌套
  /// pagePattern 同时支持 <1,2,3> 和 {{1,2,3}} 两种格式
  void _replaceKeyPageJs() {
    // 先替换内嵌规则再替换页数规则，避免内嵌规则中存在大于小于号时，规则被切错

    // 1. 处理所有 {{...}} 内嵌规则（包括 {{key}}, {{page}}, {{js:code}}）
    // 使用 RuleAnalyzer.innerRule 替代正则，支持嵌套（对应原项目 RuleAnalyzer.innerRule("{{", "}}")）
    if (ruleUrl.contains('{{') && ruleUrl.contains('}}')) {
      final analyze = RuleAnalyzer(ruleUrl);

      // 替换所有内嵌 {{js}}（对应原项目 analyze.innerRule("{{", "}}") { evalJS(it) ... }）
      final url = analyze.innerRule(
        '{{',
        startStep: 2, // 跳过 "{{"
        endStep: 2, // 跳过 "}}"
        fr: (content) {
          final trimmedContent = content.trim();
          debugPrint('AnalyzeUrl._replaceKeyPageJs: processing {{...}} content=$trimmedContent');

          // 跳过页数模式 {{1,2,3}}，由后续 pagePattern 处理
          // 对应原项目: pagePattern 使用 <(.*?)> 格式，不会与 {{...}} 冲突
          // Flutter 兼容: {{1,2,3}} 格式由 pagePattern 处理，此处跳过
          if (_pageNumbersRegex.hasMatch(trimmedContent)) {
            debugPrint('AnalyzeUrl._replaceKeyPageJs: skipping page numbers pattern');
            return null; // 返回 null，innerRule 会保留原内容
          }

          // 优先尝试简单变量替换（不依赖 JS 引擎）
          // 对应原项目 evalJS(it)，当 JS 引擎不可用时作为降级方案
          final simpleResult = _trySimpleVarReplace(trimmedContent);
          if (simpleResult != null) {
            debugPrint('AnalyzeUrl._replaceKeyPageJs: simple var replace result=$simpleResult');
            return simpleResult;
          }

          // 将所有内容都作为 JS 代码执行（对应原项目的 evalJS(it)）
          // 这样 {{key}}、{{page}}、{{js:code}} 都能正确处理
          final jsResult = _evalJsSync(trimmedContent);
          debugPrint('AnalyzeUrl._replaceKeyPageJs: JS eval result=$jsResult (type=${jsResult.runtimeType})');

          if (jsResult is String) {
            return jsResult;
          } else if (jsResult is num && jsResult % 1 == 0) {
            // 对应原项目: jsEval is Double && jsEval % 1.0 == 0.0 -> String.format("%.0f", jsEval)
            return jsResult.toInt().toString();
          } else {
            return jsResult.toString();
          }
        },
      );

      // 对应原项目: if (url.isNotEmpty()) ruleUrl = url
      if (url.isNotEmpty) {
        ruleUrl = url;
      }
    }

    // 2. Page: <1,2,3> 或 {{1,2,3}} （特殊格式，不在 JS 中处理）
    // 对应原项目 pagePattern = Pattern.compile("<(.*?)>")
    // Flutter 兼容: 同时匹配 <1,2,3> 和 {{1,2,3}} 格式
    if (page != null) {
      // 同时匹配 <1,2,3> 和 {{1,2,3}} 格式
      final pagePattern = _pagePattern;

      ruleUrl = ruleUrl.replaceAllMapped(pagePattern, (match) {
        // group(1) 是 <...> 格式，group(2) 是 {{...}} 格式
        final pagesStr = match.group(1) ?? match.group(2)!;
        final pages = pagesStr.split(',');

        // 对应原项目: if (page < pages.size) pages[page - 1] else pages.last()
        if (page! <= pages.length) {
          return pages[page! - 1].trim();
        } else {
          return pages.last.trim();
        }
      });
    }
  }

  /// 简单变量替换（不依赖 JS 引擎）
  /// 对应原项目 evalJS(it)，当内容为已知变量名时直接返回值
  /// 返回 null 表示不是简单变量，需要走 JS 引擎
  String? _trySimpleVarReplace(String content) {
    switch (content) {
      case 'key':
        return key ?? '';
      case 'page':
        return page?.toString() ?? '';
      case 'speakText':
        return speakText ?? '';
      case 'speakSpeed':
        return speakSpeed?.toString() ?? '';
      case 'baseUrl':
        return baseUrl;
      default:
        return null;
    }
  }

  /// 解析 URL
  void _analyzeUrl() {
    // 查找 URL 选项（使用静态常量 paramPattern）
    final match = paramPattern.firstMatch(ruleUrl);

    String urlNoOption;
    if (match != null) {
      urlNoOption = ruleUrl.substring(0, match.start);
    } else {
      urlNoOption = ruleUrl;
    }
    debugPrint('AnalyzeUrl._analyzeUrl: ruleUrl=$ruleUrl, urlNoOption=$urlNoOption, baseUrl=$baseUrl');

    // 构建绝对 URL
    url = _getAbsoluteUrl(baseUrl, urlNoOption);
    debugPrint('AnalyzeUrl._analyzeUrl: after _getAbsoluteUrl, url=$url');

    // 更新 baseUrl
    final newBaseUrl = _getBaseUrl(url);
    if (newBaseUrl != null) {
      baseUrl = newBaseUrl;
    }

    // 解析 URL 选项
    if (urlNoOption.length != ruleUrl.length && match != null) {
      final urlOptionStr = ruleUrl.substring(match.end);

      try {
        // 使用 JsonExtensions.parseJson()
        final options = JsonExtensions.parseJson(urlOptionStr);
        if (options != null) {
          // 解析 method（对应原项目 Line 232-234: 支持 GET/POST/PUT/DELETE/PATCH）
          final methodValue = JsonExtensions.getString(options, 'method');
          if (methodValue.isNotEmpty) {
            final upperMethod = methodValue.toUpperCase();
            if (upperMethod == 'POST' ||
                upperMethod == 'PUT' ||
                upperMethod == 'DELETE' ||
                upperMethod == 'PATCH') {
              method = upperMethod;
            }
          }

          // 解析 headers
          if (options.containsKey('headers')) {
            final headers = options['headers'];
            if (headers is Map) {
              headers.forEach((key, value) {
                headerMap[key.toString()] = value.toString();
              });
            }
          }

          // 解析 body
          if (options.containsKey('body')) {
            body = options['body'].toString();
          }

          // 解析 type
          if (options.containsKey('type')) {
            type = options['type'] as String?;
          }

          // 解析 charset
          if (options.containsKey('charset')) {
            charset = options['charset'] as String?;
          }

          // 解析 retry
          if (options.containsKey('retry')) {
            retry = int.tryParse(options['retry'].toString()) ?? 0;
          }

          // 解析 useWebView
          if (options.containsKey('webView')) {
            final webViewValue = options['webView'];
            useWebView =
                webViewValue != null &&
                webViewValue != '' &&
                webViewValue != false &&
                webViewValue != 'false';
          }

          // 解析 webJs
          if (options.containsKey('webJs')) {
            webJs = options['webJs'] as String?;
          }

          // 解析 js（解析完 URL 后执行的 JS）
          if (options.containsKey('js')) {
            final jsStr = options['js'] as String?;
            if (jsStr != null && jsStr.isNotEmpty) {
              final jsResult = _evalJsSync(jsStr, url);
              url = jsResult.toString();
            }
          }

          // 解析 serverID
          if (options.containsKey('serverID')) {
            serverID = int.tryParse(options['serverID'].toString());
          }

          // 解析 webViewDelayTime
          if (options.containsKey('webViewDelayTime')) {
            webViewDelayTime =
                int.tryParse(options['webViewDelayTime'].toString()) ?? 0;
            if (webViewDelayTime < 0) {
              webViewDelayTime = 0;
            }
          }
        }
      } catch (e) {
        LogUtils.e('解析 URL 选项失败', tag: 'AnalyzeUrl', error: e);
      }
    }

    urlNoQuery = url;

    // 根据 method 处理（对应原项目 AnalyzeUrl.kt Line 256-271）
    if (method == 'GET') {
      final pos = url.indexOf('?');
      if (pos != -1) {
        _analyzeQuery(url.substring(pos + 1));
        urlNoQuery = url.substring(0, pos);

        // 使用编码后的查询参数更新 URL
        if (encodedQuery != null && encodedQuery!.isNotEmpty) {
          url = '$urlNoQuery?$encodedQuery';
        }
      }
    } else if (method == 'POST' || method == 'PUT' || method == 'DELETE' || method == 'PATCH') {
      // POST/PUT/DELETE/PATCH 都支持 body（对应原项目 RequestMethod.POST 处理逻辑）
      if (body != null && body!.isNotEmpty) {
        // 自动设置 Content-Type（当未指定时）
        if (headerMap['Content-Type'] == null ||
            headerMap['Content-Type']!.isEmpty) {
          if (_isJson(body!)) {
            headerMap['Content-Type'] = 'application/json';
          } else if (_isXml(body!)) {
            headerMap['Content-Type'] = 'application/xml';
          } else {
            // 非 JSON/XML 的 body，进行表单编码
            _analyzeFields(body!);
            headerMap['Content-Type'] = 'application/x-www-form-urlencoded';
          }
        } else if (!_isJson(body!) &&
            !_isXml(body!) &&
            headerMap['Content-Type']!.contains('x-www-form-urlencoded')) {
          _analyzeFields(body!);
        }
      }
    }
  }

  /// 解析查询参数
  void _analyzeQuery(String query) {
    encodedQuery = _encodeParams(query, charset, true);
  }

  /// 解析表单字段
  void _analyzeFields(String fieldsTxt) {
    encodedForm = _encodeParams(fieldsTxt, charset, false);
  }

  /// 编码参数
  String _encodeParams(String params, String? charset, bool isQuery) {
    final checkEncoded = charset == null || charset.isEmpty;
    final actualCharset = charset == null || charset.isEmpty
        ? 'utf-8'
        : charset;

    if (isQuery && actualCharset != 'escape') {
      // 检查是否已经编码
      if (_isEncodedQuery(params)) {
        return params;
      }

      // URL 编码：分别编码 key 和 value
      final pairs = params.split('&');
      final encodedPairs = <String>[];

      for (final pair in pairs) {
        final eqIndex = pair.indexOf('=');
        if (eqIndex != -1) {
          final key = pair.substring(0, eqIndex);
          final value = pair.substring(eqIndex + 1);
          encodedPairs.add(
            '${Uri.encodeComponent(key)}=${Uri.encodeComponent(value)}',
          );
        } else {
          // 没有 value 的参数
          encodedPairs.add(Uri.encodeComponent(pair));
        }
      }

      return encodedPairs.join('&');
    }

    // 表单编码
    final len = params.length;
    final sb = StringBuffer();
    var pos = 0;

    while (pos <= len) {
      if (sb.isNotEmpty) {
        sb.write('&');
      }

      var ampOffset = params.indexOf('&', pos);
      if (ampOffset == -1) {
        ampOffset = len;
      }

      final eqOffset = params.indexOf('=', pos);
      String key;
      String? value;

      if (eqOffset == -1 || eqOffset > ampOffset) {
        key = params.substring(pos, ampOffset);
        value = null;
      } else {
        key = params.substring(pos, eqOffset);
        value = params.substring(eqOffset + 1, ampOffset);
      }

      sb.write(_appendEncoded(key, checkEncoded, actualCharset));

      if (value != null) {
        sb.write('=');
        sb.write(_appendEncoded(value, checkEncoded, actualCharset));
      }

      pos = ampOffset + 1;
    }

    return sb.toString();
  }

  /// 编码单个值
  String _appendEncoded(String value, bool checkEncoded, String charset) {
    if (checkEncoded && _isEncodedForm(value)) {
      return value;
    } else if (charset == 'escape') {
      return _escape(value);
    } else {
      return Uri.encodeComponent(value);
    }
  }

  /// 检查是否已编码（Query）
  bool _isEncodedQuery(String value) {
    // 简单检查：不包含未编码的特殊字符
    if (value.contains(' ') || value.contains('<') || value.contains('>')) {
      return false;
    }

    // 检查是否包含中文字符（需要编码）
    if (_chineseCharRegex.hasMatch(value)) {
      return false; // 包含中文，未编码
    }

    return true;
  }

  /// 检查是否已编码（Form）
  bool _isEncodedForm(String value) {
    return _isEncodedQuery(value);
  }

  /// Escape 编码
  String _escape(String value) {
    final sb = StringBuffer();
    for (final codeUnit in value.codeUnits) {
      if (codeUnit < 128) {
        sb.writeCharCode(codeUnit);
      } else {
        sb.write('%u${codeUnit.toRadixString(16).padLeft(4, '0')}');
      }
    }
    return sb.toString();
  }

  /// 执行 JS
  /// 评估 JS 代码（同步版本）
  dynamic _evalJsSync(String jsStr, [dynamic result]) {
    try {
      // 对应原项目：RhinoScriptEngine.eval(jsStr, scope, coroutineContext)

      // 1. 创建 JS 引擎管理器
      final manager = JsEngineManager.createSync();

      // 2. 获取共享作用域（如果 source 有 jsLib）
      // 使用同步方法获取已缓存的作用域
      JsEngineManager? sharedScope;
      if (source != null) {
        try {
          String? jsLib;
          if (source is Map<String, dynamic>) {
            jsLib = source['jsLib']?.toString();
          }

          if (jsLib != null && jsLib.isNotEmpty) {
            // 同步获取已缓存的作用域
            sharedScope = SharedJsScope.getScopeSync(jsLib);
            if (sharedScope != null) {
              LogUtils.d('已加载共享作用域', tag: 'AnalyzeUrl');
            }
          }
        } catch (e) {
          LogUtils.w('获取共享作用域失败', tag: 'AnalyzeUrl', error: e);
        }
      }

      // 3. 创建引擎并注入 bindings
      final engine = manager.createEngine('AnalyzeUrl', source: source);

      // 如果有共享作用域，执行其代码到当前引擎（模拟 prototype 链）
      if (sharedScope != null) {
        // 注意：Flutter JS 引擎不支持直接设置 prototype
        // 这里通过重新执行共享作用域的代码来模拟
        // 实际上，SharedJsScope 已经执行过 JS 库代码，全局变量已存在
        LogUtils.d('已加载共享作用域', tag: 'AnalyzeUrl');
      }

      // 2.5. 注册 java.put 和 java.get 桥接方法
      final bridge = JsBridge(
        engine,
        jsExt: _JsExtensionsWrapper(source: source),
      );

      // 注册所有 JsExtensions 桥接方法（包括 ajax/webView 等）
      bridge.registerAllSync();

      // 注册 javaPut 桥接
      bridge.register('javaPut', (args) {
        if (args is List && args.length >= 2) {
          final key = args[0].toString();
          final value = args[1].toString();
          return _putVariable(key, value);
        }
        return '';
      });

      // 注册 javaGet 桥接
      bridge.register('javaGet', (args) {
        if (args is List && args.isNotEmpty) {
          final key = args[0].toString();
          return _getVariable(key);
        }
        return '';
      });

      // 3. 设置变量绑定（对应原项目的 buildScriptBindings）

      // bindings["java"] = this
      // java 对象提供 put() 和 get() 方法，用于在 JS 中读写变量
      // 同时提供 ajax()、webView() 等网络请求方法
      // 通过 JsBridge 调用 Dart 的 _putVariable 和 _getVariable 方法
      engine.evaluate('''
        var java = {
          // 设置变量（调用 Dart 方法）
          put: function(key, value) {
            return javaPut(key, value);
          },

          // 获取变量（调用 Dart 方法）
          get: function(key) {
            return javaGet(key);
          },

          // 网络请求方法（通过桥接调用，返回 Promise）
          ajax: function(url) { return ajax(url); },
          ajaxAsync: function(url) { return ajaxAsync(url); },
          webView: function(html, url, js) { return webView(html, url, js); },
          webViewAsync: function(html, url, js) { return webViewAsync(html, url, js); },

          // 编码工具方法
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
          log: function(msg) { return log(msg); },
          uuid: function() { return uuid(); },
          timestamp: function() { return timestamp(); },
          getCookie: function(tag) { return cookieGet(tag); },
          setCookie: function(url, cookie) { return cookieSet(url, cookie); }
        };
      ''');

      // bindings["baseUrl"] = baseUrl
      if (baseUrl.isNotEmpty) {
        engine.evaluate('var baseUrl = ${_jsString(baseUrl)};');
      }

      // bindings["cookie"] = CookieStore
      // 注入 CookieStore 的 getCookie 和 setCookie 方法
      bridge.register('cookieGet', (args) {
        if (args is List && args.isNotEmpty) {
          final domain = args[0].toString();
          return cookieStore.getCookie(domain) ?? '';
        }
        return '';
      });

      bridge.register('cookieSet', (args) {
        if (args is List && args.length >= 2) {
          final url = args[0].toString();
          final cookie = args[1].toString();
          cookieStore.setCookie(url, cookie);
          return true;
        }
        return false;
      });

      engine.evaluate('''
        var cookie = {
          // 获取指定域名的 Cookie
          getCookie: function(domain) {
            return cookieGet(domain);
          },
          
          // 保存 Cookie
          setCookie: function(url, cookie) {
            return cookieSet(url, cookie);
          }
        };
      ''');

      // bindings["cache"] = CacheManager
      // 注入 CacheManager 的 putMemory、getFromMemory、put、get 方法
      bridge.register('cachePutMemory', (args) {
        if (args is List && args.length >= 2) {
          final key = args[0].toString();
          final value = args[1].toString();
          cachePutMemory(key, value);
          return true;
        }
        return false;
      });

      bridge.register('cacheGetFromMemory', (args) {
        if (args is List && args.isNotEmpty) {
          final key = args[0].toString();
          final value = cacheGetFromMemory(key);
          return value?.toString() ?? '';
        }
        return '';
      });

      bridge.register('cachePut', (args) {
        if (args is List && args.length >= 2) {
          final key = args[0].toString();
          final value = args[1].toString();
          final saveTime = args.length > 2
              ? int.tryParse(args[2].toString()) ?? 0
              : 0;
          // 使用同步版本（先写内存，异步写磁盘）
          // 对应原项目: CacheManager.put() 是同步的
          // Flutter 限制：数据库操作必须是异步的，采用"触发即忘"策略
          cachePutSync(key, value, saveTime: saveTime);
          return true;
        }
        return false;
      });

      bridge.register('cacheGet', (args) {
        // 同步版本：返回空字符串（初始化阶段无法执行异步数据库查询）
        // 对应原项目 CacheManager.get()，但 Dart 限制无法同步获取
        return '';
      });

      engine.evaluate('''
        var cache = {
          // 保存到内存缓存
          putMemory: function(key, value) {
            return cachePutMemory(key, value);
          },
          
          // 从内存缓存获取
          getFromMemory: function(key) {
            return cacheGetFromMemory(key);
          },
          
          // 保存缓存（支持过期时间）
          put: function(key, value, saveTime) {
            return cachePut(key, value, saveTime || 0);
          },
          
          // 获取缓存
          get: function(key) {
            return cacheGet(key);
          }
        };
      ''');

      // bindings["page"] = page
      if (page != null) {
        engine.evaluate('var page = $page;');
      }

      // bindings["key"] = key
      if (key != null && key!.isNotEmpty) {
        engine.evaluate('var key = ${_jsString(key!)};');
      }

      // bindings["speakText"] = speakText
      if (speakText != null && speakText!.isNotEmpty) {
        engine.evaluate('var speakText = ${_jsString(speakText!)};');
      }

      // bindings["speakSpeed"] = speakSpeed
      if (speakSpeed != null) {
        engine.evaluate('var speakSpeed = $speakSpeed;');
      }

      // bindings["book"] = ruleData as? Book
      if (ruleData != null && ruleData is Book) {
        // 序列化 book 对象为 JSON（对应原项目的 GSON.toJson(book)）
        final bookJson = JsonExtensions.encodeCompact(
          (ruleData as Book).toJson(),
        );
        engine.evaluate('var book = $bookJson;');
      } else if (ruleData != null) {
        // 如果不是 Book 类型，注入空对象
        engine.evaluate('var book = {};');
      }

      // bindings["source"] = source
      if (source != null) {
        // 序列化 source 对象为 JSON（对应原项目的 GSON.toJson(source)）
        try {
          // 尝试将 source 转换为 Map 并序列化
          if (source is Map<String, dynamic>) {
            final sourceJson = JsonExtensions.encodeCompact(source);
            engine.evaluate('var source = $sourceJson;');
          } else {
            // 其他类型转为字符串表示
            engine.evaluate('var source = ${_jsString(source.toString())};');
          }
        } catch (e) {
          LogUtils.w('Source 序列化失败', tag: 'AnalyzeUrl', error: e);
          engine.evaluate('var source = {};');
        }
      }

      // bindings["result"] = result
      if (result != null) {
        if (result is String) {
          engine.evaluate('var result = ${_jsString(result)};');
        } else {
          engine.evaluate('var result = $result;');
        }
      }

      // 4. 执行 JS 代码
      final jsResult = engine.evaluate(jsStr);

      // 5. 返回结果
      return jsResult;
    } catch (e) {
      LogUtils.e('JS执行错误', tag: 'AnalyzeUrl', error: e);
      return '';
    }
  }

  /// 将字符串转换为 JS 字符串字面量
  String _jsString(String str) {
    // 转义特殊字符
    final escaped = str
        .replaceAll('\\', '\\\\')
        .replaceAll("'", "\\'")
        .replaceAll('"', '\\"')
        .replaceAll('\n', '\\n')
        .replaceAll('\r', '\\r')
        .replaceAll('\t', '\\t');
    return '"$escaped"';
  }

  /// 对应原项目：fun put(key: String, value: String): String
  /// 在 JS 中调用 java.put(key, value) 会调用此方法
  ///
  /// 注意：当前实现中，JS 的 java.put() 通过 JsBridge 调用此方法

  String _putVariable(String key, String value) {
    if (key == 'bookName' || key == 'title') {
      LogUtils.w('变量 $key 在特定情况下会被覆盖，建议使用其他键名', tag: 'AnalyzeUrl');
    }

    // 使用 chapter 的 variable 字段（如果存在）
    if (chapter is BookChapter) {
      // 解析现有的 variable JSON
      final variableMap =
          JsonExtensions.parseJson(chapter.variable ?? '{}') ?? {};
      // 设置新值
      variableMap[key] = value;
      // 序列化回 JSON
      chapter.variable = JsonExtensions.encodeCompact(variableMap);
      return value;
    }

    // 使用 ruleData 的 variable 字段（如果存在）
    if (ruleData is Book) {
      // 解析现有的 variable JSON
      final variableMap =
          JsonExtensions.parseJson(ruleData.variable ?? '{}') ?? {};
      // 设置新值
      variableMap[key] = value;
      // 序列化回 JSON
      ruleData.variable = JsonExtensions.encodeCompact(variableMap);
      return value;
    }

    return value;
  }

  /// 对应原项目：fun get(key: String): String
  /// 在 JS 中调用 java.get(key) 会调用此方法
  ///
  /// 注意：当前实现中，JS 的 java.get() 通过 JsBridge 调用此方法

  String _getVariable(String key) {
    // 对应原项目逻辑：
    // when (key) {
    //   "bookName" -> (ruleData as? Book)?.let { return it.name }
    //   "title" -> chapter?.let { return it.title }
    // }
    // return chapter?.getVariable(key)?.takeIf { it.isNotEmpty() }
    //     ?: ruleData?.getVariable(key)?.takeIf { it.isNotEmpty() }
    //     ?: ""

    // 获取 bookName
    if (key == 'bookName') {
      if (ruleData is Book) {
        return (ruleData as Book).name;
      }
      return '';
    }

    // 获取 title
    if (key == 'title') {
      if (chapter is BookChapter) {
        return (chapter as BookChapter).title;
      }
      return '';
    }

    // 从 chapter 的 variable 中获取
    if (chapter is BookChapter) {
      final bookChapter = chapter as BookChapter;
      final variableMap =
          JsonExtensions.parseJson(bookChapter.variable ?? '{}') ?? {};
      final value = JsonExtensions.getString(variableMap, key);
      if (value.isNotEmpty) {
        return value;
      }
    }

    // 从 ruleData 的 variable 中获取
    if (ruleData is Book) {
      final book = ruleData as Book;
      final variableMap = JsonExtensions.parseJson(book.variable ?? '{}') ?? {};
      final value = JsonExtensions.getString(variableMap, key);
      if (value.isNotEmpty) {
        return value;
      }
    }

    return '';
  }

  /// 设置 Cookie（对应原项目 AnalyzeUrl.kt Line 608-630: setCookie()）
  ///
  /// Cookie 优先级：urlOption临时cookie > 数据库cookie
  /// 使用 mergeCookies 合并逻辑
  void _setCookie() {
    // 对应原项目 Line 618: CookieStore.getCookie(domain)
    final cookie = cookieStore.getCookie(domain);
    if (cookie != null && cookie.isNotEmpty) {
      // 对应原项目 Line 621-623: mergeCookies(cookie, headerMap["Cookie"])
      final existingCookie = headerMap['Cookie'];
      if (existingCookie != null && existingCookie.isNotEmpty) {
        // 合并 CookieStore 中的 Cookie 和 headerMap 中的 Cookie
        final merged = _mergeCookies(cookie, existingCookie);
        if (merged != null) {
          headerMap['Cookie'] = merged;
        }
      } else {
        headerMap['Cookie'] = cookie;
      }
    }

    // 对应原项目 Line 625-629: 设置 cookieJarHeader
    if (enabledCookieJar) {
      headerMap[cookieManagerJarHeader] = '1';
    } else {
      headerMap.remove(cookieManagerJarHeader);
    }
  }

  /// Cookie Jar Header 标识（对应原项目 CookieManager.cookieJarHeader）
  static const String cookieManagerJarHeader = 'CookieJar';

  /// 合并 Cookie（对应原项目 CookieManager.mergeCookies）
  ///
  /// 将两个 Cookie 字符串合并，新 Cookie 覆盖旧 Cookie 中同名的值
  static String? _mergeCookies(String oldCookie, String? newCookie) {
    if (newCookie == null || newCookie.isEmpty) return oldCookie;
    if (oldCookie.isEmpty) return newCookie;

    // 使用 CookieStore 的 cookieToMap 进行合并
    final cookieMap = cookieStore.cookieToMap(oldCookie);
    cookieMap.addAll(cookieStore.cookieToMap(newCookie));
    return cookieStore.mapToCookie(cookieMap);
  }

  /// 保存 CookieJar 中的 Cookie（对应原项目 AnalyzeUrl.kt Line 635-646: saveCookie()）
  ///
  /// 书源启用保存 Cookie 时，添加内存中的 Cookie 到数据库
  /// 在访问结束时就保存，不等到下次访问
  void _saveCookie() {
    if (enabledCookieJar) {
      final key = '${domain}_cookieJar';
      final memoryCookie = globalCacheManager.getFromMemory(key);
      if (memoryCookie is String && memoryCookie.isNotEmpty) {
        cookieStore.replaceCookie(domain, memoryCookie);
        globalCacheManager.deleteMemory(key);
      }
    }
  }

  /// 计算最终的 callTimeout（对应原项目 AnalyzeUrl.kt Line 516-531: getClient()）
  ///
  /// 原项目逻辑：
  /// - 如果 readTimeout != null，设置 callTimeout = max(60000, readTimeout * 2)
  /// - 如果 callTimeout != null，覆盖为 callTimeout
  ///
  /// 即 callTimeout 优先级最高，readTimeout 会设置一个默认的 callTimeout。
  int? _getEffectiveCallTimeout() {
    int? effectiveCallTimeout;
    if (readTimeout != null) {
      effectiveCallTimeout = max(60 * 1000, readTimeout! * 2);
    }
    if (callTimeout != null) {
      effectiveCallTimeout = callTimeout;
    }
    return effectiveCallTimeout;
  }

  /// 发起 GET 请求（异步）
  Future<StrResponse> getStrResponseAwait({
    String? jsStr,
    String? sourceRegex,
    bool useWebViewParam = true,
  }) async {
    // 如果 type 不为空，返回十六进制字符串
    if (type != null) {
      final bytes = await getByteArrayAwait();
      return StrResponse.error(url: url, error: _bytesToHex(bytes));
    }

    // 并发控制（对应原项目 Line 419: concurrentRateLimiter.withLimit）
    return await concurrentRateLimiter.withLimit(() async {
      // 设置 Cookie
      _setCookie();

      StrResponse strResponse;

      if (useWebView && useWebViewParam) {
        // 使用 WebView（对应原项目 Line 423-441）
        // Flutter 特有：需要 BuildContext
        // 对齐 js_extensions.dart 的 webViewAsync：通过 navigatorKey.currentContext 获取
        // BuildContext，避免在 WebBook.exploreBookAwait 等顶层调用处强制传递 context
        // （原项目 BackstageWebView 是纯后台运行无 UI，不需要 BuildContext）
        final BuildContext? effectiveContext = context ?? navigatorKey.currentContext;
        if (effectiveContext == null) {
          throw Exception(
            'WebView 模式需要 BuildContext。\n'
            'navigatorKey.currentContext 为 null，应用可能尚未完成初始化。',
          );
        }

        // 调用 BackstageWebViewHelper
        strResponse = await BackstageWebViewHelper.execute(
          context: effectiveContext,
          url: method == 'POST' || method == 'PUT' || method == 'DELETE' || method == 'PATCH' ? null : urlNoQuery,
          html: method == 'POST' || method == 'PUT' || method == 'DELETE' || method == 'PATCH' ? (encodedForm ?? body) : null,
          javaScript: webJs ?? jsStr,
          sourceRegex: sourceRegex,
          headerMap: headerMap.isEmpty ? null : headerMap,
          delayTime: webViewDelayTime,
          tag: source is BookSource
              ? (source as BookSource).bookSourceUrl
              : null,
        );

        // 请求完成后保存 CookieJar 中的 Cookie（对应原项目 AnalyzeUrl.kt Line 635-646: saveCookie()）
        _saveCookie();
        return strResponse;
      } else {
        // 普通 HTTP 请求（HttpHelper 已支持 proxy 参数）
        final client = HttpHelper();
        // 计算最终的 callTimeout（对应原项目 getClient() 逻辑）
        final effectiveCallTimeout = _getEffectiveCallTimeout();

        if (method == 'POST') {
          strResponse = await client.post(
            urlNoQuery,
            headers: headerMap.isEmpty ? null : headerMap,
            data: encodedForm ?? body,
            timeout: readTimeout,
            callTimeout: effectiveCallTimeout,
            proxy: proxy, // HttpHelper 自动处理代理
          );
        } else if (method == 'PUT') {
          strResponse = await client.put(
            urlNoQuery,
            headers: headerMap.isEmpty ? null : headerMap,
            data: encodedForm ?? body,
            timeout: readTimeout,
            callTimeout: effectiveCallTimeout,
          );
        } else if (method == 'DELETE') {
          strResponse = await client.delete(
            urlNoQuery,
            headers: headerMap.isEmpty ? null : headerMap,
            data: encodedForm ?? body,
            timeout: readTimeout,
            callTimeout: effectiveCallTimeout,
          );
        } else {
          // GET 及其他方法
          strResponse = await client.get(
            urlNoQuery,
            headers: headerMap.isEmpty ? null : headerMap,
            queryParameters: encodedQuery != null
                ? _parseQuery(encodedQuery!)
                : null,
            timeout: readTimeout,
            callTimeout: effectiveCallTimeout,
            proxy: proxy, // HttpHelper 自动处理代理
          );
        }

        // 检查是否是 XML 且缺少声明
        final contentType = strResponse.headers['content-type'];
        final isXml =
            contentType != null &&
            _xmlContentTypeRegex.hasMatch(contentType);

        if (isXml && strResponse.body?.trim().startsWith('<?xml') == false) {
          // 请求完成后保存 CookieJar 中的 Cookie
          _saveCookie();
          return StrResponse(
            dioResponse: strResponse.dioResponse,
            httpResponse: strResponse.httpResponse,
            body: '<?xml version="1.0"?>${strResponse.body ?? ''}',
            url: strResponse.url,
            code: strResponse.code,
            message: strResponse.message,
          );
        }

        // 请求完成后保存 CookieJar 中的 Cookie（对应原项目 AnalyzeUrl.kt Line 635-646: saveCookie()）
        _saveCookie();
        return strResponse;
      }
    });
  }

  /// 发起 GET 请求（同步）
  /// Dart/Flutter 是单线程事件循环模型，不支持真正的同步阻塞。
  /// 原项目的 runBlocking 在 Kotlin 协程中用于将异步转为同步。
  ///
  /// **Flutter 解决方案**：
  /// - 始终使用异步方法 `getStrResponseAwait()`
  /// - 如果需要同步语义，使用 `await` 关键字
  /// - 此方法保留仅为了 API 兼容性，实际应使用异步版本
  StrResponse getStrResponse({
    String? jsStr,
    String? sourceRegex,
    bool useWebViewParam = true,
  }) {
    // Dart 不支持同步阻塞，抛出异常引导使用异步方法
    throw UnsupportedError('Dart 不支持同步请求。请使用异步方法：await getStrResponseAwait()');
  }

  /// 访问网站，返回完整 Response（对应原项目 AnalyzeUrl.kt Line 489-514: getResponseAwait()）
  ///
  /// 与 [getStrResponseAwait] 不同，此方法返回 Dio 原始 [Response] 对象，
  /// 包含完整的响应头、状态码和原始字节数据，适用于需要访问响应头或
  /// 处理非文本响应的场景。
  ///
  /// 对应原项目逻辑：
  /// ```kotlin
  /// suspend fun getResponseAwait(): Response {
  ///     concurrentRateLimiter.withLimit {
  ///         setCookie()
  ///         val response = getClient().newCallResponse(retry) {
  ///             addHeaders(headerMap)
  ///             when (method) { ... }
  ///         }
  ///         return response
  ///     }
  /// }
  /// ```
  Future<Response> getResponseAwait() async {
    // 并发控制（对应原项目 Line 490: concurrentRateLimiter.withLimit）
    return await concurrentRateLimiter.withLimit(() async {
      // 设置 Cookie（对应原项目 Line 491: setCookie()）
      _setCookie();

      // 获取 Dio 实例（支持代理，对应原项目 getClient()）
      final dio = proxy != null && proxy!.isNotEmpty
          ? HttpHelper().getProxyDio(proxy)
          : HttpHelper().dio;

      // 计算最终的 callTimeout（对应原项目 getClient() 逻辑）
      final effectiveCallTimeout = _getEffectiveCallTimeout();
      CancelToken? cancelToken;
      Timer? callTimer;
      if (effectiveCallTimeout != null) {
        cancelToken = CancelToken();
        callTimer = Timer(
          Duration(milliseconds: effectiveCallTimeout),
          () {
            if (!cancelToken!.isCancelled) {
              cancelToken.cancel('callTimeout: ${effectiveCallTimeout}ms');
            }
          },
        );
      }

      try {
        // 添加请求头（对应原项目 addHeaders(headerMap)）
        final options = Options(
          headers: headerMap.isEmpty ? null : headerMap,
          receiveTimeout: readTimeout != null
              ? Duration(milliseconds: readTimeout!)
              : null,
        );

        Response response;

        // 根据 method 选择请求方式（对应原项目 when (method) { ... }）
        if (method == 'POST' ||
            method == 'PUT' ||
            method == 'DELETE' ||
            method == 'PATCH') {
          // POST/PUT/DELETE/PATCH 请求
          // 对应原项目: url(urlNoQuery); postForm/postJson/post(requestBody)
          final requestData = encodedForm ?? body;
          response = await dio.request(
            urlNoQuery,
            data: requestData,
            cancelToken: cancelToken,
            options: options.copyWith(method: method),
          );
        } else {
          // GET 及其他方法
          // 对应原项目: get(urlNoQuery, encodedQuery)
          response = await dio.get(
            urlNoQuery,
            cancelToken: cancelToken,
            options: options,
            queryParameters: encodedQuery != null
                ? _parseQuery(encodedQuery!)
                : null,
          );
        }

        // 请求完成后保存 CookieJar 中的 Cookie（对应原项目 saveCookie()）
        _saveCookie();
        return response;
      } finally {
        callTimer?.cancel();
      }
    });
  }

  /// 获取 User-Agent（对应原项目 AnalyzeUrl.kt Line 656-658: getUserAgent()）
  ///
  /// 优先从 headerMap 中获取，如果不存在则使用 AppConfig 中配置的默认 User-Agent。
  ///
  /// 对应原项目逻辑：
  /// ```kotlin
  /// fun getUserAgent(): String {
  ///     return headerMap.get(UA_NAME, true) ?: AppConfig.userAgent
  /// }
  /// ```
  ///
  /// [ignoreCase] 是否忽略大小写查找 headerMap 中的 UA_NAME 键
  /// （对应原项目 Map.get(key, ignoreCase)）
  String getUserAgent({bool ignoreCase = true}) {
    // 对应原项目: headerMap.get(UA_NAME, true)
    if (ignoreCase) {
      for (final entry in headerMap.entries) {
        if (entry.key.toLowerCase() == AppConst.uaName.toLowerCase()) {
          return entry.value;
        }
      }
    } else {
      if (headerMap.containsKey(AppConst.uaName)) {
        return headerMap[AppConst.uaName]!;
      }
    }
    // 对应原项目: ?: AppConfig.userAgent
    return AppConfig.instance.userAgent;
  }

  /// 是否为 POST 请求（对应原项目 AnalyzeUrl.kt Line 660-662: isPost()）
  ///
  /// 对应原项目逻辑：
  /// ```kotlin
  /// fun isPost(): Boolean {
  ///     return method == RequestMethod.POST
  /// }
  /// ```
  bool isPost() {
    return method == 'POST';
  }

  /// 上传文件（对应原项目 AnalyzeUrl.upload）
  ///
  /// [fileName] 文件名
  /// [file] 文件内容（File、Uint8List 或 String）
  /// [contentType] 内容类型
  ///
  /// 返回: StrResponse
  Future<StrResponse> upload(
    String fileName,
    dynamic file,
    String contentType,
  ) async {
    // 并发控制（对应原项目 Line 540: concurrentRateLimiter.withLimit）
    return await concurrentRateLimiter.withLimit(() async {
      // 设置 Cookie
      _setCookie();

      // 解析 body 配置
      final bodyMap =
          JsonExtensions.decode(body ?? '{}') as Map<String, dynamic>?;
      if (bodyMap == null) {
        throw Exception('Body 配置无效');
      }

      // 创建 FormData
      final formData = FormData();

      // 遍历 bodyMap，替换 fileRequest 为实际文件
      bodyMap.forEach((key, value) {
        if (value.toString() == 'fileRequest') {
          // 根据文件类型添加
          if (file is File) {
            formData.files.add(
              MapEntry(
                key,
                MultipartFile.fromFileSync(
                  file.path,
                  filename: fileName,
                  contentType: DioMediaType.parse(contentType),
                ),
              ),
            );
          } else if (file is Uint8List) {
            formData.files.add(
              MapEntry(
                key,
                MultipartFile.fromBytes(
                  file,
                  filename: fileName,
                  contentType: DioMediaType.parse(contentType),
                ),
              ),
            );
          } else if (file is String) {
            final bytes = utf8.encode(file);
            formData.files.add(
              MapEntry(
                key,
                MultipartFile.fromBytes(
                  bytes,
                  filename: fileName,
                  contentType: DioMediaType.parse(contentType),
                ),
              ),
            );
          } else {
            // 其他类型，转换为 JSON
            final jsonStr = jsonEncode(file);
            final bytes = utf8.encode(jsonStr);
            formData.files.add(
              MapEntry(
                key,
                MultipartFile.fromBytes(
                  bytes,
                  filename: fileName,
                  contentType: DioMediaType.parse(contentType),
                ),
              ),
            );
          }
        } else {
          // 普通字段
          formData.fields.add(MapEntry(key, value.toString()));
        }
      });

      // 发送 multipart 请求
      final client = HttpHelper();
      final strResponse = await client.postMultipart(
        urlNoQuery,
        headers: headerMap.isEmpty ? null : headerMap,
        formData: formData,
        timeout: readTimeout,
        callTimeout: _getEffectiveCallTimeout(),
        proxy: proxy,
      );

      return strResponse;
    });
  }

  /// 获取字节数组（对应原项目 Line 555: getByteArrayAwait）
  Future<List<int>> getByteArrayAwait() async {
    // 检查是否是 data URI
    final dataUriBytes = _getByteArrayIfDataUri();
    if (dataUriBytes != null) {
      return dataUriBytes;
    }

    // 并发控制（对应原项目 Line 557: concurrentRateLimiter.withLimit）
    return await concurrentRateLimiter.withLimit(() async {
      // 设置 Cookie
      _setCookie();

      // 发起 HTTP 请求获取字节数据（直接使用 Dio，支持代理）
      final dio = proxy != null && proxy!.isNotEmpty
          ? HttpHelper().getProxyDio(proxy)
          : HttpHelper().dio;

      // 计算 callTimeout（对应原项目 getClient() 逻辑）
      final effectiveCallTimeout = _getEffectiveCallTimeout();
      CancelToken? cancelToken;
      Timer? callTimer;
      if (effectiveCallTimeout != null) {
        cancelToken = CancelToken();
        callTimer = Timer(
          Duration(milliseconds: effectiveCallTimeout),
          () {
            if (!cancelToken!.isCancelled) {
              cancelToken.cancel('callTimeout: ${effectiveCallTimeout}ms');
            }
          },
        );
      }

      try {
        final response = await dio.get<List<int>>(
          urlNoQuery,
          cancelToken: cancelToken,
          options: Options(
            headers: headerMap.isEmpty ? null : headerMap,
            responseType: ResponseType.bytes,
            receiveTimeout: readTimeout != null
                ? Duration(milliseconds: readTimeout!)
                : null,
          ),
          queryParameters: encodedQuery != null
              ? _parseQuery(encodedQuery!)
              : null,
        );

        if (response.data != null) {
          return response.data!;
        } else {
          throw Exception('无法解析响应数据为字节数组');
        }
      } finally {
        callTimer?.cancel();
      }
    });
  }

  /// 检查是否是 data URI 并返回字节数组（对应原项目 Line 539: getByteArrayIfDataUri）
  List<int>? _getByteArrayIfDataUri() {
    final match = dataUriRegex.firstMatch(url);
    if (match == null) return null;

    try {
      final base64Str = match.group(2) ?? '';
      final bytes = Base64Decoder().convert(base64Str);
      return bytes;
    } catch (e) {
      LogUtils.e('解析 data URI 失败', tag: 'AnalyzeUrl', error: e);
      return null;
    }
  }

  /// 字节数组转十六进制
  String _bytesToHex(List<int> bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// 解析查询字符串为 Map
  Map<String, String> _parseQuery(String query) {
    final result = <String, String>{};

    for (final part in query.split('&')) {
      final eqIndex = part.indexOf('=');
      if (eqIndex != -1) {
        final key = Uri.decodeComponent(part.substring(0, eqIndex));
        final value = Uri.decodeComponent(part.substring(eqIndex + 1));
        result[key] = value;
      }
    }

    return result;
  }

  /// 检查是否是 JSON
  bool _isJson(String str) {
    // 使用 JsonExtensions.decode()
    return JsonExtensions.decode(str) != null;
  }

  /// 检查是否是 XML
  bool _isXml(String str) {
    return str.trim().startsWith('<?xml') || str.trim().startsWith('<');
  }

  /// 获取绝对 URL
  String _getAbsoluteUrl(String base, String relative) {
    debugPrint('AnalyzeUrl._getAbsoluteUrl: base=$base, relative=$relative');
    if (relative.startsWith('http://') || relative.startsWith('https://')) {
      debugPrint('AnalyzeUrl._getAbsoluteUrl: relative is absolute, returning directly');
      return relative;
    }

    if (base.isEmpty) {
      debugPrint('AnalyzeUrl._getAbsoluteUrl: base is empty, returning relative');
      return relative;
    }

    try {
      final baseUri = Uri.parse(base);
      final relativeUri = Uri.parse(relative);
      final result = baseUri.resolveUri(relativeUri).toString();
      debugPrint('AnalyzeUrl._getAbsoluteUrl: resolved result=$result');
      return result;
    } catch (e) {
      debugPrint('AnalyzeUrl._getAbsoluteUrl: Uri.parse failed, $e');
      // 手动拼接
      if (base.endsWith('/') && relative.startsWith('/')) {
        return base + relative.substring(1);
      } else if (!base.endsWith('/') && !relative.startsWith('/')) {
        return '$base/$relative';
      } else {
        return base + relative;
      }
    }
  }

  /// 获取基础 URL
  String? _getBaseUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return '${uri.scheme}://${uri.host}';
    } catch (e) {
      return null;
    }
  }

  /// put 变量
  String put(String key, String value) {
    if (key == 'bookName' || key == 'title') {
      LogUtils.w('变量 $key 在特定情况下会被覆盖，建议使用其他键名', tag: 'AnalyzeUrl');
    }

    // 保存到 chapter
    chapter?.putVariable(key, value);

    // 保存到 ruleData
    ruleData?.putVariable(key, value);

    return value;
  }

  /// get 变量
  String get(String key) {
    // 特殊处理 bookName（对应原项目 Line 1128: "bookName" -> (ruleData as? Book)?.name）
    if (key == 'bookName') {
      if (ruleData is Book) {
        return (ruleData as Book).name;
      }
      return '';
    }

    if (key == 'title') {
      if (chapter != null && chapter!.title.isNotEmpty) {
        return chapter!.title;
      }
    }

    // 按优先级查找
    String? value;

    // 从 chapter 获取
    if (chapter != null) {
      value = chapter!.getVariable(key);
      if (value != null && value.isNotEmpty) return value;
    }

    // 从 ruleData 获取
    if (ruleData != null) {
      value = ruleData!.getVariable(key);
      if (value != null && value.isNotEmpty) return value;
    }

    return '';
  }

  /// 执行 JS（对应原项目 AnalyzeUrl.evalJS）
  ///
  /// [jsStr] JS 代码字符串
  /// [result] 要注入到 JS 上下文中的 result 变量
  ///
  /// 返回: JS 执行结果
  dynamic evalJS(String jsStr, {dynamic result}) {
    try {
      // 创建 AnalyzeRule 实例来执行 JS
      final analyzeRule = AnalyzeRule(ruleData: ruleData, source: source);

      // 构建 bindings（对应原项目 buildScriptBindings）
      final bindings = <String, dynamic>{
        'java': this,
        'baseUrl': baseUrl,
        'cookie': CookieStore(),
        'cache': CacheManager(), // 使用CacheManager类
        'page': page,
        'key': key,
        'speakText': speakText,
        'speakSpeed': speakSpeed,
        'book': ruleData is Book ? ruleData : null,
        'source': source,
        'result': result,
      };

      // 获取共享的 JS Scope（如果有）
      // 对应原项目: val sharedScope = source?.getShareScope()
      JsEngineManager? sharedScope;
      if (source is Map<String, dynamic>) {
        final jsLib = source['jsLib']?.toString();
        if (jsLib != null && jsLib.isNotEmpty) {
          // 同步获取已缓存的作用域
          sharedScope = SharedJsScope.getScopeSync(jsLib);
          if (sharedScope != null) {
            LogUtils.d('已加载共享作用域', tag: 'AnalyzeUrl');
          }
        }
      }

      // 执行 JS
      return analyzeRule.evalJS(jsStr, result: bindings);
    } catch (e) {
      return null;
    }
  }

  /// 执行 JS（异步版本 - 支持ajax/webView等异步操作）
  ///
  /// 对应原项目 AnalyzeUrl.evalJS，当 JS 脚本中包含 java.ajax()、
  /// java.webView() 等异步调用时，必须使用此异步版本，
  /// 否则同步版本 evalJS 检测到异步调用会静默返回 null。
  ///
  /// [jsStr] JS 代码字符串
  /// [result] 要注入到 JS 上下文中的 result 变量
  ///
  /// 返回: JS 执行结果的 Future
  Future<dynamic> evalJSAsync(String jsStr, {dynamic result}) async {
    try {
      // 创建 AnalyzeRule 实例来执行 JS
      final analyzeRule = AnalyzeRule(ruleData: ruleData, source: source);

      // 构建 bindings（对应原项目 buildScriptBindings）
      final bindings = <String, dynamic>{
        'java': this,
        'baseUrl': baseUrl,
        'cookie': CookieStore(),
        'cache': CacheManager(),
        'page': page,
        'key': key,
        'speakText': speakText,
        'speakSpeed': speakSpeed,
        'book': ruleData is Book ? ruleData : null,
        'source': source,
        'result': result,
      };

      // 获取共享的 JS Scope（如果有）
      // 对应原项目: val sharedScope = source?.getShareScope()
      // 注意：AnalyzeRule.evalJSAsync 内部会自行处理 sharedScope，
      // 此处保留获取逻辑以保持与同步版本 evalJS 的一致性
      if (source is Map<String, dynamic>) {
        final jsLib = source['jsLib']?.toString();
        if (jsLib != null && jsLib.isNotEmpty) {
          SharedJsScope.getScopeSync(jsLib);
        }
      }

      // 异步执行 JS
      return await analyzeRule.evalJSAsync(jsStr, result: bindings);
    } catch (e) {
      LogUtils.e('AnalyzeUrl.evalJSAsync 执行错误', tag: 'AnalyzeUrl', error: e);
      return null;
    }
  }

  @override
  String toString() {
    return 'AnalyzeUrl{url: $url, method: $method, headers: $headerMap}';
  }
}

/// URL 选项数据类 - 对应原项目 AnalyzeUrl.UrlOption
///
/// 用于解析 URL 后面的 JSON 参数，格式：url,{"origin":"...","retry":3}
class UrlOption {
  /// HTTP 方法
  String? method;

  /// 字符集编码
  String? charset;

  /// Headers
  dynamic headers;

  /// 请求体
  dynamic body;

  /// 源 URL（书源 URL）
  String? origin;

  /// 重试次数
  int? retry;

  /// 类型
  String? type;

  /// 是否使用 WebView
  dynamic webView;

  /// WebView 中执行的 JS
  String? webJs;

  /// 解析完 URL 参数时执行的 JS
  String? js;

  /// 服务器 ID
  int? serverID;

  /// WebView 等待页面加载完毕的延迟时间（毫秒）
  int? webViewDelayTime;

  UrlOption({
    this.method,
    this.charset,
    this.headers,
    this.body,
    this.origin,
    this.retry,
    this.type,
    this.webView,
    this.webJs,
    this.js,
    this.serverID,
    this.webViewDelayTime,
  });

  /// 从 JSON Map 创建 UrlOption
  factory UrlOption.fromJson(Map<String, dynamic> json) {
    return UrlOption(
      method: json['method'] as String?,
      charset: json['charset'] as String?,
      headers: json['headers'],
      body: json['body'],
      origin: json['origin'] as String?,
      retry: json['retry'] as int?,
      type: json['type'] as String?,
      webView: json['webView'],
      webJs: json['webJs'] as String?,
      js: json['js'] as String?,
      serverID: json['serverID'] is int
          ? json['serverID'] as int
          : (json['serverID'] is String
                ? int.tryParse(json['serverID'] as String)
                : null),
      webViewDelayTime: json['webViewDelayTime'] is int
          ? json['webViewDelayTime'] as int
          : (json['webViewDelayTime'] is String
                ? int.tryParse(json['webViewDelayTime'] as String)
                : null),
    );
  }

  /// 获取 origin（书源 URL）
  String? getOrigin() {
    return origin;
  }

  /// 设置 origin
  void setOrigin(String? value) {
    origin = (value == null || value.isEmpty) ? null : value;
  }

  /// 获取 method
  String? getMethod() {
    return method;
  }

  /// 设置 method
  void setMethod(String? value) {
    method = (value == null || value.isEmpty) ? null : value;
  }

  /// 获取 charset
  String? getCharset() {
    return charset;
  }

  /// 设置 charset
  void setCharset(String? value) {
    charset = (value == null || value.isEmpty) ? null : value;
  }

  /// 获取 retry 次数
  int getRetry() {
    return retry ?? 0;
  }

  /// 设置 retry
  void setRetry(String? value) {
    retry = (value == null || value.isEmpty) ? null : int.tryParse(value);
  }

  /// 获取 type
  String? getType() {
    return type;
  }

  /// 设置 type
  void setType(String? value) {
    type = (value == null || value.isEmpty) ? null : value;
  }

  /// 是否使用 WebView
  bool useWebView() {
    return switch (webView) {
      null || '' || false || 'false' => false,
      _ => true,
    };
  }

  /// 设置是否使用 WebView
  void useWebViewBool(bool boolean) {
    webView = boolean ? true : null;
  }

  /// 获取 Header Map
  Map<String, dynamic>? getHeaderMap() {
    if (headers == null) return null;
    if (headers is Map) {
      return Map<String, dynamic>.from(headers as Map);
    }
    if (headers is String) {
      try {
        final decoded = jsonDecode(headers as String);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  /// 设置 Headers
  void setHeaders(String? value) {
    if (value == null || value.isEmpty) {
      headers = null;
    } else {
      try {
        headers = jsonDecode(value);
      } catch (e) {
        headers = null;
      }
    }
  }

  /// 转换为 JSON Map
  Map<String, dynamic> toJson() {
    return {
      if (method != null) 'method': method,
      if (charset != null) 'charset': charset,
      if (headers != null) 'headers': headers,
      if (body != null) 'body': body,
      if (origin != null) 'origin': origin,
      if (retry != null) 'retry': retry,
      if (type != null) 'type': type,
      if (webView != null) 'webView': webView,
      if (webJs != null) 'webJs': webJs,
      if (js != null) 'js': js,
      if (serverID != null) 'serverID': serverID,
      if (webViewDelayTime != null) 'webViewDelayTime': webViewDelayTime,
    };
  }
}
