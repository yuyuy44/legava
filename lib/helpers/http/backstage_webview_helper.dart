/// BackstageWebView 辅助工具 - 解决 Flutter WebView 必须嵌入 Widget 树的限制
///
/// ⚠️ **重要说明**：
/// webview_all 的 WebView 必须由 WebViewWidget 承载才能工作。
/// 本工具类使用 Offstage + Overlay 方案，将 WebView 隐藏在 UI 树之外，
/// 但仍然保持渲染和 JS 执行能力。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:webview_all/webview_all.dart';

import 'backstage_webview.dart';
import 'str_response.dart';

/// BackstageWebView 辅助工具
///
/// 提供静态方法调用 BackstageWebView，自动管理 Overlay 生命周期
class BackstageWebViewHelper {
  /// 执行 WebView 请求并返回结果
  ///
  /// [context] BuildContext（用于获取 Overlay）
  /// [url] URL 地址
  /// [html] HTML 内容（可选）
  /// [encode] 编码格式（可选）
  /// [tag] 标签（用于保存 Cookie）
  /// [javaScript] JavaScript 代码
  /// [sourceRegex] 资源嗅探正则
  /// [overrideUrlRegex] URL 拦截正则
  /// [headerMap] 请求头
  /// [delayTime] 延迟时间（毫秒）
  ///
  /// 返回: Future< StrResponse >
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
    final completer = Completer<StrResponse>();
    OverlayEntry? overlayEntry;
    bool isCompleted = false;

    // 创建 BackstageWebView 实例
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

    // 创建隐藏的 Widget（使用 Offstage）
    final widget = Offstage(
      child: webView.buildWidget(
        onSuccess: (response) {
          // 成功回调
          if (!isCompleted) {
            isCompleted = true;
            completer.complete(response);
            // 移除 Overlay Entry
            overlayEntry?.remove();
          }
        },
        onError: (error) {
          // 错误回调
          if (!isCompleted) {
            isCompleted = true;
            completer.completeError(error);
            // 移除 Overlay Entry
            overlayEntry?.remove();
          }
        },
      ),
    );

    // 创建 Overlay Entry
    overlayEntry = OverlayEntry(builder: (context) => widget);

    try {
      // 插入到 Overlay（使用 rootOverlay 确保在最顶层）
      Overlay.of(context, rootOverlay: true).insert(overlayEntry);

      // 调试日志已移除：换源并行场景下产生大量控制台输出，导致 IDE 卡顿
    } catch (e) {
      // 如果插入失败，立即返回错误
      if (!isCompleted) {
        isCompleted = true;
        completer.completeError(Exception('无法创建 WebView: $e'));
      }
    }

    // 等待结果（对应原项目 withTimeout(60000L)）
    try {
      return await completer.future.timeout(
        const Duration(seconds: 60),
        onTimeout: () {
          throw TimeoutException('WebView 请求超时（60秒）');
        },
      );
    } finally {
      // 无论成功、失败还是超时都要摘掉 Overlay：
      // 此前超时分支只抛异常不移除，隐藏的 WebView 会一直挂在 Overlay 上，
      // 反复超时会持续累积（内存与 WebView 实例泄漏）。
      if (!isCompleted) isCompleted = true;
      try {
        // 此处 overlayEntry 一定已赋值（创建后紧接插入），移除失败也不必抛出
        overlayEntry.remove();
      } catch (_) {
        // Overlay 可能已被框架移除，忽略
      }
      overlayEntry = null;
    }
  }

  /// 执行 WebView 请求（Flutter 优化版本，仅 URL）
  ///
  /// [context] BuildContext
  /// [url] URL 地址
  /// [javaScript] JavaScript 代码（默认为获取页面 HTML）
  /// [headerMap] 请求头
  ///
  /// 返回: Future< StrResponse >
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
  ///
  /// [context] BuildContext
  /// [html] HTML 内容
  /// [javaScript] JavaScript 代码
  ///
  /// 返回: Future< StrResponse >
  static Future<StrResponse> executeHtml({
    required BuildContext context,
    required String html,
    String? javaScript,
  }) {
    return execute(context: context, html: html, javaScript: javaScript);
  }

  /// 执行资源嗅探
  ///
  /// [context] BuildContext
  /// [url] URL 地址
  /// [sourceRegex] 资源正则表达式
  /// [headerMap] 请求头
  ///
  /// 返回: Future< StrResponse >（body 为匹配的资源 URL）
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
  ///
  /// [context] BuildContext
  /// [url] URL 地址
  /// [overrideUrlRegex] 拦截正则表达式
  /// [headerMap] 请求头
  ///
  /// 返回: Future< StrResponse >（body 为拦截到的 URL）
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
