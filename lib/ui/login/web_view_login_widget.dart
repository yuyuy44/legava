/// WebView 登录组件 - 对应原 Android 项目的 WebViewLoginFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:legado_flutter/res/values/app_strings.dart';
import 'source_login_view_model.dart';

/// WebView 登录组件
class WebViewLoginWidget extends ConsumerStatefulWidget {
  const WebViewLoginWidget({super.key});

  @override
  ConsumerState<WebViewLoginWidget> createState() => _WebViewLoginWidgetState();
}

class _WebViewLoginWidgetState extends ConsumerState<WebViewLoginWidget> {
  bool _checking = false;
  double _progress = 0;
  bool _isLoading = true;

  InAppWebViewController? _webViewController;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sourceLoginViewModelProvider);
    final source = state.source;

    if (source == null) {
      return const Center(child: Text('未找到书源'));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${AppStrings.loginSource} ${source.getTag()}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: _checking ? null : _onCheckLogin,
            tooltip: AppStrings.checkHostCookie,
          ),
        ],
      ),
      body: Stack(
        children: [
          // WebView
          InAppWebView(
            initialUrlRequest: URLRequest(
              url: WebUri(source.getLoginUrl() ?? ''),
              headers: state.headerMap,
            ),
            initialSettings: InAppWebViewSettings(
              mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
              javaScriptEnabled: true,
              domStorageEnabled: true,
              useWideViewPort: true,
              loadWithOverviewMode: true,
              builtInZoomControls: true,
              displayZoomControls: false,
              userAgent: state.headerMap['User-Agent'],
            ),
            onWebViewCreated: (controller) {
              _webViewController = controller;
            },
            onLoadStart: (controller, url) async {
              setState(() {
                _isLoading = true;
                _progress = 0;
              });

              // TODO: 获取 Cookie 并保存到 CookieStore
              // 对应原项目: CookieStore.setCookie(source.getKey(), cookie)
            },
            onLoadStop: (controller, url) async {
              setState(() {
                _isLoading = false;
              });

              // TODO: 获取 Cookie 并保存到 CookieStore

              // 如果正在检查登录状态，关闭页面
              if (_checking) {
                if (mounted) {
                  Navigator.pop(context);
                }
              }
            },
            onProgressChanged: (controller, progress) {
              setState(() {
                _progress = progress / 100.0;
              });
            },
            shouldOverrideUrlLoading: (controller, navigationAction) async {
              final uri = navigationAction.request.url;

              if (uri != null) {
                final scheme = uri.scheme;

                // 只允许 http 和 https
                if (scheme != 'http' && scheme != 'https') {
                  // TODO: 显示 Snackbar 提示跳转到其他应用
                  print('TODO: 跳转到外部应用: $uri');
                  return NavigationActionPolicy.CANCEL;
                }
              }

              return NavigationActionPolicy.ALLOW;
            },
            onReceivedServerTrustAuthRequest: (controller, challenge) async {
              // 接受所有 SSL 证书（对应原项目 handler?.proceed()）
              return ServerTrustAuthResponse(
                action: ServerTrustAuthResponseAction.PROCEED,
              );
            },
          ),

          // 进度条
          if (_isLoading || _progress < 1.0)
            LinearProgressIndicator(
              value: _progress,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(
                Theme.of(context).primaryColor,
              ),
            ),
        ],
      ),
    );
  }

  /// 检查登录状态
  Future<void> _onCheckLogin() async {
    setState(() {
      _checking = true;
    });

    // 显示提示
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.checkHostCookie ?? '正在检查主机 Cookie')),
      );
    }

    // 重新加载页面以触发 Cookie 检查
    final state = ref.read(sourceLoginViewModelProvider);
    final source = state.source;

    if (source != null && _webViewController != null) {
      final loginUrl = source.getLoginUrl();
      if (loginUrl != null) {
        await _webViewController!.loadUrl(
          urlRequest: URLRequest(
            url: WebUri(loginUrl),
            headers: state.headerMap,
          ),
        );
      }
    }
  }
}
