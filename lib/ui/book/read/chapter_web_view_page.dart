/// 章节 WebView 页面
///
/// 用于在应用内打开章节的原始网页
///
/// 对应原项目: io.legado.app.ui.browser.WebViewActivity
library;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/helpers/http/cookie_store.dart';
import 'package:legado_flutter/utils/network_utils.dart';
import 'package:legado_flutter/ui/association/on_line_import_activity.dart';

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
  double _progress = 0;
  String _currentUrl = '';

  @override
  void initState() {
    super.initState();
    // 在加载 URL 前注入 Cookie（对应原项目 CookieManager.applyToWebView）
    _applyCookiesToWebView(widget.url);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? '章节内容'),
        actions: [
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
              setState(() {
                _currentUrl = url?.toString() ?? '';
              });
            },
            onLoadStop: (controller, url) async {
              setState(() {
                _progress = 100;
              });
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
              setState(() {
                _progress = progress / 100;
              });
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
                setState(() {
                  _currentUrl = url.toString();
                });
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
          // 进度条
          if (_progress < 1.0)
            LinearProgressIndicator(
              value: _progress,
              backgroundColor: Colors.transparent,
            ),
        ],
      ),
    );
  }
}
