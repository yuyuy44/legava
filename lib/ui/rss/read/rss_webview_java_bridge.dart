/// 订阅源阅读页 WebView 内的 `java` 桥（对应上游 `addJavascriptInterface(this, "java")`）
///
/// 上游在 `ReadRssActivity.initJavascriptInterface()` 里把 `WebJsExtensions`
/// 以 `java` 的名字注入 WebView，页面内联脚本（源里的 `injectJs`、正文 HTML
/// 自带脚本）可直接调用 `java.put/get/open/showPhoto/getString...`。
///
/// webview_all 没有同步 JS 接口，只能走 `addJavaScriptChannel`（单向
/// `postMessage`）。因此这里做一个**请求/响应**桥：
/// - JS 侧 `call(name, args)` 生成 id，把 `{id, m, a}` 发到通道，返回 Promise；
/// - Dart 侧处理后用 `__legadoJavaResolve(id, result)` 回填并 resolve；
/// - 无返回值的方法（open/showPhoto/searchBook/addBook/setContent）语义一致；
/// - `put/get` 用 JS 侧缓存保持**同步**语义（put 同时写 Dart，get 读 JS 缓存）；
/// - `getString/getStringList/getElement/getElements` 返回 Promise
///   （调用方需 `await`；上游是同步返回，这是平台能力差异）。
library;

import 'dart:async';
import 'dart:convert';

import 'package:webview_all/webview_all.dart';

import '../../../data/entities/rss_article.dart';
import '../../../data/entities/rss_source.dart';
import '../../../models/analyze_rule/analyze_rule_tool.dart';
import '../../../models/analyze_rule/rss_js_actions.dart';
import '../../../constants/app_log.dart';
import '../../../utils/network_utils.dart';

/// 订阅源 WebView 的 `java` 桥
class RssWebViewJavaBridge {
  RssWebViewJavaBridge({
    required this.controller,
    required this.source,
    required this.article,
    required this.content,
    required this.onContentReplaced,
    String? baseUrl,
  }) : _baseUrl = baseUrl ?? '';

  final WebViewController controller;
  final RssSource? source;
  final RssArticle? article;

  /// 当前正文（`java.setContent` 会替换它，供 getString 系列求值）
  String content;
  String _baseUrl;
  String _redirectUrl = '';

  /// 内容被 `java.setContent` 替换后回调（由页面负责重新加载）
  final void Function(String html, String? baseUrl) onContentReplaced;

  /// JS → Dart 的通道名
  static const String channelName = 'LegadoJavaBridge';

  /// JS 侧 shim：定义 `window.java`
  ///
  /// 请求/响应协议：`{id, m: method, a: args}` → `__legadoJavaResolve(id, r)`
  static const String shimJs = r'''
(function() {
  var g = (typeof window !== 'undefined') ? window
      : (typeof globalThis !== 'undefined' ? globalThis : this);
  if (g.java && g.java.__legadoJava) return;
  var vars = {};
  var tag = __JAVA_TAG__;
  var source = __JAVA_SOURCE__;
  var seq = 0;
  var pending = {};
  g.__legadoJavaResolve = function(id, result) {
    var p = pending[id];
    if (!p) return;
    delete pending[id];
    try { p.resolve(result); } catch (e) {}
  };
  g.__legadoJavaReject = function(id, message) {
    var p = pending[id];
    if (!p) return;
    delete pending[id];
    try { p.reject(new Error(message)); } catch (e) {}
  };
  function call(name, args) {
    var id = 'r' + (++seq);
    var promise = new Promise(function(resolve, reject) {
      pending[id] = { resolve: resolve, reject: reject };
    });
    var sent = false;
    try {
      var ch = g.LegadoJavaBridge;
      if (ch && typeof ch.postMessage === 'function') {
        ch.postMessage(JSON.stringify({ id: id, m: name, a: args || [] }));
        sent = true;
      }
    } catch (e) {}
    if (!sent) {
      delete pending[id];
      // 通道尚未就绪时按空结果返回，避免页面脚本卡死
      return Promise.resolve(null);
    }
    return promise;
  }
  g.java = {
    __legadoJava: true,
    put: function(k, v) {
      k = String(k); v = String(v);
      vars[k] = v;
      call('put', [k, v]);
      return v;
    },
    get: function(k) {
      k = String(k);
      return vars[k] === undefined ? '' : vars[k];
    },
    searchBook: function(k) { call('searchBook', [String(k)]); },
    addBook: function(u) { call('addBook', [String(u)]); },
    showPhoto: function(s) { call('showPhoto', [String(s)]); },
    open: function(name, url, title, origin) {
      call('open', [String(name),
        url == null ? null : String(url),
        title == null ? null : String(title),
        origin == null ? null : String(origin)]);
    },
    setContent: function(c, b) {
      return call('setContent', [String(c), b == null ? null : String(b)]);
    },
    setBaseUrl: function(u) {
      return call('setBaseUrl', [u == null ? null : String(u)]);
    },
    setRedirectUrl: function(u) {
      return call('setRedirectUrl', [String(u)]);
    },
    getTag: function() { return tag; },
    getSource: function() { return source; },
    getString: function(rule) { return call('getString', [String(rule)]); },
    getStringList: function(rule) { return call('getStringList', [String(rule)]); },
    getElement: function(rule) { return call('getElement', [String(rule)]); },
    getElements: function(rule) { return call('getElements', [String(rule)]); }
  };
})();
''';

  /// 注册 Dart 侧通道
  Future<void> register() async {
    await controller.addJavaScriptChannel(
      channelName,
      onMessageReceived: (JavaScriptMessage message) {
        _onMessage(message.message);
      },
    );
  }

  /// 处理 JS 请求并回填结果
  void _onMessage(String raw) {
    String id;
    String method;
    List<dynamic> args;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      id = decoded['id']?.toString() ?? '';
      method = decoded['m']?.toString() ?? '';
      final rawArgs = decoded['a'];
      args = rawArgs is List ? rawArgs : const <dynamic>[];
    } catch (_) {
      return;
    }
    if (id.isEmpty || method.isEmpty) return;

    Object? result;
    try {
      result = _dispatch(method, args);
    } catch (e) {
      AppLog().put('RSS WebView java.$method 执行失败', error: e);
      _runJs(
        'window.__legadoJavaReject && '
        'window.__legadoJavaReject(${jsonEncode(id)}, ${jsonEncode('$e')});',
      );
      return;
    }

    _runJs(
      'window.__legadoJavaResolve && '
      'window.__legadoJavaResolve(${jsonEncode(id)}, ${jsonEncode(result)});',
    );
  }

  void _runJs(String script) {
    // 回填结果不阻塞调用链
    unawaited(controller.runJavaScript(script));
  }

  /// 方法分派（与上游 `RssJsExtensions` 同名）
  Object? _dispatch(String method, List<dynamic> args) {
    switch (method) {
      case 'put':
        if (args.length >= 2) {
          final key = args[0]?.toString() ?? '';
          final value = args[1]?.toString() ?? '';
          if (key.isNotEmpty) source?.put(key, value);
          return value;
        }
        return '';
      case 'get':
        return _getVariable(args);
      case 'searchBook':
        final key = _arg(args, 0);
        if (key.isNotEmpty) RssJsActions.instance?.searchBook(key);
        return null;
      case 'addBook':
        final url = _arg(args, 0);
        if (url.isNotEmpty) RssJsActions.instance?.addBook(url);
        return null;
      case 'showPhoto':
        final src = _arg(args, 0);
        if (src.isNotEmpty) {
          RssJsActions.instance?.showPhoto(
            src,
            sourceOrigin: source?.getKey(),
          );
        }
        return null;
      case 'open':
        final name = _arg(args, 0);
        if (name.isNotEmpty) {
          RssJsActions.instance?.openJava(
            name,
            url: _argOrNull(args, 1),
            title: _argOrNull(args, 2),
            origin: _argOrNull(args, 3),
            currentSourceKey: source?.sourceUrl,
            currentSourceType: 'rssSource',
          );
        }
        return null;
      case 'setContent':
        final newContent = _arg(args, 0);
        content = newContent;
        final baseUrl = _argOrNull(args, 1);
        if (baseUrl != null && baseUrl.isNotEmpty) _baseUrl = baseUrl;
        onContentReplaced(newContent, _baseUrl.isEmpty ? null : _baseUrl);
        return newContent.length;
      case 'setBaseUrl':
        _baseUrl = _argOrNull(args, 0) ?? '';
        return _baseUrl;
      case 'setRedirectUrl':
        _redirectUrl = _argOrNull(args, 0) ?? '';
        return _redirectUrl;
      case 'getString':
        return _runRule(args, (rule) => _rule().getString(rule));
      case 'getStringList':
        return _runRule(
          args,
          (rule) => _rule().getStringList(rule) ?? <String>[],
        );
      case 'getElement':
        // Element 无法跨进程传递，退化为 outerHtml 文本
        return _runRule(args, (rule) => _rule().getElement(rule).toString());
      case 'getElements':
        return _runRule(args, (rule) {
          final elements = _rule().getElements(rule);
          return elements.map((e) => e.toString()).toList();
        });
      default:
        return null;
    }
  }

  /// 执行规则（同步入口；页面侧拿到的是 Promise 解析后的结果）
  Object? _runRule(List<dynamic> args, Object? Function(String rule) run) {
    final rule = _arg(args, 0);
    if (rule.isEmpty) return '';
    return run(rule);
  }

  /// java.get(key)：读源变量（put 已写入 BaseSource 的持久化变量）
  String _getVariable(List<dynamic> args) {
    final key = _arg(args, 0);
    if (key.isEmpty) return '';
    return source?.get(key) ?? '';
  }

  String _arg(List<dynamic> args, int index) {
    if (index >= args.length) return '';
    return args[index]?.toString() ?? '';
  }

  String? _argOrNull(List<dynamic> args, int index) {
    if (index >= args.length) return null;
    final value = args[index];
    if (value == null) return null;
    final text = value.toString();
    return text.isEmpty ? null : text;
  }

  /// 注入 shim（需在页面加载完成后调用）
  Future<void> injectShim() async {
    try {
      await controller.runJavaScript(
        shimCode(
          tag: source?.sourceUrl,
          sourceJson: sourceJsonOf(source),
        ),
      );
    } catch (e) {
      AppLog().put('RSS WebView 注入 java 桥失败', error: e);
    }
  }

  /// 生成 shim 源码（替换 tag / source 占位符）
  static String shimCode({String? tag, String sourceJson = 'null'}) {
    final safeTag = (tag ?? '').replaceAll(r'\', r'\\').replaceAll("'", r"\'");
    return shimJs
        .replaceFirst('__JAVA_TAG__', "'$safeTag'")
        .replaceFirst('__JAVA_SOURCE__', sourceJson);
  }

  /// 把 shim（以及源的 preloadJs）内联进 HTML 的 `<head>`
  ///
  /// 对应上游 `clHtml` 里 `hasPreloadJs` 时插入 `JS_URL` 脚本：
  /// 页面自带脚本执行时 `java` 必须已经存在，因此不能只靠加载完成后再
  /// 注入，要在文档里先跑。
  static String injectIntoHtml(
    String html, {
    required String shim,
    String? preloadJs,
  }) {
    if (html.isEmpty) return html;
    final preload = (preloadJs == null || preloadJs.trim().isEmpty)
        ? ''
        : '<script>$preloadJs</script>';
    final scripts = '<script>$shim</script>$preload';

    final headIndex = html.indexOf('<head>');
    if (headIndex >= 0) {
      final insertAt = headIndex + '<head>'.length;
      return '${html.substring(0, insertAt)}$scripts${html.substring(insertAt)}';
    }
    final headUpper = html.indexOf('<HEAD>');
    if (headUpper >= 0) {
      final insertAt = headUpper + '<HEAD>'.length;
      return '${html.substring(0, insertAt)}$scripts${html.substring(insertAt)}';
    }
    return '$scripts$html';
  }

  /// 源对象（对应上游 `getSource()` 返回 BaseSource）
  ///
  /// 用 JS 对象字面量而不是 JSON：上游返回的是带 `getKey()/getTag()`
  /// 方法的实体，规则里会直接调这两个方法。
  static String sourceJsonOf(RssSource? s) {
    if (s == null) return 'null';
    final url = s.sourceUrl.replaceAll(r'\', r'\\').replaceAll("'", r"\'");
    final name = s.sourceName.replaceAll(r'\', r'\\').replaceAll("'", r"\'");
    return "{sourceUrl:'$url', sourceName:'$name', getKey:function(){return '$url';},"
        " getTag:function(){return '$name';}}";
  }

  AnalyzeRule _rule() {
    final rule = AnalyzeRule(ruleData: article, source: source);
    rule.setContent(content);
    final base = _baseUrl.isEmpty
        ? NetworkUtils.getAbsoluteURL(
            article?.origin ?? '',
            article?.link ?? '',
          )
        : _baseUrl;
    if (base.isNotEmpty) rule.setBaseUrl(base);
    if (_redirectUrl.isNotEmpty) rule.setRedirectUrl(_redirectUrl);
    return rule;
  }
}
