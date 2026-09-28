/// WebView 登录组件 - 对应原 Android 项目的 WebViewLoginFragment.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart'; // url_launcher
// AppStrings
import 'package:legava/helpers/http/cookie_store.dart'; // cookieStore
import 'package:legava/utils/network_utils.dart'; // NetworkUtils
import 'package:legava/utils/app_toast.dart';
import 'package:legava/helpers/webview_env.dart';
import 'source_login_view_model.dart';

/// WebView 登录组件
class WebViewLoginWidget extends ConsumerStatefulWidget {
  /// 登录.provider 已改为 family，本组件需携带源标识才能取到对应实例
  final String sourceKey;
  final String sourceType;

  const WebViewLoginWidget({
    super.key,
    required this.sourceKey,
    required this.sourceType,
  });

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
    // 不调用 _webViewController.dispose()：控制器由 InAppWebView 组件创建并
    // 持有，组件销毁时插件已将其释放；此处再释放就是 use-after-dispose，
    // Windows 端会抛
    // "A WindowsInAppWebViewController was used after being disposed"。
    _webViewController = null;
    super.dispose();
  }

  /// 是否可后退 / 前进（用于禁用导航按钮，而不是点击后才提示）
  bool _canGoBack = false;
  bool _canGoForward = false;

  Future<void> _updateNavState() async {
    final controller = _webViewController;
    if (controller == null) return;
    final back = await controller.canGoBack();
    final forward = await controller.canGoForward();
    if (!mounted) return;
    setState(() {
      _canGoBack = back;
      _canGoForward = forward;
    });
  }

  /// 底部导航工具栏：后退 / 前进 / 历史记录
  ///
  /// 作为 Scaffold 的 bottomNavigationBar，占据独立空间（内容区自动上移），
  /// 不遮挡内容；按钮靠左排列。
  Widget _buildNavToolbar(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          // 无上一页/下一页时置灰不可点，不再点击后弹提示
          // （提示出现在底部会遮挡工具栏）
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'prev_page'.getString(context),
            onPressed: _canGoBack ? _goBack : null,
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward),
            tooltip: 'next_page'.getString(context),
            onPressed: _canGoForward ? _goForward : null,
          ),
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'history'.getString(context),
            onPressed: () => _showHistory(context),
          ),
        ],
      ),
    );
  }

  Future<void> _goForward() async {
    final controller = _webViewController;
    if (controller == null) return;
    if (await controller.canGoForward()) {
      await controller.goForward();
      await _updateNavState();
    }
  }

  /// 显示浏览历史，点击可跳转到对应条目
  Future<void> _showHistory(BuildContext context) async {
    final controller = _webViewController;
    if (controller == null) return;
    final history = await controller.getCopyBackForwardList();
    final items = history?.list ?? [];
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('history'.getString(dialogContext)),
        content: items.isEmpty
            ? const SizedBox.shrink()
            : SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  itemBuilder: (itemContext, index) {
                    final item = items[index];
                    final title = (item.title?.isNotEmpty ?? false)
                        ? item.title!
                        : (item.url?.toString() ?? '');
                    return ListTile(
                      title: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        Navigator.pop(dialogContext);
                        unawaited(controller.goTo(historyItem: item));
                      },
                    );
                  },
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('close'.getString(dialogContext)),
          ),
        ],
      ),
    );
  }

  /// 返回上一页（仅回退 WebView 历史，不退出页面）
  ///
  /// 与「关闭」区分：关闭是完全退出页面，不回退历史。
  Future<void> _goBack() async {
    final controller = _webViewController;
    if (controller == null) return;
    if (await controller.canGoBack()) {
      await controller.goBack();
      await _updateNavState();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType));
    final source = state.source;

    if (source == null) {
      return Center(child: Text('book_source_not_found'.getString(context)));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${'login_source'.getString(context)} ${source.getTag()}'),
        // 关闭按钮固定在左上角，与浏览器页 / RSS 页 / 章节页统一。
        // 页面内的后退/前进/历史移至左下角按钮组。
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'close'.getString(context),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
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
              // 加载完成后刷新「后退/前进」可用性
              if (progress >= 100) unawaited(_updateNavState());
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

                  AppToast.showActionMessenger(
                    scaffoldMessenger,
                    message: AppI18n.t('jump_to_other_app'),
                    actionLabel: 'confirm'.getString(context),
                    duration: const Duration(seconds: 5),
                    bottomMargin: 56,
                    onAction: () {
                      // 打开外部 URL（对应原项目 context?.openUrl(url)）
                      // Flutter 中使用 url_launcher 包
                      unawaited(_openExternalUrl(uri.toString()));
                    },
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
          // 导航按钮组已改为底部工具栏（见下方 bottomNavigationBar），
          // 不再悬浮在内容之上。
        ],
      ),
      // 导航作为底部工具栏：占独立空间，内容区自动上移，不遮挡内容。
      bottomNavigationBar: _buildNavToolbar(context),
    );
  }

  /// 检查登录状态
  Future<void> _onCheckLogin() async {
    setState(() {
      _checking = true;
    });

    // 显示提示
    if (mounted) {
      AppToast.show(
        context,
        'check_host_cookie'.getString(context),
        bottomMargin: 56,
      );
    }

    // 重新加载页面以触发 Cookie 检查
    final state = ref.read(sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType));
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
          AppToast.show(
            context,
            AppI18n.t('cannot_open_this_link'),
            bottomMargin: 56,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          AppI18n.tFormat('open_link_failed_format', [e]),
          bottomMargin: 56,
        );
      }
    }
  }
}
