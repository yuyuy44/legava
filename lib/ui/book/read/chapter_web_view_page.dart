/// 章节 WebView 页面
///
/// 用于在应用内打开章节的原始网页
///
/// 对应原项目: io.legado.app.ui.browser.WebViewActivity
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_all/webview_all.dart';
import 'package:legava/helpers/webview/webview_utils.dart' as wv;
import 'package:legava/helpers/webview/webview_history.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/utils/network_utils.dart';
import 'package:legava/utils/app_toast.dart';
import 'package:legava/models/download.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';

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
  WebViewController? _controller;

  final _history = WebViewHistoryTracker();
  bool _webViewReady = false;
  // 进度条改用 ValueNotifier 局部重建（对应原项目 ProgressBar 视图直接更新，
  // 避免 onProgressChanged 高频 setState 重建整个 Scaffold + InAppWebView）
  final ValueNotifier<double> _progressNotifier = ValueNotifier<double>(0);

  /// 页面开始/结束加载时递增，通知 WebViewFocusGuard 重新确认 WebView2 焦点。
  final ValueNotifier<int> _focusEpoch = ValueNotifier<int>(0);
  String _currentUrl = '';

  @override
  void initState() {
    super.initState();
    unawaited(_initWebView());
  }

  @override
  void dispose() {
    // 不调用 _controller.dispose()：控制器由 InAppWebView 组件创建并持有，
    // 组件销毁时插件已将其释放；本方法在其之后执行，再释放就是
    // use-after-dispose，Windows 端会抛
    // "A WindowsInAppWebViewController was used after being disposed"。
    _controller = null;
    _progressNotifier.dispose();
    _focusEpoch.dispose();
    super.dispose();
  }

  /// 创建控制器并加载页面
  Future<void> _initWebView() async {
    final controller = await wv.createWebViewController();
    if (!mounted) return;
    _controller = controller;

    _history.titleProvider = () => controller.getTitle();
    await _applyCookiesToWebView(widget.url);
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageStarted: (url) {
          _history.onPageStarted(url);
          _currentUrl = url;
          if (mounted) _focusEpoch.value++;
        },
        onPageFinished: (url) async {
          _history.onPageFinished(url);
          if (mounted) {
            _progressNotifier.value = 1;
            _focusEpoch.value++;
          }
          // 保存 Cookie（对应原项目 CookieStore.setCookie）
          try {
            final cookies = await WebViewCookieManager().getCookies(
              domain: Uri.parse(url),
            );
            if (cookies.isNotEmpty) {
              final cookieStr = cookies
                  .map((c) => '${c.name}=${c.value}')
                  .join('; ');
              cookieStore.setCookie(url, cookieStr);
            }
          } catch (e) {
            AppLog().put('ChapterWebViewPage: 保存 Cookie 失败: $e');
          }
        },
        onProgress: (progress) {
          _progressNotifier.value = progress / 100;
          if (progress >= 100) unawaited(_updateNavState());
        },
        onNavigationRequest: _handleNavigationRequest,
        onWebResourceError: (error) {
          debugPrint('ChapterWebViewPage - 加载错误: ${error.description}');
        },
        // 对应原项目 onReceivedSslError → handler.proceed()
        onSslAuthError: (request) => request.proceed(),
      ),
    );
    if (!mounted) return;
    setState(() => _webViewReady = true);
    await wv.loadUrl(controller, widget.url);
  }

  /// 导航拦截（下载交下载器；legado/yuedu 跳导入页；其它 scheme 交系统）
  Future<NavigationDecision> _handleNavigationRequest(
    NavigationRequest request,
  ) async {
    // 子框架（iframe/广告）交给 WebView 自己处理：iOS 的 WKWebView 会对
    // 每个子框架都回调，若在这里拦截下载/跳导入页，会拖慢整页加载。
    if (!wv.shouldHandleNavigationRequest(request)) {
      return NavigationDecision.navigate;
    }
    if (wv.isLikelyDownloadUrl(request.url)) {
      _showDownload(request.url);
      return NavigationDecision.prevent;
    }
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.navigate;
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'legado' || scheme == 'yuedu' || scheme == 'legava') {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => OnLineImportActivity(url: request.url),
          ),
        );
      }
      return NavigationDecision.prevent;
    }
    if (scheme == 'http' || scheme == 'https') {
      _currentUrl = request.url;
      return NavigationDecision.navigate;
    }
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      AppLog().put('ChapterWebViewPage: 打开外部链接失败: $e');
    }
    return NavigationDecision.prevent;
  }

  /// 下载提示（对应原项目 setDownloadListener）
  void _showDownload(String downloadUrl) {
    if (!mounted) return;
    final fileName =
        Uri.tryParse(downloadUrl)?.pathSegments.lastOrNull ?? downloadUrl;
    AppToast.showActionContext(
      context,
      message: fileName,
      actionLabel: 'action_download'.getString(context),
      duration: const Duration(seconds: 10),
      bottomMargin: 56,
      onAction: () {
        unawaited(
          Download().start(
            url: downloadUrl,
            fileName: fileName,
            onProgress: (progress) {
              AppLog().put('章节页: 下载进度 $progress%');
            },
            onComplete: (path) {
              AppLog().put('章节页: 下载完成 $path');
            },
            onError: (error) {
              AppLog().put('章节页: 下载失败 $error');
            },
          ),
        );
      },
    );
  }

  /// 注入 Cookie 到 WebView（对应原项目 CookieManager.applyToWebView）
  Future<void> _applyCookiesToWebView(String url) async {
    try {
      final baseUrl = NetworkUtils.getBaseUrl(url);
      if (baseUrl == null) return;

      final cookieStr = cookieStore.getCookie(url);
      if (cookieStr == null || cookieStr.isEmpty) return;

      await wv.applyCookiesToWebView(
        cookieManager: WebViewCookieManager(),
        cookieStr: cookieStr,
        host: Uri.parse(baseUrl).host,
      );
    } catch (e) {
      AppLog().put('ChapterWebViewPage: 注入 Cookie 失败: $e');
    }
  }

  /// 是否可后退 / 前进（用于禁用导航按钮，而不是点击后才提示）
  bool _canGoBack = false;
  bool _canGoForward = false;

  Future<void> _updateNavState() async {
    final controller = _controller;
    if (controller == null) return;
    final back = await controller.canGoBack();
    final forward = await controller.canGoForward();
    if (!mounted) return;
    setState(() {
      _canGoBack = back;
      _canGoForward = forward;
    });
  }

  Future<void> _goForward() async {
    final controller = _controller;
    if (controller == null) return;
    if (await controller.canGoForward()) {
      await controller.goForward();
      await _updateNavState();
    }
  }

  /// 底部导航工具栏：后退 / 前进 / 历史记录
  ///
  /// 作为 Scaffold 的 bottomNavigationBar，占据独立空间（内容区自动上移），
  /// 不遮挡正文；按钮靠左排列。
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
          // 无上一页/下一页时置灰不可点（onPressed 为 null 即禁用），
          // 不再点击后弹提示——提示出现在底部会遮挡工具栏。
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

  /// 历史记录（自建历史列表，替代旧插件的 getCopyBackForwardList）
  Future<void> _showHistory(BuildContext context) async {
    await showWebViewHistoryDialog(
      context,
      _history,
      onJump: (url) async {
        final controller = _controller;
        if (controller == null) return;
        await wv.loadUrl(controller, url);
      },
    );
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
    // 已无上一页可回退（按钮已置灰，正常不会走到这里）
    if (mounted) {
      AppToast.show(
        context,
        'no_prev_page'.getString(context),
        bottomMargin: 56,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? 'chapter_content'.getString(context)),
        // 关闭按钮固定在左上角，与浏览器页 / RSS 阅读页统一。
        // 页面内的后退/前进/历史移至左下角按钮组。
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'close'.getString(context),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          // 刷新按钮
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              unawaited(_controller?.reload());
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
          if (_webViewReady && _controller != null)
            wv.WebViewFocusGuard(
              refocus: _focusEpoch,
              child: WebViewWidget(controller: _controller!),
            )
          else
            const Center(
              child: CircularProgressIndicator(),
            ), // 进度条（ValueListenableBuilder 仅重建进度条，避免重建 InAppWebView）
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
          // 导航按钮组已改为底部工具栏（见 Scaffold.bottomNavigationBar），
          // 不再悬浮在内容之上。
        ],
      ),
      // 导航作为底部工具栏：占独立空间，内容区自动上移，不遮挡内容。
      bottomNavigationBar: _buildNavToolbar(context),
    );
  }
}
