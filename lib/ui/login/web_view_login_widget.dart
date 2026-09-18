/// WebView 登录组件 - 对应原 Android 项目的 WebViewLoginFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart'; // url_launcher
// AppStrings
import 'package:legava/helpers/http/cookie_store.dart'; // cookieStore
import 'package:legava/utils/network_utils.dart'; // NetworkUtils
import 'package:legava/helpers/webview_env.dart';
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
  void dispose() {
    _webViewController?.dispose();
    super.dispose();
  }

  /// 返回上一页（仅回退 WebView 历史，不退出页面）
  ///
  /// 与「关闭」区分：关闭是完全退出页面，不回退历史。
  Future<void> _goBack() async {
    final controller = _webViewController;
    if (controller == null) return;
    if (await controller.canGoBack()) {
      await controller.goBack();
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('no_prev_page'.getString(context))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sourceLoginViewModelProvider);
    final source = state.source;

    if (source == null) {
      return Center(child: Text('book_source_not_found'.getString(context)));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${'login_source'.getString(context)} ${source.getTag()}'),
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
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: _checking ? null : _onCheckLogin,
            tooltip: 'check_host_cookie'.getString(context),
          ),
        ],
      ),
      body: Stack(
        children: [
          // WebView
          InAppWebView(
            webViewEnvironment: WebViewEnv.instance,
            initialUrlRequest: URLRequest(
              url: WebUri(NetworkUtils.getAbsoluteURL(source.getKey(), source.loginUrl ?? '')),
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

              // 获取 Cookie 并保存到 CookieStore（对应原项目 Line 84-85）
              // 原项目: val cookie = cookieManager.getCookie(url); CookieStore.setCookie(source.getKey(), cookie)
              if (url != null) {
                await _saveCookies(url.toString(), source);
              }
            },
            onLoadStop: (controller, url) async {
              // 提前捕获 Navigator，避免异步安全问题
              final navigator = Navigator.of(context);

              setState(() {
                _isLoading = false;
              });

              // 获取 Cookie 并保存到 CookieStore（对应原项目 Line 90-91）
              // 原项目: val cookie = cookieManager.getCookie(url); CookieStore.setCookie(source.getKey(), cookie)
              if (url != null) {
                await _saveCookies(url.toString(), source);
              }

              // 如果正在检查登录状态，关闭页面
              if (_checking && mounted) {
                navigator.pop();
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
                  // 显示 Snackbar 提示跳转到其他应用（对应原项目 Line 117-119）
                  // 原项目: binding.root.longSnackbar(R.string.jump_to_another_app, R.string.confirm) { context?.openUrl(url) }
                  final scaffoldMessenger = ScaffoldMessenger.of(context);

                  scaffoldMessenger.showSnackBar(
                    SnackBar(
                      content: Text(AppI18n.t('jump_to_other_app')),
                      action: SnackBarAction(
                        label: 'confirm'.getString(context),
                        onPressed: () {
                          // 关闭 SnackBar
                          scaffoldMessenger.hideCurrentSnackBar();

                          // 打开外部 URL（对应原项目 context?.openUrl(url)）
                          // Flutter 中使用 url_launcher 包
                          _openExternalUrl(uri.toString());
                        },
                      ),
                      duration: const Duration(seconds: 5),
                    ),
                  );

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
        SnackBar(content: Text('check_host_cookie'.getString(context))),
      );
    }

    // 重新加载页面以触发 Cookie 检查
    final state = ref.read(sourceLoginViewModelProvider);
    final source = state.source;

    if (source != null && _webViewController != null) {
      final loginUrl = source.loginUrl;
      if (loginUrl != null) {
        final absoluteUrl = NetworkUtils.getAbsoluteURL(source.getKey(), loginUrl);
        await _webViewController!.loadUrl(
          urlRequest: URLRequest(
            url: WebUri(absoluteUrl),
            headers: state.headerMap,
          ),
        );
      }
    }
  }

  /// 保存 Cookie 到 CookieStore（对应原项目 Line 84-85, 90-91）
  ///
  /// [url] 当前页面的 URL
  /// [source] 书源对象
  Future<void> _saveCookies(String url, dynamic source) async {
    try {
      // 使用 flutter_inappwebview 的 CookieManager 获取 Cookie
      // 对应原项目: val cookie = cookieManager.getCookie(url)
      final cookieManager = CookieManager.instance();
      final cookies = await cookieManager.getCookies(url: WebUri(url));

      if (cookies.isEmpty) return;

      // 将 Cookie 列表转换为字符串
      // 对应原项目: CookieStore.setCookie(source.getKey(), cookie)
      final cookieString = cookies
          .map((cookie) => '${cookie.name}=${cookie.value}')
          .join('; ');

      // 保存到 CookieStore（使用 replaceCookie 合并新旧 Cookie）
      cookieStore.replaceCookie(source.getKey(), cookieString);
    } catch (_) {
      // 忽略 Cookie 获取错误
    }
  }

  /// 打开外部 URL（对应原项目 context?.openUrl(url)）
  ///
  /// [url] 要打开的 URL
  Future<void> _openExternalUrl(String url) async {
    try {
      final uri = Uri.parse(url);

      // 检查是否可以启动
      if (await canLaunchUrl(uri)) {
        // 启动 URL（对应原项目 context?.openUrl(url)）
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('cannot_open_this_link'))));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('open_link_failed_format', [e]))));
      }
    }
  }
}
