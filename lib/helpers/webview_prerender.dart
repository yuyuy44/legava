/// `java.webView` 的求值前预渲染
///
/// 上游 `runBlocking` 让书源单次同步调用就拿到渲染后 HTML。本端 JS 求值与
/// WebView 同在主 isolate，同步阻塞会把渲染的事件循环冻住，因此改用
/// **两阶段**：
///   1. 求值前（此时脚本还没运行，主 isolate 事件循环可用）把脚本里出现
///      的 WebView 页面异步渲染好，结果写进 [SyncWebView] 缓存；
///   2. 同步求值脚本时 `java.webView` 直接命中缓存，返回渲染后 HTML。
///
/// 对书源而言仍是「一次调用拿到完整内容」，与上游语义等价；且不需要
/// worker isolate / 阻塞原语，纯 Dart，全平台行为一致。没有 WebView 引擎
/// 的平台预渲染会失败并静默跳过，回退到 HTTP 源码。
library;

import '../utils/app_navigator_key.dart';
import 'http/backstage_webview_helper.dart';
import 'sync_webview.dart';

class WebViewPrerender {
  /// 匹配 `xxx.webView(null, 'https://...', null)` 这类**字面量 URL** 调用。
  ///
  /// 只认字面量：动态拼出来的地址无法在求值前预知，仍走
  /// [SyncWebView.fetch] 的 HTTP 源码兜底。
  static final RegExp _literalCall = RegExp(
    r'''\bwebView\s*\(\s*(?:null|undefined|''|"")?\s*,\s*(['"])(https?://[^'"]+)\1''',
    caseSensitive: false,
  );

  /// 提取脚本里可以预渲染的 URL
  static Set<String> collectUrls(String script) {
    final urls = <String>{};
    for (final match in _literalCall.allMatches(script)) {
      final url = match.group(2);
      if (url != null && url.isNotEmpty) urls.add(url);
    }
    return urls;
  }

  /// 阻塞式渲染单个页面并返回 HTML（供 worker isolate 求值时转发调用）。
  ///
  /// 与 [run] 的区别：[run] 只能在求值**前**猜字面量 URL；本方法是在 JS
  /// 已经运行、URL 由脚本动态拼好之后，由 `syncWebView` 桥把真实 URL 转发
  /// 过来再渲染。主 isolate 此刻空闲（`WorkerJsEvaluator` 在 await），
  /// 所以这里的 `await` 不会造成自锁。
  static Future<String?> renderNow({
    String? html,
    String? url,
    String? javaScript,
    Map<String, String>? headerMap,
    String sourceUrl = '',
  }) async {
    if (html != null && html.isNotEmpty) return html;
    final target = url?.trim() ?? '';
    if (target.isEmpty) return null;

    // 已有渲染结果直接复用（对应上游 cacheFirst），不再弹一次 WebView。
    if (SyncWebView.hasRendered(target, javaScript) ||
        SyncWebView.hasRendered(target, null)) {
      return SyncWebView.fetch(
        html: html,
        url: target,
        javaScript: javaScript,
        cacheFirst: true,
        sourceUrl: sourceUrl,
      );
    }

    final context = appNavigatorKey.currentContext;
    if (context != null) {
      try {
        final response = await BackstageWebViewHelper.execute(
          context: context,
          url: target,
          javaScript: javaScript,
          headerMap: headerMap,
          tag: sourceUrl,
          // 上游 BackstageWebView 无 javaScript 时默认等 900ms 让页面
          // 自己的 JS 跑完，这里保持一致。
          delayTime: (javaScript == null || javaScript.isEmpty) ? 900 : 0,
          cacheFirst: true,
        );
        final body = response.body ?? '';
        if (body.isNotEmpty && !body.startsWith('Error:')) {
          SyncWebView.putRendered(target, javaScript, body);
          return body;
        }
      } catch (_) {
        // 没有 WebView 引擎 / 渲染失败：回落到 HTTP 源码
      }
    }
    return SyncWebView.fetch(
      html: html,
      url: target,
      javaScript: javaScript,
      cacheFirst: true,
      sourceUrl: sourceUrl,
    );
  }

  /// 在求值前渲染脚本会用到的页面
  ///
  /// 必须在 `engine.evaluate(script)` **之前** await。已经是渲染结果缓存的
  /// URL 直接跳过，避免每次求值都弹一次后台 WebView。
  static Future<void> run(
    String script, {
    String? javaScript,
    Map<String, String>? headerMap,
    String? tag,
  }) async {
    final urls = collectUrls(script);
    if (urls.isEmpty) return;
    final context = appNavigatorKey.currentContext;
    if (context == null) return;

    // 异常脚本可能列出大量地址；限制数量，避免发现页被预渲染拖死
    for (final url in urls.take(5)) {
      if (SyncWebView.hasRendered(url, javaScript) ||
          SyncWebView.hasRendered(url, null)) {
        continue;
      }
      try {
        final response = await BackstageWebViewHelper.execute(
          context: context,
          url: url,
          javaScript: javaScript,
          headerMap: headerMap,
          tag: tag,
          // 上游 BackstageWebView 在没有 javaScript 时默认等 900ms 让页面
          // 自己的 JS 跑完；这里对齐，否则 SPA 页面只能拿到空壳 HTML。
          delayTime: (javaScript == null || javaScript.isEmpty) ? 900 : 0,
          cacheFirst: true,
        );
        final body = response.body ?? '';
        if (body.isNotEmpty) {
          SyncWebView.putRendered(url, javaScript, body);
        }
      } catch (_) {
        // 没有 WebView 引擎 / 渲染失败：回退到 HTTP 源码，不阻断脚本
      }
    }
  }
}
