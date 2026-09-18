/// 章节 WebView 页面
///
/// 用于在应用内打开章节的原始网页
///
/// 对应原项目: io.legado.app.ui.browser.WebViewActivity
library;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/utils/network_utils.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';
import 'package:legava/helpers/webview_env.dart';

/// 章节 WebView 页面
class ChapterWebViewPage extends StatefulWidget {
  /// URL
  final String url;

  /// 标题
  final String? title;

  const ChapterWebViewPage({super.key, required this.url, this.title});

  @override
  State<ChapterWebViewPage> createState() => _ChapterWebViewPageState();
}

class _ChapterWebViewPageState extends State<ChapterWebViewPage> {
  InAppWebViewController? _controller;
  // 进度条改用 ValueNotifier 局部重建（对应原项目 ProgressBar 视图直接更新，
  // 避免 onProgressChanged 高频 setState 重建整个 Scaffold + InAppWebView）
  final ValueNotifier<double> _progressNotifier = ValueNotifier<double>(0);
  String _currentUrl = '';

  @override
  void initState() {
    super.initState();
    // 在加载 URL 前注入 Cookie（对应原项目 CookieManager.applyToWebView）
    _applyCookiesToWebView(widget.url);
  }

  @override
  void dispose() {
    _controller?.dispose();
    _progressNotifier.dispose();
    super.dispose();
  }

  /// 注入 Cookie 到 WebView（对应原项目 CookieManager.applyToWebView）
  Future<void> _applyCookiesToWebView(String url) async {
    try {
      final baseUrl = NetworkUtils.getBaseUrl(url);
      if (baseUrl == null) return;

      final cookieStr = cookieStore.getCookie(url);
      if (cookieStr == null || cookieStr.isEmpty) return;

      final cookieManager = CookieManager.instance();
      final cookies = cookieStr.split(';').where((s) => s.trim().isNotEmpty);
      for (final cookie in cookies) {
        final trimmed = cookie.trim();
        final eqIndex = trimmed.indexOf('=');
        if (eqIndex > 0) {
          final name = trimmed.substring(0, eqIndex).trim();
          final value = trimmed.substring(eqIndex + 1).trim();
          await cookieManager.setCookie(
            url: WebUri(baseUrl),
            name: name,
            value: value,
          );
        }
      }
    } catch (e) {
      AppLog().put('ChapterWebViewPage: 注入 Cookie 失败: $e');
    }
  }

  /// 返回上一页（仅回退 WebView 历史，不退出页面）
  ///
  /// 与「关闭」区分：关闭是完全退出页面，不回退历史。
  Future<void> _goBack() async {
    final controller = _controller;
    if (controller == null) return;
    if (await controller.canGoBack()) {
      await controller.goBack();
      return;
    }
    // 已无上一页可回退
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('no_prev_page'.getString(context))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? 'chapter_content'.getString(context)),
        actions: [
          // 返回上一页（功能增强：与「关闭」明确区分，仅回退 WebView 历史）
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'prev_page'.getString(context),
            onPressed: _goBack,
          ),
          // 关闭：完全退出页面（不回退历史，直接出栈）
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'close'.getString(context),
            onPressed: () => Navigator.of(context).pop(),
          ),
          // 刷新按钮
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _controller?.reload();
            },
          ),
          // 在浏览器中打开
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            onPressed: () async {
              if (_currentUrl.isEmpty) return;
              final uri = Uri.parse(_currentUrl);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              } else {
                debugPrint('ChapterWebViewPage - 无法打开URL: $_currentUrl');
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          InAppWebView(
            webViewEnvironment: WebViewEnv.instance,
            initialUrlRequest: URLRequest(url: WebUri(widget.url)),
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              useShouldOverrideUrlLoading: true,
              mediaPlaybackRequiresUserGesture: false,
              allowsInlineMediaPlayback: true,
              iframeAllow: "camera; microphone",
              iframeAllowFullscreen: true,
            ),
            onWebViewCreated: (controller) {
              _controller = controller;
            },
            onLoadStart: (controller, url) {
              // _currentUrl 仅在按钮 onPressed 中读取，无需 setState 重建
              _currentUrl = url?.toString() ?? '';
            },
            onLoadStop: (controller, url) async {
              _progressNotifier.value = 100;
              // 保存 Cookie（对应原项目 CookieStore.setCookie）
              try {
                if (url != null) {
                  final cookieManager = CookieManager.instance();
                  final cookies = await cookieManager.getCookies(url: url);
                  if (cookies.isNotEmpty) {
                    final cookieStr = cookies
                        .map((c) => '${c.name}=${c.value}')
                        .join('; ');
                    cookieStore.setCookie(url.toString(), cookieStr);
                  }
                }
              } catch (e) {
                AppLog().put('ChapterWebViewPage: 保存 Cookie 失败: $e');
              }
            },
            onProgressChanged: (controller, progress) {
              _progressNotifier.value = progress / 100;
            },
            onReceivedError: (controller, request, error) {
              debugPrint('ChapterWebViewPage - 加载错误: ${error.description}');
            },
            // 拦截 URL Scheme（对应原项目 shouldOverrideUrlLoading）
            shouldOverrideUrlLoading: (controller, navigationAction) async {
              final url = navigationAction.request.url;
              if (url != null) {
                final scheme = url.scheme.toLowerCase();
                // 拦截 legado:// 和 yuedu:// scheme，跳转到在线导入页面
                if (scheme == 'legado' || scheme == 'yuedu') {
                  if (mounted) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            OnLineImportActivity(url: url.toString()),
                      ),
                    );
                  }
                  return NavigationActionPolicy.CANCEL;
                }
                if (scheme != 'http' && scheme != 'https') {
                  // 非 http/https 协议，尝试用外部浏览器打开
                  try {
                    final uri = Uri.parse(url.toString());
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  } catch (e) {
                    AppLog().put('ChapterWebViewPage: 打开外部链接失败: $e');
                  }
                  return NavigationActionPolicy.CANCEL;
                }
                // _currentUrl 仅在按钮 onPressed 中读取，无需 setState 重建
                _currentUrl = url.toString();
              }
              return NavigationActionPolicy.ALLOW;
            },
            // SSL 错误处理（对应原项目 onReceivedSslError handler?.proceed()）
            onReceivedServerTrustAuthRequest: (controller, challenge) async {
              return ServerTrustAuthResponse(
                action: ServerTrustAuthResponseAction.PROCEED,
              );
            },
          ),
          // 进度条（ValueListenableBuilder 仅重建进度条，避免重建 InAppWebView）
          ValueListenableBuilder<double>(
            valueListenable: _progressNotifier,
            builder: (context, progress, _) {
              if (progress >= 1.0) return const SizedBox.shrink();
              return LinearProgressIndicator(
                value: progress,
                backgroundColor: Colors.transparent,
              );
            },
          ),
        ],
      ),
    );
  }
}
