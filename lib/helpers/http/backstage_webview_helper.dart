/// BackstageWebView 辅助工具 - 对齐上游纯后台 WebView
///
/// webview_all 1.5 支持 `OffscreenWebViewSession`：控制器不需要挂进 Widget
/// 树。这里优先走离屏会话；仅当平台不支持时回退到旧的 Offstage + Overlay。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:webview_all/webview_all.dart';

import '../../helpers/webview/webview_utils.dart' as wv;
import 'backstage_webview.dart';
import 'http_helper.dart';
import 'str_response.dart';

/// BackstageWebView 辅助工具
class BackstageWebViewHelper {
  /// 执行 WebView 请求并返回结果
  static Future<StrResponse> execute({
    required BuildContext context,
    String? url,
    String? html,
    String? encode,
    String? tag,
    String? javaScript,
    String? sourceRegex,
    String? overrideUrlRegex,
    Map<String, String>? headerMap,
    int delayTime = 0,
    bool cacheFirst = false,
    void Function(WebViewController controller)? onControllerReady,
  }) async {
    // 先在同步位置拿到 Overlay，避免异步创建离屏会话后跨 async gap 使用 context
    final overlay = Overlay.of(context, rootOverlay: true);
    final webView = BackstageWebView(
      url: url,
      html: html,
      encode: encode,
      tag: tag,
      javaScript: javaScript,
      sourceRegex: sourceRegex,
      overrideUrlRegex: overrideUrlRegex,
      headerMap: headerMap,
      delayTime: delayTime,
      cacheFirst: cacheFirst,
      onControllerReady: onControllerReady,
    );

    // 优先走离屏会话：不再把隐藏 WebView 挂到 Overlay 上。
    try {
      final controller = await wv.createWebViewController(
        javaScriptEnabled: true,
        userAgent:
            headerMap?['User-Agent'] ?? HttpHelper.currentUserAgent,
      );
      final session = await OffscreenWebViewSession.fromController(controller);
      try {
        return await BackstageWebViewRunner(
          webView: webView,
          controller: controller,
          close: session.close,
        ).run();
      } finally {
        await session.close();
      }
    } on UnsupportedError {
      // 平台不支持离屏 WebView：回退到隐藏 Widget 方案
    }

    return _executeWithOverlay(overlay: overlay, webView: webView);
  }

  static Future<StrResponse> _executeWithOverlay({
    required OverlayState overlay,
    required BackstageWebView webView,
  }) async {
    final completer = Completer<StrResponse>();
    OverlayEntry? overlayEntry;
    var isCompleted = false;

    final widget = Offstage(
      child: webView.buildWidget(
        onSuccess: (response) {
          if (!isCompleted) {
            isCompleted = true;
            completer.complete(response);
            overlayEntry?.remove();
          }
        },
        onError: (error) {
          if (!isCompleted) {
            isCompleted = true;
            completer.completeError(error);
            overlayEntry?.remove();
          }
        },
      ),
    );

    overlayEntry = OverlayEntry(builder: (context) => widget);
    try {
      overlay.insert(overlayEntry);
    } catch (e) {
      if (!isCompleted) {
        isCompleted = true;
        completer.completeError(Exception('无法创建 WebView: $e'));
      }
    }

    try {
      return await completer.future.timeout(
        const Duration(seconds: 60),
        onTimeout: () => throw TimeoutException('WebView 请求超时（60秒）'),
      );
    } finally {
      if (!isCompleted) isCompleted = true;
      try {
        overlayEntry.remove();
      } catch (_) {
        // Overlay 可能已被框架移除，忽略
      }
    }
  }

  /// 执行 WebView 请求（Flutter 优化版本，仅 URL）
  static Future<StrResponse> executeUrl({
    required BuildContext context,
    required String url,
    String? javaScript,
    Map<String, String>? headerMap,
  }) {
    return execute(
      context: context,
      url: url,
      javaScript: javaScript,
      headerMap: headerMap,
    );
  }

  /// 执行 WebView 请求（HTML 内容）
  static Future<StrResponse> executeHtml({
    required BuildContext context,
    required String html,
    String? javaScript,
  }) {
    return execute(context: context, html: html, javaScript: javaScript);
  }

  /// 执行资源嗅探
  static Future<StrResponse> sniffResource({
    required BuildContext context,
    required String url,
    required String sourceRegex,
    Map<String, String>? headerMap,
  }) {
    return execute(
      context: context,
      url: url,
      sourceRegex: sourceRegex,
      headerMap: headerMap,
    );
  }

  /// 执行 URL 拦截
  static Future<StrResponse> interceptUrl({
    required BuildContext context,
    required String url,
    required String overrideUrlRegex,
    Map<String, String>? headerMap,
  }) {
    return execute(
      context: context,
      url: url,
      overrideUrlRegex: overrideUrlRegex,
      headerMap: headerMap,
    );
  }
}
