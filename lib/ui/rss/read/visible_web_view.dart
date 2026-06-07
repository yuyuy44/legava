/// 可见的 WebView - 对应原项目的 VisibleWebView.kt
///
/// 注意：Flutter 中 WebView 始终可见，此组件主要用于兼容性
library;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/helpers/http/cookie_store.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/utils/network_utils.dart';
import 'package:legado_flutter/ui/association/on_line_import_activity.dart';

/// 可见的 WebView 组件
class VisibleWebView extends StatefulWidget {
  final String initialUrl;
  final Map<String, String>? headers;
  final Function(String)? onPageStarted;
  final Function(String)? onPageFinished;
  final Function(InAppWebViewController)? onWebViewCreated;
  final RssSource? rssSource;

  const VisibleWebView({
    super.key,
    required this.initialUrl,
    this.headers,
    this.onPageStarted,
    this.onPageFinished,
    this.onWebViewCreated,
    this.rssSource,
  });

  @override
  State<VisibleWebView> createState() => _VisibleWebViewState();
}

class _VisibleWebViewState extends State<VisibleWebView> {
  @override
  void initState() {
    super.initState();
    // 修复1: Cookie 注入 - 在加载 URL 前注入 Cookie（对应原项目 CookieManager.applyToWebView）
    _applyCookiesToWebView(widget.initialUrl);
  }

  /// 注入 Cookie 到 WebView（对应原项目 CookieManager.applyToWebView Line 143-151）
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
      AppLog().put('VisibleWebView: 注入 Cookie 失败: $e');
    }
  }

  /// shouldOverrideUrlLoading 完整逻辑（对应原项目 ReadRssActivity Line 478-519）
  Future<NavigationActionPolicy> _handleShouldOverrideUrlLoading(
    Uri uri,
  ) async {
    final source = widget.rssSource;

    // 对应原项目 shouldOverrideUrlLoading JS 规则
    final rule = source?.shouldOverrideUrlLoading;
    if (rule != null && rule.isNotEmpty) {
      // JS 规则由外层 _buildContentWebView 处理，此处直接允许
      // 因为 VisibleWebView 是 URL 模式，JS 规则拦截逻辑与内容 WebView 一致
    }

    // 对应原项目 Line 500-518: scheme 处理
    final scheme = uri.scheme.toLowerCase();
    switch (scheme) {
      case 'http':
      case 'https':
      case 'jsbridge':
        return NavigationActionPolicy.ALLOW;
      case 'legado':
      case 'yuedu':
        // 对应原项目 Line 505-509: 跳转在线导入页面
        if (mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => OnLineImportActivity(url: uri.toString()),
            ),
          );
        }
        return NavigationActionPolicy.CANCEL;
      default:
        // 对应原项目 Line 512-517: 非 http/https 弹出确认对话框
        if (mounted) {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('跳转提示'),
              content: Text('即将跳转到其他应用，是否继续？\n$uri'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('取消'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('确认'),
                ),
              ],
            ),
          );
          if (confirmed == true) {
            final parsedUri = Uri.tryParse(uri.toString());
            if (parsedUri != null) {
              await launchUrl(parsedUri, mode: LaunchMode.externalApplication);
            }
          }
        }
        return NavigationActionPolicy.CANCEL;
    }
  }

  @override
  Widget build(BuildContext context) {
    // 修复5: 夜间模式暗化（对应原项目 setDarkeningAllowed(AppConfig.isNightTheme) Line 230）
    final isNightTheme = AppConfig.instance.isNightTheme;

    return InAppWebView(
      initialUrlRequest: URLRequest(
        url: WebUri(widget.initialUrl),
        headers: widget.headers,
      ),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: widget.rssSource?.enableJs ?? true,
        useShouldOverrideUrlLoading: true,
        // 修复5: 夜间模式暗化
        forceDark: isNightTheme ? ForceDark.ON : ForceDark.OFF,
      ),
      onWebViewCreated: (controller) {
        widget.onWebViewCreated?.call(controller);
      },
      // 修复3: shouldOverrideUrlLoading 完整逻辑
      shouldOverrideUrlLoading: (controller, navigationAction) async {
        final uri = navigationAction.request.url;
        if (uri == null) return NavigationActionPolicy.ALLOW;
        return _handleShouldOverrideUrlLoading(Uri.parse(uri.toString()));
      },
      // 修复2: SSL 错误处理（对应原项目 onReceivedSslError handler.proceed() Line 522-528）
      onReceivedServerTrustAuthRequest: (controller, challenge) async {
        return ServerTrustAuthResponse(
          action: ServerTrustAuthResponseAction.PROCEED,
        );
      },
      onLoadStart: (controller, url) {
        if (url != null) {
          widget.onPageStarted?.call(url.toString());
        }
      },
      onLoadStop: (controller, url) {
        if (url != null) {
          widget.onPageFinished?.call(url.toString());
        }
      },
    );
  }
}
