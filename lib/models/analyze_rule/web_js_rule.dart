/// `@webjs:` 规则的 WebView 执行通道
///
/// 对应上游 `AnalyzeRule.getWebJsResult`（AnalyzeRule.kt Line 182-199）与
/// `AppPattern.WebJS_PATTERN`（`@webjs:([\w\W]{5,})`）。
///
/// 上游在后台协程里用 `runBlocking` 拉起 `BackstageWebView`：
/// - 以 AnalyzeRule 的原始内容作为页面 HTML（`html = content.toString()`）
/// - 把规则链当前结果序列化后注入 `window.result`
/// - 注入 `cache` / `source` / `java` 三个别名（`getInjectionString`）
/// - 执行书源 JS，把 `evaluateJavascript` 的返回值当作 StrResponse.body
///
/// 本端 WebView 与 JS 求值同在主 isolate，**同步求值里阻塞等待 WebView 会自锁**
/// （见 helpers/sync_webview.dart 的说明），因此分两条路径：
/// - 异步路径（书源解析主链路 100% 走这里）：真实 WebView 渲染，结果等价；
/// - 同步路径：走 [SyncWebView] 的既有降级（返回页面源码/缓存）并写一条
///   JS 兼容提示，与 `java.webView` 同步通道的处理一致。
///
/// 全平台一致：android / ios(WKWebView) / windows 都有 webview_all 实现，
/// 注入脚本是纯 JS，不依赖任何平台接口。
library;

import 'dart:async';
import 'dart:convert';

import 'package:legava/helpers/webview/web_js_rpc_bridge.dart';
import 'package:legava/helpers/http/backstage_webview_helper.dart';
import 'package:legava/helpers/sync_webview.dart';
import 'package:legava/models/debug.dart';
import 'package:legava/utils/app_navigator_key.dart';

/// WebView 内 JS 桥的注入前缀
///
/// 上游用 `addJavascriptInterface` 注入随机命名的对象，再以
/// `try{var cache=...,source=...,java=...}catch(e){}` 暴露别名。
/// webview_all 没有同步 JS 接口，这里用纯 JS 变量实现同样的语义：
/// - `result` 是规则链上一步结果的 JSON **文本**（书源里 `JSON.parse(result)`）
/// - `cache` / `java` 提供最常用的 get/put 等同步方法
/// - `java.ajax` / `java.get` 用同步 XHR 实现，保持上游的同步返回语义
/// - `source` 是书源 JSON（可能为空对象）
///
/// 返回「注入前缀 + 书源 JS」整段脚本，与上游
/// `"$getInjectionString\n$mJavaScript"` 的拼接方式一致（不用 eval 包裹，
/// 否则会改变顶层 var 声明与 `return` 的作用域）。
String buildWebJsScript(
  String jsStr, {
  required Object? previousResult,
  String sourceJson = '{}',
  String tag = '',
}) {
  final resultJson = jsonEncode(previousResult);
  final prefix = '''
var g = (typeof window !== 'undefined') ? window : globalThis;
try { g.result = ${jsonEncode(resultJson)}; } catch (e) { g.result = ''; }
var __wjStore = Object.create(null);
var cache = {
  getFromMemory: function (k) {
    return Object.prototype.hasOwnProperty.call(__wjStore, k) ? __wjStore[k] : null;
  },
  putMemory: function (k, v) { __wjStore[k] = String(v); return __wjStore[k]; },
  deleteMemory: function (k) { delete __wjStore[k]; },
  get: function (k) { return cache.getFromMemory(k); },
  put: function (k, v) { return cache.putMemory(k, v); }
};
var source = $sourceJson;
var java = {
  put: function (k, v) { return cache.putMemory(k, v); },
  getSource: function () { return source; },
  getTag: function () { return ${jsonEncode(tag)}; },
  log: function (msg) {
    if (g.console && g.console.log) g.console.log(String(msg));
    return String(msg);
  },
  // 上游 JsExtensions.get(key) 与 WebJsExtensions.get(url, header) 是重载，
  // addJavascriptInterface 按实参个数分派，这里保持相同行为。
  get: function (arg1, arg2) {
    if (arguments.length < 2 || arg2 == null || arg2 === '') {
      return cache.getFromMemory(arg1) || '';
    }
    try {
      var x = new XMLHttpRequest();
      x.open('GET', String(arg1), false);
      var lines = String(arg2).split('\\n');
      for (var i = 0; i < lines.length; i++) {
        var p = lines[i].indexOf(':');
        if (p > 0) {
          x.setRequestHeader(lines[i].substring(0, p).trim(),
                             lines[i].substring(p + 1).trim());
        }
      }
      x.send(null);
      return x.responseText;
    } catch (e) { return null; }
  },
  ajax: function (url) {
    try {
      var x = new XMLHttpRequest();
      x.open('GET', String(url), false);
      x.send(null);
      return x.responseText;
    } catch (e) { return null; }
  }
};
''';
  return '$prefix\n${WebJsRpcBridge.shimJs}\n$jsStr';
}

/// 执行 `@webjs:` 规则并返回 JS 的结果字符串
///
/// [content] 是 AnalyzeRule 的原始内容（上游用它作为 WebView 页面 HTML），
/// [previousResult] 注入到 `window.result`，[baseUrl] 作为页面的 base URL。
Future<String> evalWebJsRule(
  String jsStr, {
  required Object? content,
  required Object? previousResult,
  String? baseUrl,
  String sourceJson = '{}',
  String tag = '',
  String sourceUrl = '',
  Map<String, String>? headerMap,
}) async {
  final html = content?.toString() ?? '';
  final script = buildWebJsScript(
    jsStr,
    previousResult: previousResult,
    sourceJson: sourceJson,
    tag: tag,
  );
  final context = appNavigatorKey.currentContext;
  if (context == null) {
    _noteFallback('无 WebView 上下文', sourceUrl);
    return SyncWebView.fetch(
      html: html,
      url: baseUrl,
      javaScript: script,
      cacheFirst: true,
      sourceUrl: sourceUrl,
    ) ??
        html;
  }

  try {
    final bridge = WebJsRpcBridge(
      content: html,
      previousResult: previousResult,
      baseUrl: baseUrl ?? '',
      sourceJson: sourceJson,
      tag: tag,
      // @webjs: 里的 java.open 无 origin 时需要当前源作为回退，
      // 否则 search/login 会退化成全局或报「未找到指定源」。
      sourceKey: sourceUrl.isEmpty ? null : sourceUrl,
      context: context,
    );
    final response = await BackstageWebViewHelper.execute(
      context: context,
      url: baseUrl,
      html: html,
      javaScript: script,
      headerMap: headerMap,
      tag: tag.isEmpty ? null : tag,
      cacheFirst: true,
      onControllerReady: (controller) {
        // 控制器在页面加载前就绪，JS Channel 必须在首屏脚本前注册
        unawaited(bridge.registerOn(controller));
      },
    );
    final body = response.body ?? '';
    if (body.isNotEmpty && !body.startsWith('Error:')) return body;
  } catch (_) {
    // WebView 不可用（无引擎 / 渲染失败）时回落到同步通道
  }
  _noteFallback('WebView 不可用，返回页面源码', sourceUrl);
  return SyncWebView.fetch(
    html: html,
    url: baseUrl,
    javaScript: script,
    cacheFirst: true,
    sourceUrl: sourceUrl,
  ) ??
      html;
}

/// 同步路径：拿不到 WebView 结果时的降级
///
/// 与 `java.webView` 的同步通道一致，返回页面源码本身，并在调试面板留一条
/// 可见提示，避免"规则静默失效"。书源解析主链路不走这里。
String evalWebJsRuleSync(
  String jsStr, {
  required Object? content,
  required Object? previousResult,
  String? baseUrl,
  String sourceUrl = '',
}) {
  final html = content?.toString() ?? '';
  final script = buildWebJsScript(jsStr, previousResult: previousResult);
  _noteFallback('同步求值通道不执行 WebView JS', sourceUrl);
  return SyncWebView.fetch(
    html: html,
    url: baseUrl,
    javaScript: script,
    cacheFirst: true,
    sourceUrl: sourceUrl,
  ) ??
      html;
}

void _noteFallback(String what, String sourceUrl) {
  Debug.log(
    sourceUrl: sourceUrl,
    msg: '≡JS兼容提示: @webjs: 规则$what，未执行 WebView 渲染',
    print: false,
  );
}

/// 把 WebView 返回的 body 按上游 GSON 语义解析
///
/// - `getString` 直接用字符串
/// - `getStringList`：`fromJsonArray<String>(it).getOrNull() ?: it`
/// - `getElement`：`fromJsonObject<Map<String, Any?>>(it).getOrNull()`
/// - `getElements`：`fromJsonArray<Map<String, Any?>>(it).getOrNull()`
dynamic parseWebJsResult(String body, {required WebJsResultKind kind}) {
  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    decoded = null;
  }
  switch (kind) {
    case WebJsResultKind.string:
      return body;
    case WebJsResultKind.stringList:
      if (decoded is List) {
        return decoded.map((e) => e?.toString() ?? '').toList();
      }
      return body;
    case WebJsResultKind.element:
      if (decoded is Map) return decoded;
      return null;
    case WebJsResultKind.elements:
      if (decoded is List) {
        return decoded.whereType<Map>().toList();
      }
      return null;
  }
}

enum WebJsResultKind { string, stringList, element, elements }
