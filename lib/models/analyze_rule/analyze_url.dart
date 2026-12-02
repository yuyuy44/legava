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

import '../../helpers/cache_js_binding.dart'; // 统一的 cache 绑定
import '../../helpers/cookie_js_binding.dart'; // registerCookieBindings / cookieObjectScript
import '../../utils/json_extensions.dart';
import '../../utils/log_utils.dart';
import '../../helpers/js_packages.dart'; // JsPackages（Packages.java.* 兼容层）
import '../../helpers/js_source_runtime.dart'; // evaluateInlineJsLib（jsLib JSON 形式）
import '../../utils/js_engine/js_engine_manager.dart';
import '../../helpers/js_bridge.dart';
import '../../helpers/js_extensions.dart';
import '../../helpers/http/http_helper.dart';
import '../../helpers/http/str_response.dart';
import '../../helpers/http/cookie_store.dart';
import '../../helpers/http/http_stack_config.dart'; // 单栈开关
import '../../helpers/http/sync_http_worker.dart'; // Rust 单栈请求
import '../../utils/sync_http_rust.dart'; // SyncHttpResponse
import '../../helpers/http/backstage_webview_helper.dart'; // BackstageWebView 辅助工具
import '../../helpers/cache_manager.dart';
import '../../helpers/concurrent_rate_limiter.dart'; // 并发限流器
import '../../helpers/config/app_config.dart'; // AppConfig（对应原项目 AppConfig.userAgent）
import '../../utils/encoder_utils.dart';
import '../../utils/network_utils.dart';
import '../../utils/url_encoder.dart';
import '../../constants/app_const.dart'; // AppConst.uaName（对应原项目 AppConst.UA_NAME）
import '../shared_js_scope.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/base_source.dart'; // BaseSource
import 'analyze_rule_tool.dart'; // AnalyzeRule
import 'java_bindings.dart'; // kJavaObjectScript（java 对象统一绑定）
import 'rule_analyzer.dart'; // RuleAnalyzer（对应原项目 RuleAnalyzer.innerRule）
import '../../utils/app_navigator_key.dart'; // appNavigatorKey（用于 WebView 模式获取 BuildContext）
import '../../utils/app_i18n.dart'; // AppI18n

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

  /// 嵌入 JS 代码：`<js>...</js>` 或 `@js:...`
  /// 对齐原项目 AppPattern.JS_PATTERN: < js >([\w\W]*?)< /js >|@js:([\w\W]*)
  /// 注意: 原项目使用 @js: (冒号), 不是 @js() (括号)
  /// @js: 后面跟 JS 代码, 会替换整个 ruleUrl
  static final RegExp _jsEmbedPattern = RegExp(
    r'<js>([\s\S]*?)</js>|@js:([\s\S]*)',
    caseSensitive: false,
  );

  /// 页数模式判断：{{1,2,3}} 格式
  static final RegExp _pageNumbersRegex = RegExp(r'^\d+(?:,\d+)*$');

  /// 页码占位符（对齐上游 `pagePattern = Pattern.compile("<(.*?)>")`）
  ///
  /// 上游 `<...>` 里是**任意内容**（按 `,` 拆分后取第 page 项），
  /// 常见写法 `<,index_{{page}}.html>`：第 1 页取空串（即目录首页），
  /// 第 2 页起取 `index_2.html`。
  /// 此前只支持 `<1,2,3>` 这种纯数字列表，导致上述写法原样保留，
  /// 请求地址里带着 `<` `>`（被百分号编码成 %3C / %3E）→ 404。
  ///
  /// `{{1,2,3}}` 是本端的兼容扩展（上游没有），一并保留。
  static final RegExp _pagePattern = RegExp(r'<(.*?)>|\{\{(\d+(?:,\d+)*)\}\}');

  /// XML Content-Type 检测（application/xml 或 text/xml）
  static final RegExp _xmlContentTypeRegex = RegExp(
    r'application/xml|text/xml',
  );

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
  ///
  /// 非 final：URL 选项里的 `timeout` 会覆盖它（对应原项目
  /// `option.getTimeout()?.let { readTimeoutMs = it }`）。
  int? readTimeout;

  /// 调用超时时间（毫秒）
  final int? callTimeout;

  /// 初始 Header Map
  final Map<String, String>? headerMapF;

  /// 是否包含登录 Header
  final bool hasLoginHeader;

  /// 额外参数（对应上游 `AnalyzeUrl.extraParams`）
  ///
  /// 既参与 URL 模板里的 `{{name}}` 替换，也注入 JS bindings
  /// （`page` 按上游 `toIntOrNull()` 转数字）。
  /// 段评用它注入 paraIndex / paraData / page。
  final Map<String, String>? extraParams;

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

  /// 自定义 DNS 解析（对应上游 UrlOption.dnsIp / 别名 resolveIp）
  String? dnsIp;

  /// 重试次数
  int retry = 0;

  /// 是否使用 WebView
  bool useWebView = false;

  /// WebView 中执行的 JS
  String? webJs;

  /// 得到访问结果后执行的 JS，执行结果作为 body
  ///
  /// 对应原项目 `UrlOption.bodyJs`：用于对响应正文做二次处理（解密/裁剪等）。
  String? bodyJs;

  /// 是否跟随重定向（对应原项目 `UrlOption.followRedirects`）
  ///
  /// null 表示未指定，沿用 HttpHelper 的默认值（跟随）。
  bool? followRedirects;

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
    this.extraParams,
  }) {
    // 初始化并发限流器（对应原项目 Line 105）
    //
    // 订阅源（RssSource）同样有 concurrentRate 字段，上游对任何
    // BaseSource 都生效；此前只认 BookSource，订阅源的限流形同虚设。
    concurrentRateLimiter = ConcurrentRateLimiter(
      source is BaseSource ? source : null,
    );

    // 注意：_init() 中的异步操作将在首次调用时执行
    // 这里先执行同步部分
    _initSync();

    // 执行 URL 初始化（含 JS 求值、关键字替换、URL 选项解析）
    _initUrl();

    // 初始化 domain（对应上游 AnalyzeUrl.kt:148-151）
    _updateDomain();
  }

  /// 初始化 domain（对应上游 AnalyzeUrl.kt:148-151）
  ///
  /// sourceKey 不是 URL（如 "AutoTask"）时用它，否则用**请求 url** 的二级域。
  ///
  /// 必须放在 URL 初始化之后：此前在 url 还是空串时就算 domain，
  /// Map 形式的源（JS 单文件源 / js_extensions.ajax）domain 恒为 ''，
  /// Cookie 全部落到空域；书源跨域请求也按书源域而非请求域存 Cookie。
  void _updateDomain() {
    final sourceKey = source is BaseSource
        ? (source as BaseSource).getKey()
        : null;
    domain = (sourceKey != null && NetworkUtils.getBaseUrl(sourceKey) == null)
        ? sourceKey
        : NetworkUtils.getSubDomain(url);
  }

  /// URL 异步求值是否已完成
  bool _urlAsyncEvaluated = false;

  /// URL 里是否含 JS（构造期只能同步求值，`java.ajax` 拿不到结果）
  ///
  /// 上游 Rhino 用 `runBlocking` 让 `java.ajax` 在 URL 求值时同步返回；
  /// QuickJS 没有阻塞能力，同步路径下 `java.ajax` 只会得到 Promise。
  /// 因此含 JS 的 URL 在**发请求前**用异步链路重新求值一遍。
  bool get _urlHasJs =>
      mUrl.contains('@js:') ||
      mUrl.contains('<js>') ||
      mUrl.contains('{{') ||
      ruleUrl.contains('@js:');

  /// 发请求前用异步链路重新求值 URL（解锁 `@js:` / `{{}}` 里的 `java.ajax`）
  Future<void> _ensureUrlAsyncEvaluated() async {
    if (_urlAsyncEvaluated) return;
    _urlAsyncEvaluated = true;
    if (!_urlHasJs) return;
    try {
      ruleUrl = mUrl;
      await _analyzeJsAsync();
      await _replaceKeyPageJsAsync();
      _analyzeUrl();
      _updateDomain();
    } catch (e) {
      LogUtils.e('URL 异步求值失败: $mUrl', tag: 'AnalyzeUrl', error: e);
    }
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
      // 对应原项目 AnalyzeUrl.kt:139-147:
      // source?.getHeaderMap(hasLoginHeader && isLoginHeaderSite(mUrl))
      //
      // 订阅源（RssSource）与书源一样都是 BaseSource，此前只判断 BookSource，
      // 订阅源里写的 UA/Referer/Cookie 全被丢掉，站点直接回 403/空页。
      if (source is Map<String, dynamic>) {
        final headers = source['header'] ?? source['headers'];
        if (headers is Map) {
          headers.forEach((key, value) {
            headerMap[key.toString()] = value.toString();
          });
        }
      } else if (source is BaseSource) {
        try {
          headerMap.addAll(
            source.getHeaderMap(
              hasLoginHeader: hasLoginHeader && _isLoginHeaderSite(mUrl),
            ),
          );
        } catch (_) {
          // header 规则执行失败不应阻断请求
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

  /// 登录头（token/Authorization 等）只发给源的同站请求
  ///
  /// 对应原项目 AnalyzeUrl.kt:162-170 `isLoginHeaderSite`：
  /// 封面等资源常托管在第三方 CDN，跨域携带认证头会被对方风控拦截；
  /// 与 Cookie 的域处理保持同一粒度（按二级域名对齐）。
  /// 相对链接按 baseUrl 判定；无法判定域名时保持原有行为（仍附加登录头）。
  ///
  /// 注意：此处以初始 URL 判定，@js 重写后的跨域跳转不在此保护范围内，
  /// 需要跨域携带认证头的场景可由 urlOption headers 显式指定。
  bool _isLoginHeaderSite(String url) {
    final src = source;
    if (src is! BaseSource) return true;
    final sourceDomain = NetworkUtils.getSubDomainOrNull(src.getKey());
    if (sourceDomain == null) return true;
    var target = url;
    if (!target.toLowerCase().startsWith('http')) {
      target = baseUrl;
    }
    if (target.isEmpty) return true;
    final targetDomain = NetworkUtils.getSubDomainOrNull(target);
    if (targetDomain == null) return true;
    return targetDomain.toLowerCase() == sourceDomain.toLowerCase();
  }

  /// 处理 URL（同步初始化）
  void _initUrl() {
    ruleUrl = mUrl;

    // 1. 执行 @js{}, <js></js>
    _analyzeJs();

    // 2. 替换关键字、页数、JS
    _replaceKeyPageJs();

    // 3. 解析 URL
    _analyzeUrl();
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
      result = _jsResultToString(_evalJsSync(jsCode, result));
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

          // 跳过页数模式 {{1,2,3}}，由后续 pagePattern 处理
          // 对应原项目: pagePattern 使用 <(.*?)> 格式，不会与 {{...}} 冲突
          // Flutter 兼容: {{1,2,3}} 格式由 pagePattern 处理，此处跳过
          if (_pageNumbersRegex.hasMatch(trimmedContent)) {
            return null; // 返回 null，innerRule 会保留原内容
          }

          // 优先尝试简单变量替换（不依赖 JS 引擎）
          // 对应原项目 evalJS(it)，当 JS 引擎不可用时作为降级方案
          final simpleResult = _trySimpleVarReplace(trimmedContent);
          if (simpleResult != null) return _emptyToSentinel(simpleResult);

          // 将所有内容都作为 JS 代码执行（对应原项目的 evalJS(it)）
          // 这样 {{key}}、{{page}}、{{js:code}} 都能正确处理
          final jsResult = _evalJsSync(trimmedContent);

          if (jsResult is String) {
            return _emptyToSentinel(jsResult);
          } else if (jsResult is num && jsResult % 1 == 0) {
            // 对应原项目: jsEval is Double && jsEval % 1.0 == 0.0 -> String.format("%.0f", jsEval)
            return jsResult.toInt().toString();
          } else {
            // 对应上游 `evalJS(it) ?: ""`：无返回值的副作用调用
            //（如 {{cookie.removeCookie(source.key)}}）应替换成空串，
            // 而不是字符串 'null'（会让 URL 前缀变成 "null/..."）。
            return _emptyToSentinel(_jsResultToString(jsResult));
          }
        },
      );

      // 对应原项目: if (url.isNotEmpty()) ruleUrl = url
      if (url.isNotEmpty) {
        ruleUrl = _stripEmptySentinels(url);
      }
    }

    // 2. Page: <1,2,3> 或 {{1,2,3}} （特殊格式，不在 JS 中处理）
    _replacePageNumbers();
  }

  /// 「空替换」占位符
  ///
  /// `RuleAnalyzer.innerRule`（与上游同源）在回调返回空串时**保留原文**，
  /// 于是 `{{cookie.removeCookie(source.key)}}` 这类副作用调用会原样留在
  /// URL 里。用一个哨兵值占位、事后统一删除，就能真正把它替换成空串。
  static const String _emptySentinel = '\u0000__LEGADO_EMPTY__\u0000';

  static String _emptyToSentinel(String value) =>
      value.isEmpty ? _emptySentinel : value;

  static String _stripEmptySentinels(String value) =>
      value.replaceAll(_emptySentinel, '');

  /// JS 求值结果转 URL 字符串。
  ///
  /// QuickJS 的异步桥返回 Promise；同步路径下它可能以 `Future<dynamic>` 对象
  /// 出现。直接 `toString()` 会把 `Instance of 'Future<dynamic>'` 拼进 URL，
  /// 发起请求后才报 unknown host。这里统一当作“未取值”处理为空串。
  static String _jsResultToString(Object? value) {
    if (value == null || value is Future) return '';
    final text = value.toString().trim();
    final lower = text.toLowerCase();
    if (lower.contains("instance of 'future") ||
        lower.contains('future<') ||
        lower.contains('futuredynamic') ||
        lower == '[object promise]') {
      return '';
    }
    return text;
  }

  /// 替换页数区间（对应上游 `pagePattern = Pattern.compile("<(.*?)>")`）
  void _replacePageNumbers() {
    final currentPage = page;
    if (currentPage == null) return;

    // 逐次 replaceFirst：上游也是 matcher.find() 循环替换，
    // 且替换结果里不会再出现 <...>（如把 <,index_2.html> 换成 index_2.html）。
    var url = ruleUrl;
    for (final match in _pagePattern.allMatches(url).toList()) {
      final tagPattern = match.group(1);
      final pagesStr = tagPattern ?? match.group(2) ?? '';
      final pages = pagesStr.split(',');

      // 对应原项目: if (page < pages.size) pages[page - 1] else pages.last()
      //
      // 注意上游是 **严格小于**（`{{1,2,3}}` 是本端扩展，用 <=）：
      // `<,index_2.html>` → pages=['','index_2.html']
      //   page=1 → 1 < 2 → pages[0] = ''（首页）
      //   page=2 → 2 < 2 不成立 → pages.last() = 'index_2.html'
      final replacement = tagPattern != null
          ? (currentPage < pages.length
                ? pages[currentPage - 1].trim()
                : pages.last.trim())
          : (currentPage <= pages.length
                ? pages[currentPage - 1].trim()
                : pages.last.trim());

      url = url.replaceFirst(match.group(0)!, replacement);
    }
    ruleUrl = url;
  }

  /// 执行 `@js:` / `<js>`（异步版本，支持 `java.ajax`）
  ///
  /// 与同步版逻辑一致，只是每段 JS 用异步求值：
  /// 前置片段与 `@result` 的拼接规则保持不变。
  Future<void> _analyzeJsAsync() async {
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
      final evaluated = await _evalJsAsync(jsCode, result);
      result = _jsResultToString(evaluated);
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

  /// 替换 `{{...}}`（异步版本，支持 `java.ajax`）
  ///
  /// `RuleAnalyzer.innerRule` 的回调是同步的，这里先用占位符把内嵌内容
  /// 抽出来，再逐个异步求值替换回去。
  Future<void> _replaceKeyPageJsAsync() async {
    if (ruleUrl.contains('{{') && ruleUrl.contains('}}')) {
      final analyze = RuleAnalyzer(ruleUrl);
      final placeholders = <String, String>{};
      var index = 0;

      final url = analyze.innerRule(
        '{{',
        startStep: 2,
        endStep: 2,
        fr: (content) {
          final trimmedContent = content.trim();
          // 跳过页数模式 {{1,2,3}}，由 _replacePageNumbers 处理
          if (_pageNumbersRegex.hasMatch(trimmedContent)) {
            return null;
          }
          final token = '__LEGADO_URL_VAR_${index++}__';
          placeholders[token] = content;
          return token;
        },
      );

      if (url.isNotEmpty) {
        ruleUrl = url;
      }

      for (final entry in placeholders.entries) {
        final value = await _evalTemplateValueAsync(entry.value);
        ruleUrl = ruleUrl.replaceAll(entry.key, value);
      }
    }

    _replacePageNumbers();
  }

  /// 求值一个 `{{...}}` 内嵌表达式（异步）
  Future<String> _evalTemplateValueAsync(String content) async {
    final trimmed = content.trim();
    // 优先走简单变量替换（不依赖 JS 引擎），与同步版一致
    final simpleResult = _trySimpleVarReplace(trimmed);
    if (simpleResult != null) return simpleResult;

    final jsResult = await _evalJsAsync(trimmed);
    if (jsResult is String) return jsResult;
    if (jsResult is num && jsResult % 1 == 0) {
      return jsResult.toInt().toString();
    }
    return _jsResultToString(jsResult);
  }

  /// 异步执行一段 JS（URL 求值用）
  ///
  /// 复用 [AnalyzeRule.evalJSAsync]：它已有完整的 bindings（java/cookie/
  /// cache/source/baseUrl/page/key…）并能真正 await `java.ajax`。
  Future<dynamic> _evalJsAsync(String jsStr, [dynamic result]) async {
    final analyzeRule = AnalyzeRule(ruleData: ruleData, source: source);
    try {
      if (baseUrl.isNotEmpty) analyzeRule.setBaseUrl(baseUrl);
      final ret = await analyzeRule.evalJSAsync(
        jsStr,
        result: result,
        extraBindings: _jsExtraBindings(),
      );
      // 规则里 java.headerMap.put(...) 写下的请求头，上游会直接影响本次
      // 请求（java.headerMap 就是本对象的 headerMap），这里在求值后合并。
      if (analyzeRule.jsHeaderOverrides.isNotEmpty) {
        headerMap.addAll(analyzeRule.jsHeaderOverrides);
      }
      return ret;
    } finally {
      analyzeRule.dispose();
    }
  }

  /// headerMap 序列化成 JSON 字符串注入 JS
  ///
  /// 不能直接把 Map 交给 bindings：本端 headerMap 是自定义 TreeMap，
  /// `JsonExtensions.encodeCompact` 认不出它，会退化成
  /// `Instance of ...` 这样的非法 JS 字面量，导致整段脚本语法错误。
  String _encodeHeaderMapJson() {
    try {
      return jsonEncode(Map<String, String>.from(headerMap));
    } catch (_) {
      return '{}';
    }
  }

  /// 简单变量替换（不依赖 JS 引擎）
  /// 对应原项目 evalJS(it)，当内容为已知变量名时直接返回值
  /// 返回 null 表示不是简单变量，需要走 JS 引擎
  String? _trySimpleVarReplace(String content) {
    // extraParams 优先（对应上游 `extraParams?.get(key)?.let { return it }`）
    final extra = extraParams?[content];
    if (extra != null) return extra;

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

    // 构建绝对 URL
    url = _getAbsoluteUrl(baseUrl, urlNoOption);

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
            if (upperMethod == 'GET' ||
                upperMethod == 'POST' ||
                upperMethod == 'PUT' ||
                upperMethod == 'DELETE' ||
                upperMethod == 'PATCH' ||
                upperMethod == 'HEAD') {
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

          // 解析 bodyJs（得到响应后执行的 JS，结果作为 body）
          if (options.containsKey('bodyJs')) {
            bodyJs = options['bodyJs'] as String?;
          }

          // 解析 timeout（毫秒）：覆盖 readTimeout，对应原项目 readTimeoutMs
          //
          // 上游接受 String/Float/Double/Number（如 "1500.0"），
          // 且 `<=0` 视为清空。此前只 int.tryParse，浮点写法直接失效。
          final timeoutValue = options['timeout'];
          if (timeoutValue != null) {
            final value = timeoutValue is num
                ? timeoutValue.toDouble()
                : double.tryParse(timeoutValue.toString().trim());
            if (value != null) {
              readTimeout = value < 1 ? null : value.toInt();
            }
          }

          // 解析 followRedirects（对应原项目 UrlOption.followRedirects）
          //
          // 上游语义：`"0"/0` → false；`"1"/1/true` → true；
          // 其它非法值 → null（保持默认）。此前 `"0"` 被当成 true，
          // 需要「不跟随」的源会跟着跳走。
          if (options.containsKey('followRedirects')) {
            final redirectValue = options['followRedirects'];
            if (redirectValue is bool) {
              followRedirects = redirectValue;
            } else if (redirectValue != null) {
              final text = redirectValue.toString().trim().toLowerCase();
              if (text == '0' || text == 'false') {
                followRedirects = false;
              } else if (text == '1' || text == 'true') {
                followRedirects = true;
              } else {
                followRedirects = null;
              }
            }
          }

          // 解析 js（解析完 URL 后执行的 JS）
          if (options.containsKey('js')) {
            final jsStr = options['js'] as String?;
            if (jsStr != null && jsStr.isNotEmpty) {
              final jsResult = _evalJsSync(jsStr, url);
              url = _jsResultToString(jsResult);
            }
          }

          // 解析 dnsIp（上游 @SerializedName 的 alternate = "resolveIp"）：
          // 把域名解析到指定 IP，交给 Rust reqwest 的 ClientBuilder.resolve。
          final dnsValue = options['dnsIp'] ?? options['resolveIp'];
          if (dnsValue != null && dnsValue.toString().trim().isNotEmpty) {
            dnsIp = dnsValue.toString().trim();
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

    // 根据 method 处理（对应原项目 AnalyzeUrl.kt Line 302-316：只有 POST
    // 不做 query 拆分，HEAD 等其它方法都走「拆 query」分支）
    if (method != 'POST') {
      final pos = url.indexOf('?');
      if (pos != -1) {
        _analyzeQuery(url.substring(pos + 1));
        urlNoQuery = url.substring(0, pos);

        // 使用编码后的查询参数更新 URL
        if (encodedQuery != null && encodedQuery!.isNotEmpty) {
          url = '$urlNoQuery?$encodedQuery';
        }
      }
    } else if (method == 'POST' ||
        method == 'PUT' ||
        method == 'DELETE' ||
        method == 'PATCH') {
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
      // 对应原项目: if (NetworkUtils.encodedQuery(params)) return params
      //
      // 原项目是按字符集逐字符判断（见 NetworkUtils.encodedQuery），
      // 这里不能再用「不含空格且不含中文就算已编码」的近似写法：
      // 那样 `q=a"b`、`a#b` 这类串会被误判为已编码而原样发出。
      if (NetworkUtils.encodedQuery(params)) {
        return params;
      }

      // 对应原项目: return queryEncoder.encode(params, charset)
      // （AnalyzeUrl.kt:298）
      //
      // queryEncoder = RFC3986.UNRESERVED.orNew(PercentCodec.of(...))
      // 是 hutool 的 PercentCodec，安全字符集远大于 Uri.encodeComponent，
      // 例如 `!$%&()*+,/:;=?@` 都保留不编码。
      return UrlEncoder.queryEncode(params, actualCharset);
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

  /// 编码单个值（对应原项目 StringBuilder.appendEncoded，AnalyzeUrl.kt:331）
  String _appendEncoded(String value, bool checkEncoded, String charset) {
    if (checkEncoded && NetworkUtils.encodedForm(value)) {
      return value;
    } else if (charset == 'escape') {
      // 对应原项目: EncoderUtils.escape(value)
      return EncoderUtils.escape(value);
    } else {
      // 对应原项目: URLEncoder.encode(value, charset)
      //
      // 注意必须带 charset：书源声明 GBK 时这里要编出 GBK 字节，
      // 之前用 Uri.encodeComponent 恒为 UTF-8，GBK 书源的搜索/表单会发错字节。
      return UrlEncoder.javaUrlEncode(value, charset);
    }
  }

  /// 执行 JS
  /// 评估 JS 代码（同步版本）
  dynamic _evalJsSync(String jsStr, [dynamic result]) {
    // 同步 URL 模板每次调用都可能创建一个 QuickJS 运行时；3923 个书源
    // 批量校验时若不释放会持续占用原生内存。
    final manager = JsEngineManager.createSync();
    try {
      // 对应原项目：RhinoScriptEngine.eval(jsStr, scope, coroutineContext)

      // 2. 取出 jsLib（稍后求值到当前引擎）
      //
      // source 可能是 Map（书源字段的 JSON 形式），也可能是 BookSource
      // 等实体对象；只判断 Map 会漏掉后者，导致 jsLib 取不到。
      String? jsLib;
      if (source is Map<String, dynamic>) {
        jsLib = source['jsLib']?.toString();
      } else if (source is BaseSource) {
        jsLib = source.jsLib;
      }

      // 3. 创建引擎并注入 bindings
      final engine = manager.createEngine('AnalyzeUrl', source: source);

      // 2.5. 注册 java.put 和 java.get 桥接方法
      final bridge = JsBridge(
        engine,
        jsExt: _JsExtensionsWrapper(source: source),
      );

      // 注册所有 JsExtensions 桥接方法（包括 ajax/webView 等）
      bridge.registerAllSync();

      // source 不能只注入 JSON：jsLib 里的 bhost() 等函数会调用
      // source.getVariable() / source.setVariable()，缺少桥接时直接抛
      // “is not a function”，订阅源整块不可用。
      if (source != null) {
        registerSourceApiBindings(bridge, source);
      }

      // jsLib 常通过 Packages.java.* 调用 Java 类（如七猫源的 MD5 签名），
      // 缺少兼容层时 jsLib 一加载就会失败。
      JsPackages.registerTo(bridge);
      engine.evaluate(JsPackages.jsSource);
      String? ownerUrl;
      try {
        ownerUrl = source?.bookSourceUrl as String?;
      } catch (_) {}
      JsPackages.injectMissingOwner(engine, ownerUrl);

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
      //
      // 原项目 java 就是 AnalyzeUrl 实例，JsExtensions 的所有方法都能调用。
      // 这里统一用 kJavaObjectScript（规则求值/发现页同一份），
      // 早前手写的那份只映射了 ajax/webView/编码类，书源在 {{...}}、
      // @js: 里调用 java.t2s / java.timeFormat / java.hexDecodeToString
      // 等都会得到 undefined。
      //
      // java.put/get 仍是 AnalyzeUrl 自己的变量读写（对应 AnalyzeUrl.kt:426-449）。
      bridge.register('javaGetKey', (args) {
        final src = source;
        return src is BaseSource ? src.getKey() : '';
      });
      bridge.register('javaGetTag', (args) {
        final src = source;
        return src is BaseSource ? src.getTag() : '';
      });
      engine.evaluate(kJavaObjectScript);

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

      // kJavaObjectScript 里 java.getCookie/setCookie 调用的是
      // cookieGetCookie / cookieSetCookie（规则求值作用域里的命名），
      // 本引擎没有那套桥接，这里补同义别名。
      bridge.register('cookieGetCookie', (args) {
        if (args is List && args.isNotEmpty) {
          return cookieStore.getCookie(args[0].toString()) ?? '';
        }
        return '';
      });
      bridge.register('cookieSetCookie', (args) {
        if (args is List && args.length >= 2) {
          cookieStore.setCookie(args[0].toString(), args[1].toString());
          return true;
        }
        return false;
      });

      // cookie.removeCookie：源里常见的「搜索前清登录态」写法
      bridge.register('cookieRemoveCookie', (args) {
        if (args is List && args.isNotEmpty) {
          cookieStore.removeCookie(args[0].toString());
        }
        return null;
      });
      // cookie.getKey / replaceCookie：与其余绑定表保持一致。
      // 上游 `cookie` 对象是完整的 CookieStore（getCookie / getKey / setCookie /
      // replaceCookie / removeCookie），少一个方法就会让用它的 jsLib 静默失效。
      bridge.register('cookieGetKey', (args) {
        if (args is List && args.length >= 2) {
          return cookieStore.getKey(args[0].toString(), args[1].toString());
        }
        return '';
      });
      bridge.register('cookieReplaceCookie', (args) {
        if (args is List && args.length >= 2) {
          cookieStore.replaceCookie(args[0].toString(), args[1].toString());
          return true;
        }
        return false;
      });

      // cookie 全方法统一由共享绑定注册（后注册覆盖上面的历史同名桥）
      registerCookieBindings(bridge);

      engine.evaluate('''
        var cookie = {
          // 获取指定域名的 Cookie
          getCookie: function(domain) {
            return cookieGet(domain);
          },

          // 保存 Cookie
          setCookie: function(url, cookie) {
            return cookieSet(url, cookie);
          },

          // 删除 Cookie（对应上游 CookieStore.removeCookie）
          removeCookie: function(url) {
            return cookieRemoveCookie(url);
          },

          // 取单个 Cookie 的值（对应上游 CookieStore.getKey）
          getKey: function(url, key) {
            return cookieGetKey(url, key);
          },

          // 合并写入 Cookie（对应上游 CookieStore.replaceCookie）
          replaceCookie: function(url, cookie) {
            return cookieReplaceCookie(url, cookie);
          }
        };
      ''');
      // 补齐 cookie 的 clear / cookieToMap / mapToCookie / setWebCookie 等
      engine.evaluate(cookieObjectScript);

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
          return value?.toString();
        }
        return null;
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
        // 同步版本：先读内存；onlyDisk 时跳过内存。数据库只能异步读取，
        // 未命中返回 null（对齐上游 CacheManager.get），并触发异步回填。
        if (args is List && args.isNotEmpty) {
          final key = args[0].toString();
          final onlyDisk = args.length >= 2 && args[1] == true;
          if (!onlyDisk) {
            final memoryValue = cacheGetFromMemory(key);
            if (memoryValue != null) return memoryValue.toString();
          }
          unawaited(
            cacheGet(key, onlyDisk: onlyDisk)
                .then((value) {
                  if (value != null) cachePutMemory(key, value);
                })
                .catchError((_) {}),
          );
        }
        return null;
      });

      // 共享 cache 脚本里其余四个方法所需的桥
      bridge.register('cacheGetFile', (args) {
        if (args is List && args.isNotEmpty) {
          final key = args[0].toString();
          final memoryValue = cacheGetFromMemory(key);
          if (memoryValue != null) return memoryValue.toString();
          unawaited(
            cacheGetFile(key)
                .then((value) {
                  if (value != null) cachePutMemory(key, value);
                })
                .catchError((_) {}),
          );
        }
        return null;
      });
      bridge.register('cachePutFile', (args) {
        if (args is List && args.length >= 2) {
          final saveTime = args.length > 2
              ? int.tryParse(args[2].toString()) ?? 0
              : 0;
          cachePutSync(
            args[0].toString(),
            args[1].toString(),
            saveTime: saveTime,
          );
          return true;
        }
        return false;
      });
      bridge.register('cacheDelete', (args) {
        if (args is List && args.isNotEmpty) {
          cacheDeleteMemory(args[0].toString());
          unawaited(cacheDelete(args[0].toString()));
          return true;
        }
        return false;
      });
      bridge.register('cacheDeleteMemory', (args) {
        if (args is List && args.isNotEmpty) {
          cacheDeleteMemory(args[0].toString());
          return true;
        }
        return false;
      });

      // 与其它作用域共用同一份 cache 绑定（8 个方法）
      engine.evaluate(cacheObjectScript);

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
      //
      // 原项目直接把 source 实体作为 Rhino 作用域变量，JS 可调用其
      // getVariable/setVariable 等方法；这里注入序列化字段 + 同名方法。
      if (source != null) {
        try {
          engine.evaluate(buildSourceObjectScript(source));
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

      // 3.5 求值 jsLib（对应原项目 source.getShareScope() 的共享作用域）
      //
      // 原项目把 jsLib 预先执行进共享作用域，规则脚本在该作用域内运行，
      // 因而可直接调用 jsLib 定义的函数（如七猫源的 qmTag()）。
      // 这里必须在**同一个引擎**内求值：不同引擎不共享全局变量，
      // 否则 {{qmTag(...)}} 之类的 URL 模板会报 "qmTag is not defined"。
      final lib = jsLib;
      if (lib != null && lib.isNotEmpty) {
        // CryptoJS：URL 模板（{{...}} / @js:）里也可能直接用，
        // 同步路径只能复用进程内已加载过的源码。
        final cryptoJs = SharedJsScope.cryptoJsSourceSync;
        if (SharedJsScope.needsCryptoJs(lib) && cryptoJs != null) {
          try {
            engine.evaluate(cryptoJs);
            engine.evaluate(SharedJsScope.cryptoJsRandomPatch);
          } catch (_) {
            // CryptoJS 求值失败不阻断脚本
          }
        }
        try {
          // jsLib 支持 {"name": "代码或 http URL"}；远程地址读已缓存源码
          evaluateInlineJsLib(
            engine,
            lib,
            resolveUrl: SharedJsScope.getCachedJsSync,
          );
        } catch (e) {
          // jsLib 求值失败不阻断脚本
        }
      }

      // 4. 执行 JS 代码
      final jsResult = engine.evaluate(jsStr);

      // 5. 返回结果
      return jsResult;
    } catch (e) {
      LogUtils.e('JS执行错误', tag: 'AnalyzeUrl', error: e);
      return '';
    } finally {
      manager.disposeSync();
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
    // extraParams 优先（对应上游 `extraParams?.get(key)?.let { return it }`）
    final extra = extraParams?[key];
    if (extra != null) return extra;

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
    // URL 含 JS 时先用异步链路求值（解锁 @js:/{{}} 里的 java.ajax）
    await _ensureUrlAsyncEvaluated();

    // 如果 type 不为空，返回十六进制字符串
    //
    // 对应原项目 `if (type != null) return StrResponse(url, HexUtil.encodeHexStr(...))`：
    // 十六进制串是**正文**（依赖 type 取二进制的源直接拿 body），
    // 此前放进 errorBody 且 body 为空，这类源只能拿到空正文。
    if (type != null) {
      final bytes = await getByteArrayAwait();
      return StrResponse(
        url: url,
        body: _bytesToHex(bytes),
        code: 200,
        message: 'OK',
      );
    }

    // 并发控制（对应原项目 Line 419: concurrentRateLimiter.withLimit）
    return await concurrentRateLimiter.withLimit(() async {
      // 设置 Cookie
      _setCookie();

      StrResponse strResponse;

      if (useWebView && useWebViewParam && method != 'HEAD') {
        // 使用 WebView（对应原项目 Line 423-441）
        // Flutter 特有：需要 BuildContext
        // 对齐 js_extensions.dart 的 webViewAsync：通过 navigatorKey.currentContext 获取
        // BuildContext，避免在 WebBook.exploreBookAwait 等顶层调用处强制传递 context
        // （原项目 BackstageWebView 是纯后台运行无 UI，不需要 BuildContext）
        final BuildContext? effectiveContext =
            context ?? appNavigatorKey.currentContext;
        if (effectiveContext == null) {
          throw Exception(AppI18n.t('webview_needs_context'));
        }

        // 对齐上游 AnalyzeUrl.kt:482-517：
        // - POST：先用真实请求拿到响应（含登录/签名结果），再把**响应**交给 WebView；
        // - 其它方法：WebView 直接打开**含 query 的完整 url**。
        //
        // 此前 POST 把请求体（表单串）当 html 塞给 WebView，且 GET 丢了 query，
        // 这两类源都拿不到正确页面。
        if (method == 'POST') {
          final client = HttpHelper();
          final res = await _executeHttpRequest(
            client,
            _getEffectiveCallTimeout(),
          );
          // followRedirects=false 且是 3xx：直接返回原始响应，不进 WebView
          if (followRedirects == false && res.code >= 300 && res.code <= 399) {
            _saveCookie();
            return res;
          }
          if (!effectiveContext.mounted) {
            throw Exception(AppI18n.t('webview_needs_context'));
          }
          strResponse = await BackstageWebViewHelper.execute(
            context: effectiveContext,
            url: res.url,
            html: res.body,
            javaScript: webJs ?? jsStr,
            sourceRegex: sourceRegex,
            headerMap: headerMap.isEmpty ? null : headerMap,
            delayTime: webViewDelayTime,
            // 对应上游 `tag = source?.getKey()`：任何 BaseSource 都要带 tag，
            // 否则 BackstageWebView 直接跳过 Cookie 回写（`tag == null` 短路），
            // 订阅源走 webView 时拿不到登录态。
            tag: source is BaseSource ? (source as BaseSource).getKey() : null,
          );
        } else {
          strResponse = await BackstageWebViewHelper.execute(
            context: effectiveContext,
            url: url,
            javaScript: webJs ?? jsStr,
            sourceRegex: sourceRegex,
            headerMap: headerMap.isEmpty ? null : headerMap,
            delayTime: webViewDelayTime,
            // 对应上游 `tag = source?.getKey()`：任何 BaseSource 都要带 tag，
            // 否则 BackstageWebView 直接跳过 Cookie 回写（`tag == null` 短路），
            // 订阅源走 webView 时拿不到登录态。
            tag: source is BaseSource ? (source as BaseSource).getKey() : null,
          );
        }

        // 请求完成后保存 CookieJar 中的 Cookie（对应原项目 AnalyzeUrl.kt Line 635-646: saveCookie()）
        _saveCookie();
        return strResponse;
      } else {
        // 普通 HTTP 请求（HttpHelper 已支持 proxy 参数）
        final client = HttpHelper();
        // 计算最终的 callTimeout（对应原项目 getClient() 逻辑）
        final effectiveCallTimeout = _getEffectiveCallTimeout();

        // 对应原项目 newCallStrResponse(retry)：网络层失败时整调用重试
        strResponse = await _executeHttpRequest(client, effectiveCallTimeout);

        // 请求完成后保存 CookieJar 中的 Cookie（对应原项目 line 635-646: saveCookie()）
        _saveCookie();

        // 检查是否是 XML 且缺少声明（对应原项目 AnalyzeUrl.kt:544-547）
        final contentType = strResponse.headers['content-type'];
        final isXml =
            contentType != null && _xmlContentTypeRegex.hasMatch(contentType);

        if (isXml && strResponse.body?.trim().startsWith('<?xml') == false) {
          return _copyStrResponse(
            strResponse,
            body: '<?xml version="1.0"?>${strResponse.body ?? ''}',
          );
        }

        // bodyJs：得到访问结果后执行的 JS，结果作为 body
        // 对应原项目 AnalyzeUrl.kt:548-551
        final bodyJsRule = bodyJs;
        if (bodyJsRule != null && bodyJsRule.isNotEmpty) {
          final newBody = evalJS(bodyJsRule, result: strResponse.body);
          return _copyStrResponse(strResponse, body: newBody?.toString() ?? '');
        }

        return strResponse;
      }
    });
  }

  /// 发起一次 HTTP 请求（含 urlOption 的 retry 重试）
  ///
  /// 对齐上游 `OkHttpUtils.newCallResponse`：**非 2xx 且非 3xx** 即重试
  /// （含传输失败 code==0 与 4xx/5xx），重试次数用尽才返回最后一次响应。
  Future<StrResponse> _executeHttpRequest(
    HttpHelper client,
    int? effectiveCallTimeout,
  ) async {
    final configuredRetry = retry > 0 ? retry : 0;
    var attempt = 0;
    var res = await _requestOnce(client, effectiveCallTimeout);
    while (true) {
      final successful = res.code >= 200 && res.code < 400;
      if (successful) return res;

      // 瞬时失败（连接被重置、风控/限流返回空响应）额外给一次机会：
      // 否则「首次进发现页报访问网站失败、再点一次就好」会一直存在
      // （Cloudflare 冷启动、TLS 首连被打断都属于这一类）。
      final transient = _isTransientFailure(res);
      final allowed = configuredRetry + (transient ? 1 : 0);
      if (attempt >= allowed) return res;

      attempt++;
      LogUtils.d(
        '请求失败，第 $attempt/$allowed 次重试: $url '
        '(code=${res.code} ${res.message})',
        tag: 'AnalyzeUrl',
      );
      if (transient) {
        // 给服务端/风控一个喘息的间隔，立刻重发通常还是同样的结果
        await Future<void>.delayed(const Duration(milliseconds: 600));
      }
      res = await _requestOnce(client, effectiveCallTimeout);
    }
  }

  /// 是否属于「重试一次大概率就好」的失败
  ///
  /// - `code == 0`：传输层失败（连接重置、TLS 握手被打断、超时）
  /// - 403/429/503 且正文为空：风控/限流常见的空响应
  ///
  /// 有正文的 4xx（如 404 页面）不重试，避免无意义地打两次。
  static bool _isTransientFailure(StrResponse res) {
    if (res.code == 0) return true;
    final emptyBody = res.body == null || res.body!.isEmpty;
    if (emptyBody && (res.code == 403 || res.code == 429 || res.code == 503)) {
      return true;
    }
    return false;
  }

  /// 按 method 发起单次 HTTP 请求
  Future<StrResponse> _requestOnce(
    HttpHelper client,
    int? effectiveCallTimeout,
  ) async {
    // 单栈路径：与 java.ajax 同栈（同一个 Rust 库、同一份 rustls 配置）。
    // 部分站点把防爬 token 绑在铸造它的 TLS 指纹上，两个栈会被判无效
    // （详见 docs/http-single-stack.md）。开关关掉则退回 Dio。
    if (HttpStackConfig.rulesUseRust) {
      return _requestOnceRust();
    }

    final hasHeaders = headerMap.isNotEmpty;
    final redirect = followRedirects ?? true;

    if (method == 'HEAD') {
      return client.head(
        url,
        headers: hasHeaders ? headerMap : null,
        timeout: readTimeout,
        callTimeout: effectiveCallTimeout,
        followRedirects: redirect,
        proxy: proxy,
      );
    } else if (method == 'POST') {
      return client.post(
        urlNoQuery,
        headers: hasHeaders ? headerMap : null,
        data: encodedForm ?? body,
        timeout: readTimeout,
        callTimeout: effectiveCallTimeout,
        followRedirects: redirect,
        proxy: proxy, // HttpHelper 自动处理代理
      );
    } else if (method == 'PUT') {
      return client.put(
        urlNoQuery,
        headers: hasHeaders ? headerMap : null,
        data: encodedForm ?? body,
        timeout: readTimeout,
        callTimeout: effectiveCallTimeout,
      );
    } else if (method == 'DELETE') {
      return client.delete(
        urlNoQuery,
        headers: hasHeaders ? headerMap : null,
        data: encodedForm ?? body,
        timeout: readTimeout,
        callTimeout: effectiveCallTimeout,
      );
    }
    // GET 及其他方法
    //
    // 必须传**完整 URL**（url == "$urlNoQuery?$encodedQuery"），
    // 不能拆成 urlNoQuery + queryParameters：
    // 原项目是 `httpBuilder.encodedQuery(encodedQuery)`（OkHttp 原样写入
    // 查询串，不做键值切分）。此前这里用 _parseQuery 把查询串解析成
    // Map 再交给 Dio 重新序列化，于是查询串里的 `&` 被当作参数分隔符、
    // `=` 被当作键值分隔符 —— 对「URL 本身承载数据」的源（如小宝库，
    // 分类 URL 是一整串 ★/【】/《》/◎ 分隔且内含 & 与 ? 的长串），
    // 原结构会被彻底打散，请求到的地址与源里写的完全不同，
    // 服务端返回空内容，表现为该分类加载失败。
    return client.get(
      url,
      headers: hasHeaders ? headerMap : null,
      timeout: readTimeout,
      callTimeout: effectiveCallTimeout,
      followRedirects: redirect,
      proxy: proxy, // HttpHelper 自动处理代理
    );
  }

  /// 单栈路径：请求交给 Rust（在专用 isolate 里阻塞，不卡 UI）
  Future<StrResponse> _requestOnceRust() async {
    final sw = Stopwatch()..start();
    final bodyText = encodedForm ?? body;
    final r = await SyncHttpWorker.instance.request(
      SyncHttpRequest(
        url: url,
        method: method,
        headers: headerMap.isEmpty ? null : Map<String, String>.of(headerMap),
        body: (bodyText == null || bodyText.isEmpty)
            ? null
            : utf8.encode(bodyText),
        // 上游 readTimeout 语义是「读超时」，Rust 侧是整体超时；
        // 这里取 readTimeout，未设置时交给原生默认（30s）
        timeout: readTimeout == null
            ? null
            : Duration(milliseconds: readTimeout!),
        followRedirects: followRedirects ?? true,
        proxy: proxy,
        dnsIp: dnsIp,
      ),
    );
    final elapsed = sw.elapsedMilliseconds;

    if (r == null) {
      return StrResponse(
        url: url,
        body: null,
        code: 0,
        message: SyncHttpWorker.instance.lastError ?? '请求失败',
        callTime: elapsed,
      );
    }

    // CookieJar：Set-Cookie 落库（跨进程持久化）。
    // 内存 jar 由 Rust 侧维护，且与 java.ajax 共用同一份。
    if (enabledCookieJar) _persistRustCookies(r);

    return StrResponse.fromRust(r, callTime: elapsed, url: r.finalUrl);
  }

  /// 把 Rust 响应的 `Set-Cookie` 写进 CookieStore 的持久化缓存
  ///
  /// 与 `createHttpCookieInterceptor._saveResponseCookies` 保持同一种存储形态
  /// （`${domain}_cookieJar` 存 `k=v; k2=v2`），这样 `_saveCookie()` 不用改。
  void _persistRustCookies(SyncHttpResponse r) {
    final setCookies = <String>[];
    for (final line in r.rawHeaders.split('\n')) {
      final idx = line.indexOf(':');
      if (idx <= 0) continue;
      if (line.substring(0, idx).trim().toLowerCase() != 'set-cookie') continue;
      setCookies.add(line.substring(idx + 1).trim());
    }
    if (setCookies.isEmpty) return;

    final buffer = StringBuffer();
    for (var i = 0; i < setCookies.length; i++) {
      if (i > 0) buffer.write(';');
      final nameValue = setCookies[i].split(';').first.trim();
      if (nameValue.contains('=')) buffer.write(nameValue);
    }
    final cookieStr = buffer.toString();
    if (cookieStr.isNotEmpty) {
      globalCacheManager.putMemory('${domain}_cookieJar', cookieStr);
    }
  }

  /// 复制一个响应并替换正文（保留原始响应头/状态码/耗时）
  static StrResponse _copyStrResponse(StrResponse source, {String? body}) {
    return StrResponse(
      dioResponse: source.dioResponse,
      httpResponse: source.httpResponse,
      body: body,
      url: source.url,
      code: source.code,
      message: source.message,
      callTime: source.callTime,
    );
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
    throw UnsupportedError(AppI18n.t('dart_no_sync_request'));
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
    // URL 含 JS 时先用异步链路求值（解锁 @js:/{{}} 里的 java.ajax）
    await _ensureUrlAsyncEvaluated();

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
        callTimer = Timer(Duration(milliseconds: effectiveCallTimeout), () {
          if (!cancelToken!.isCancelled) {
            cancelToken.cancel('callTimeout: ${effectiveCallTimeout}ms');
          }
        });
      }

      try {
        // 对齐上游 AnalyzeUrl.kt:594-619：
        // - POST 家族带 body；HEAD 用 head；其余用 get（完整 url 含 query）
        // - followRedirects 走 urlOption
        // - retry：整调用重试
        final isBodyMethod =
            method == 'POST' ||
            method == 'PUT' ||
            method == 'DELETE' ||
            method == 'PATCH';
        final options = Options(
          method: method,
          headers: headerMap.isEmpty ? null : headerMap,
          followRedirects: followRedirects ?? true,
          receiveTimeout: readTimeout != null
              ? Duration(milliseconds: readTimeout!)
              : null,
        );

        Response response;
        var attemptsLeft = retry < 0 ? 0 : retry;
        while (true) {
          try {
            response = await dio.request(
              isBodyMethod ? urlNoQuery : url,
              data: isBodyMethod ? (encodedForm ?? body) : null,
              cancelToken: cancelToken,
              options: options,
            );
            break;
          } on DioException {
            if (attemptsLeft <= 0) rethrow;
            attemptsLeft--;
          }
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
        throw Exception(AppI18n.t('body_config_invalid'));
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
    // URL 含 JS 时先用异步链路求值（解锁 @js:/{{}} 里的 java.ajax）
    await _ensureUrlAsyncEvaluated();

    // 检查是否是 data URI
    final dataUriBytes = _getByteArrayIfDataUri();
    if (dataUriBytes != null) {
      return dataUriBytes;
    }

    // 并发控制（对应原项目 Line 557: concurrentRateLimiter.withLimit）
    return await concurrentRateLimiter.withLimit(() async {
      // 设置 Cookie
      _setCookie();

      // 单栈路径：二进制请求同样走 Rust（与 java.ajax 同栈）
      if (HttpStackConfig.rulesUseRust) {
        final isBodyMethod =
            method == 'POST' ||
            method == 'PUT' ||
            method == 'DELETE' ||
            method == 'PATCH';
        final bodyText = encodedForm ?? body;
        final r = await SyncHttpWorker.instance.request(
          SyncHttpRequest(
            url: isBodyMethod ? urlNoQuery : url,
            method: method,
            headers:
                headerMap.isEmpty ? null : Map<String, String>.of(headerMap),
            body: (isBodyMethod && bodyText != null && bodyText.isNotEmpty)
                ? utf8.encode(bodyText)
                : null,
            timeout: readTimeout == null
                ? null
                : Duration(milliseconds: readTimeout!),
            followRedirects: followRedirects ?? true,
            proxy: proxy,
            dnsIp: dnsIp,
          ),
        );
        if (r == null) {
          throw Exception(
            SyncHttpWorker.instance.lastError ??
                AppI18n.t('cannot_parse_response_to_bytes'),
          );
        }
        if (enabledCookieJar) _persistRustCookies(r);
        return r.bodyBytes;
      }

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
        callTimer = Timer(Duration(milliseconds: effectiveCallTimeout), () {
          if (!cancelToken!.isCancelled) {
            cancelToken.cancel('callTimeout: ${effectiveCallTimeout}ms');
          }
        });
      }

      try {
        // 对齐上游 `getByteArrayAwait()` → `getResponseAwait()`：
        // 二进制分支同样要尊重 method（此前恒 GET，`type` + POST 的源取不到数据）
        final isBodyMethod =
            method == 'POST' ||
            method == 'PUT' ||
            method == 'DELETE' ||
            method == 'PATCH';
        final response = await dio.request<List<int>>(
          isBodyMethod ? urlNoQuery : url,
          data: isBodyMethod ? (encodedForm ?? body) : null,
          cancelToken: cancelToken,
          options: Options(
            method: method,
            headers: headerMap.isEmpty ? null : headerMap,
            responseType: ResponseType.bytes,
            followRedirects: followRedirects ?? true,
            receiveTimeout: readTimeout != null
                ? Duration(milliseconds: readTimeout!)
                : null,
          ),
        );

        if (response.data != null) {
          return response.data!;
        } else {
          throw Exception(AppI18n.t('cannot_parse_response_to_bytes'));
        }
      } finally {
        callTimer?.cancel();
      }
    });
  }

  /// 流式下载到文件（对应上游 AnalyzeUrl.getInputStream 的长音频场景）
  ///
  /// 与 [getByteArrayAwait] 同样复用 headerMap / Cookie / 代理 / JS 求值，
  /// 但用 Dio `ResponseType.stream` 边收边写，避免把整段音频读进内存。
  /// 返回写入字节数；[onProgress] 在收到 Content-Length 时按字节回调。
  Future<int> downloadToFile(
    String targetPath, {
    void Function(int received, int? total)? onProgress,
  }) async {
    await _ensureUrlAsyncEvaluated();
    final dataUri = _getByteArrayIfDataUri();
    if (dataUri != null) {
      await File(targetPath).writeAsBytes(dataUri, flush: true);
      return dataUri.length;
    }

    // Rust 单栈（TLS 指纹与 java.ajax 一致）是同步 FFI，无法流式；
    // 保持它与 getByteArrayAwait 同栈，避免防爬站点拿到不同指纹回壳页。
    if (HttpStackConfig.rulesUseRust) {
      final bytes = await getByteArrayAwait();
      await File(targetPath).writeAsBytes(bytes, flush: true);
      onProgress?.call(bytes.length, bytes.length);
      return bytes.length;
    }

    return await concurrentRateLimiter.withLimit(() async {
      _setCookie();
      final dio = proxy != null && proxy!.isNotEmpty
          ? HttpHelper().getProxyDio(proxy)
          : HttpHelper().dio;
      final effectiveCallTimeout = _getEffectiveCallTimeout();
      CancelToken? cancelToken;
      Timer? callTimer;
      if (effectiveCallTimeout != null) {
        cancelToken = CancelToken();
        callTimer = Timer(Duration(milliseconds: effectiveCallTimeout), () {
          if (!cancelToken!.isCancelled) {
            cancelToken.cancel('callTimeout: ${effectiveCallTimeout}ms');
          }
        });
      }
      try {
        final isBodyMethod =
            method == 'POST' ||
            method == 'PUT' ||
            method == 'DELETE' ||
            method == 'PATCH';
        final response = await dio.request(
          isBodyMethod ? urlNoQuery : url,
          data: isBodyMethod ? (encodedForm ?? body) : null,
          cancelToken: cancelToken,
          options: Options(
            method: method,
            headers: headerMap.isEmpty ? null : headerMap,
            responseType: ResponseType.stream,
            followRedirects: followRedirects ?? true,
            receiveTimeout: readTimeout != null
                ? Duration(milliseconds: readTimeout!)
                : null,
          ),
        );

        final stream = response.data?.stream as Stream<List<int>>?;
        if (stream == null) throw StateError('下载响应无数据流');
        final totalHeader = response.headers.value('content-length');
        final total = totalHeader == null ? null : int.tryParse(totalHeader);
        final out = File(targetPath);
        final sink = out.openWrite();
        var received = 0;
        try {
          await for (final chunk in stream) {
            sink.add(chunk);
            received += chunk.length;
            onProgress?.call(received, total);
          }
        } finally {
          await sink.close();
        }
        if (received <= 0) throw StateError('空音频响应');
        if (total != null && received != total) {
          throw StateError('音频下载不完整: $received/$total');
        }
        return received;
      } finally {
        callTimer?.cancel();
      }
    });
  }

  /// 流式 HTTP 响应（供本地缓存代理透传 Range 请求）
  ///
  /// 与 [downloadToFile] 复用同一套 headerMap/Cookie/代理/JS 求值，
  /// 但不写文件、直接返回 Dio Response（statusCode/headers/data.stream）。
  /// `validateStatus` 放宽到 <500，让 206/416 原样透传给播放器。
  /// 剥掉 Accept-Encoding 避免拦截器解压后 Content-Length 与 Range 不一致。
  Future<Response> getStreamResponseAwait() async {
    await _ensureUrlAsyncEvaluated();
    final dio = proxy != null && proxy!.isNotEmpty
        ? HttpHelper().getProxyDio(proxy)
        : HttpHelper().dio;
    final effectiveCallTimeout = _getEffectiveCallTimeout();
    CancelToken? cancelToken;
    Timer? callTimer;
    if (effectiveCallTimeout != null) {
      cancelToken = CancelToken();
      callTimer = Timer(Duration(milliseconds: effectiveCallTimeout), () {
        if (!cancelToken!.isCancelled) {
          cancelToken.cancel('callTimeout: ${effectiveCallTimeout}ms');
        }
      });
    }
    try {
      final headers = Map<String, dynamic>.from(headerMap);
      headers.remove('Accept-Encoding');
      headers.remove('accept-encoding');
      final isBodyMethod =
          method == 'POST' ||
          method == 'PUT' ||
          method == 'DELETE' ||
          method == 'PATCH';
      return await dio.request(
        isBodyMethod ? urlNoQuery : url,
        data: isBodyMethod ? (encodedForm ?? body) : null,
        cancelToken: cancelToken,
        options: Options(
          method: method,
          headers: headers.isEmpty ? null : headers,
          responseType: ResponseType.stream,
          followRedirects: followRedirects ?? true,
          validateStatus: (status) => status != null && status < 500,
          receiveTimeout: readTimeout != null
              ? Duration(milliseconds: readTimeout!)
              : null,
        ),
      );
    } finally {
      callTimer?.cancel();
    }
  }

  /// 检查是否是 data URI 并返回字节数组（对应原项目 Line 539: getByteArrayIfDataUri）
  ///
  /// 对齐上游：先判 `urlNoQuery.startsWith("data:")`，正则带 ^ 锚定。
  /// 否则普通 URL 里出现 `data:…;base64,` 子串会被误判成 data URI。
  List<int>? _getByteArrayIfDataUri() {
    if (!urlNoQuery.startsWith('data:')) return null;
    final match = dataUriRegex.firstMatch(urlNoQuery);
    if (match == null) return null;

    try {
      final base64Str = match.group(2) ?? '';
      final bytes = const Base64Decoder().convert(base64Str);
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
  ///
  /// 对齐原项目 AnalyzeUrl.kt Line 218: 直接调用 NetworkUtils.getAbsoluteURL
  /// URL 解析本身走 JavaUrl（java.net.URL 的移植），与 Dart Uri 语义不同，
  /// 见 lib/utils/java_url.dart 的说明。
  String _getAbsoluteUrl(String base, String relative) {
    return NetworkUtils.getAbsoluteURL(base, relative);
  }

  /// 获取基础 URL（协议 + 域名 + **端口**）
  ///
  /// 对齐上游 AnalyzeUrl.kt:254-256 的 `NetworkUtils.getBaseUrl`：
  /// 用 Uri 拼 scheme://host 会丢端口，后续相对链接全部拼到默认端口；
  /// data:/自定义 scheme 还会把 baseUrl 污染成 data://。
  String? _getBaseUrl(String url) {
    return NetworkUtils.getBaseUrl(url);
  }

  /// put 变量
  String put(String key, String value) {
    if (key == 'bookName' || key == 'title') {
      LogUtils.w('变量 $key 在特定情况下会被覆盖，建议使用其他键名', tag: 'AnalyzeUrl');
    }

    // 对齐上游 AnalyzeUrl.kt:430-431：只写**第一个**非空对象
    // （chapter ?: ruleData ?: source）。两个都写会把章节变量
    // 同时污染到 book.variableMap 并随书籍持久化。
    if (chapter != null) {
      chapter!.putVariable(key, value);
    } else if (ruleData != null) {
      ruleData!.putVariable(key, value);
    } else if (source is BaseSource) {
      (source as BaseSource).put(key, value);
    }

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

    // 从书源/订阅源的持久化变量获取（对应上游 `source?.get(key)`）
    if (source is BaseSource) {
      final sourceValue = (source as BaseSource).get(key);
      if (sourceValue.isNotEmpty) return sourceValue;
    }

    return '';
  }

  /// 执行 JS（对应原项目 AnalyzeUrl.evalJS）
  ///
  /// [jsStr] JS 代码字符串
  /// [result] 要注入到 JS 上下文中的 result 变量（通常是 StrResponse）
  ///
  /// 对齐原项目 AnalyzeUrl.kt:395-424：bindings 由 AnalyzeUrl 逐项构建
  /// （java/baseUrl/cookie/cache/page/key/speakText/speakSpeed/book/source/result），
  /// 脚本在该作用域内求值，`result` 就是传进来的响应对象。
  ///
  /// 注意：**不能**把整张 bindings 当 result 传——那样 JS 里的 `result`
  /// 会是一段 JSON 字符串，loginCheckJs 里的 result.body/result.code
  /// 全是 undefined，脚本静默失效（书源会继续拿 401/403 页面跑规则）。
  ///
  /// 返回: JS 执行结果
  dynamic evalJS(String jsStr, {dynamic result}) {
    try {
      final analyzeRule = _createAnalyzeRuleForJs();
      // 执行 JS
      return _toLoginCheckResult(
        analyzeRule.evalJS(
          jsStr,
          result: result,
          extraBindings: _jsExtraBindings(),
          normalizeResponseResult: true,
        ),
      );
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
  /// [result] 要注入到 JS 上下文中的 result 变量（通常是 StrResponse）
  ///
  /// 返回: JS 执行结果的 Future
  Future<dynamic> evalJSAsync(String jsStr, {dynamic result}) async {
    try {
      // jsLib 的远程地址由 AnalyzeRule.evalJSAsync 内部先下载缓存
      final analyzeRule = _createAnalyzeRuleForJs();
      try {
        // 异步执行 JS
        return _toLoginCheckResult(
          await analyzeRule.evalJSAsync(
            jsStr,
            result: result,
            extraBindings: _jsExtraBindings(),
            normalizeResponseResult: true,
          ),
        );
      } finally {
        analyzeRule.dispose();
      }
    } catch (e) {
      LogUtils.e('AnalyzeUrl.evalJSAsync 执行错误', tag: 'AnalyzeUrl', error: e);
      return null;
    }
  }

  /// 创建用于求值脚本的 AnalyzeRule（绑定当前 ruleData/source/chapter）
  AnalyzeRule _createAnalyzeRuleForJs() {
    final analyzeRule = AnalyzeRule(ruleData: ruleData, source: source);
    if (baseUrl.isNotEmpty) {
      analyzeRule.setBaseUrl(baseUrl);
    }
    if (chapter is BookChapter) {
      analyzeRule.setChapter(chapter as BookChapter);
    }
    return analyzeRule;
  }

  /// AnalyzeUrl 专用 bindings（对应原项目 buildScriptBindings 中本实例的部分）
  ///
  /// java/cookie/cache/source/book/result 由 _buildBindingsScript 统一注入，
  /// 这里只补它拿不到的量。
  Map<String, dynamic> _jsExtraBindings() {
    // getUserAgent() 会读 AppConfig.instance，早期路径上它可能尚未初始化而
    // 抛错。它只是 java.getUserAgent() 的数据源，失败回退空串即可——
    // 让异常冒出去会中断整个 bindings 构建，进而导致 java.ajax 退化为
    // 同步路径（返回 Promise）。
    String userAgent = '';
    try {
      userAgent = getUserAgent();
    } catch (_) {
      userAgent = '';
    }
    final bindings = <String, dynamic>{
      'baseUrl': baseUrl,
      'page': page,
      'key': key,
      'speakText': speakText,
      'speakSpeed': speakSpeed,
      // 上游 `java` 即 AnalyzeUrl 实例，规则里直接读 java.ruleUrl /
      // java.url / java.type、调 java.getUserAgent()。本端把这些状态以
      // 宿主变量注入，由 kJavaObjectScript 的 getter 转发。
      // headerMap 是自定义 TreeMap，直接序列化会产出非法 JS 字面量，
      // 故不注入（上游书源里用它只有个位数）。
      '__legadoRuleUrl': ruleUrl,
      '__legadoUrl': url,
      '__legadoType': type,
      '__legadoUserAgent': userAgent,
      '__legadoHeaderMapJson': _encodeHeaderMapJson(),
    };
    // 对应上游 buildScriptBindings：
    // `extraParams.forEach { bindings[name] = if (name == "page") toIntOrNull() ?: value else value }`
    final extra = extraParams;
    if (extra != null) {
      for (final entry in extra.entries) {
        final value = entry.value;
        bindings[entry.key] = entry.key == 'page'
            ? int.tryParse(value.trim()) ?? value
            : value;
      }
    }
    return bindings;
  }

  /// 把 JS 返回值还原成 StrResponse
  ///
  /// 对齐原项目 `analyzeUrl.evalJS(checkJs, it) as StrResponse`：
  /// Rhino 里脚本 `return result` 拿回的就是同一个 StrResponse 对象，
  /// 而 QuickJS 只能拿到字符串/Map，调用方（web_book/rss）的
  /// `checked is StrResponse` 便永远不成立——登录后返回的新响应会被丢弃。
  dynamic _toLoginCheckResult(dynamic jsResult) {
    if (jsResult == null || jsResult is StrResponse) return jsResult;

    dynamic decoded = jsResult;
    if (decoded is String) {
      final text = decoded.trim();
      // 普通字符串结果（如 URL 重写）直接返回
      if (!text.startsWith('{')) return jsResult;
      decoded = JsonExtensions.parseJson(text);
    }
    if (decoded is! Map) return jsResult;

    // 必须是「响应对象」：同时带 body 与数字 code。
    // 只看其中一个会把 java.ajax 返回的普通 JSON 正文
    // （如 {"code":0,"data":...}）误判成响应，反而丢正文。
    if (!decoded.containsKey('body') || !decoded.containsKey('code')) {
      return jsResult;
    }
    final code = int.tryParse(decoded['code']?.toString() ?? '');
    if (code == null) return jsResult;

    return StrResponse(
      body: decoded['body']?.toString(),
      url: decoded['url']?.toString() ?? url,
      code: code,
      message: decoded['message']?.toString() ?? '',
      callTime: int.tryParse(decoded['callTime']?.toString() ?? '') ?? 0,
    );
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

  /// 自定义 DNS 解析（上游 dnsIp，别名 resolveIp）
  String? dnsIp;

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
    this.dnsIp,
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
      dnsIp: (json['dnsIp'] ?? json['resolveIp']) as String?,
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
