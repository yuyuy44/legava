/// WebView 登录组件 - 对应原 Android 项目的 WebViewLoginFragment.kt
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:webview_all/webview_all.dart';
import 'package:legava/helpers/webview/webview_utils.dart' as wv;
import 'package:legava/helpers/webview/webview_history.dart';
import 'package:url_launcher/url_launcher.dart'; // url_launcher
// AppStrings
import 'package:legava/helpers/http/cookie_store.dart'; // cookieStore
import 'package:legava/utils/network_utils.dart'; // NetworkUtils
import 'package:legava/utils/app_toast.dart';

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
    this.onFinish,
  });

  /// 登录完成后的退出动作
  ///
  /// 由 [SourceLoginActivity] 传入，**单一出口**退出登录页：
  /// 组件自己 `Navigator.pop()` 时若外层也在 pop，就会出现「一次登录退两层」
  /// （回到书源列表/书架而不是发现页）。
  final VoidCallback? onFinish;

  @override
  ConsumerState<WebViewLoginWidget> createState() => _WebViewLoginWidgetState();
}

class _WebViewLoginWidgetState extends ConsumerState<WebViewLoginWidget> {
  bool _checking = false;
  double _progress = 0;
  bool _isLoading = true;

  WebViewController? _webViewController;
  bool _webViewReady = false;

  /// WebView 创建/加载失败的原因
  ///
  /// 之前 `_initWebView()` 是 fire-and-forget，抛异常时没有任何兜底：
  /// `_webViewReady` 停在 false，body 就剩一个空 Stack —— 用户看到的是
  /// 一片黑色内容区，只有标题栏还能点。现在把失败原因显示出来并给「重试」。
  String? _initError;

  /// 页面开始/结束加载时递增，通知 WebViewFocusGuard 重新确认 WebView2 焦点。
  final ValueNotifier<int> _focusEpoch = ValueNotifier<int>(0);

  /// 浏览历史（webview_all 不提供历史列表，页面侧自建）
  final _history = WebViewHistoryTracker();

  /// 是否已经触发退出（防止 onPageFinished + 超时兜底 重复退出）
  bool _finishing = false;

  /// 「检查登录」后的兜底计时器
  ///
  /// 某些站点 reload 后 onPageFinished 不回调（重定向/缓存/子框架），
  /// 只等回调会导致点了 ✓ 之后页面一直停着。
  Timer? _checkTimeout;

  /// 退出登录页（单一出口）
  void _finish() {
    if (_finishing) return;
    _finishing = true;
    _checkTimeout?.cancel();
    if (!mounted) return;
    final finish = widget.onFinish;
    if (finish != null) {
      finish();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_initWebView());
  }

  /// 创建控制器并加载登录页
  ///
  /// 任一环节失败都要落到 [_initError]，否则内容区会一直是黑的。
  Future<void> _initWebView() async {
    try {
      await _createAndLoad();
    } catch (e) {
      if (!mounted) return;
      setState(() => _initError = e.toString());
    }
  }

  Future<void> _createAndLoad() async {
    final state = ref.read(
      sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType),
    );
    final source = state.source;
    if (source == null) return;
    final controller = await wv.createWebViewController(
      userAgent: state.headerMap['User-Agent'],
    );
    if (!mounted) return;
    _webViewController = controller;
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageStarted: (url) async {
          if (!mounted) return;
          _focusEpoch.value++;
          setState(() {
            _isLoading = true;
            _progress = 0;
          });
          // 对应原项目 Line 84-85：进入页面即保存 Cookie
          await _saveCookies(url, source);
        },
        onPageFinished: (url) async {
          _history.onPageFinished(url);
          if (!mounted) return;
          _focusEpoch.value++;
          setState(() => _isLoading = false);
          // Cookie 保存不能挡在退出之前：部分平台 getCookies 会延迟/失败，
          // 之前的写法是 `await _saveCookies()` 之后才 pop，一旦卡住就
          // 「点 ✓ 后页面不关闭」。这里先退出，再落 Cookie。
          if (_checking) _finish();
          await _saveCookies(url, source);
        },
        onProgress: (progress) {
          setState(() => _progress = progress / 100.0);
          if (progress >= 100) unawaited(_updateNavState());
        },
        onNavigationRequest: _handleNavigationRequest,
        // 对应原项目 handler?.proceed()
        onSslAuthError: (request) => request.proceed(),
      ),
    );
    if (!mounted) return;
    setState(() => _webViewReady = true);
    await wv.loadUrl(
      controller,
      NetworkUtils.getAbsoluteURL(source.getKey(), source.loginUrl ?? ''),
      headers: state.headerMap,
    );
  }

  /// 导航拦截：只允许 http/https，其它 scheme 提示后交系统
  Future<NavigationDecision> _handleNavigationRequest(
    NavigationRequest request,
  ) async {
    // 子框架（iframe/广告）交给 WebView 自己处理：iOS 的 WKWebView 会对
    // 每个子框架都回调，若在这里弹跳转提示，会拖慢登录页加载。
    if (!wv.shouldHandleNavigationRequest(request)) {
      return NavigationDecision.navigate;
    }
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.navigate;
    final scheme = uri.scheme;
    if (scheme == 'http' || scheme == 'https') {
      return NavigationDecision.navigate;
    }
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    AppToast.showActionMessenger(
      scaffoldMessenger,
      message: AppI18n.t('jump_to_other_app'),
      actionLabel: 'confirm'.getString(context),
      duration: const Duration(seconds: 5),
      bottomMargin: 56,
      onAction: () => unawaited(_openExternalUrl(uri.toString())),
    );
    return NavigationDecision.prevent;
  }

  @override
  void dispose() {
    // 不调用 _webViewController.dispose()：控制器由 InAppWebView 组件创建并
    // 持有，组件销毁时插件已将其释放；此处再释放就是 use-after-dispose，
    // Windows 端会抛
    // "A WindowsInAppWebViewController was used after being disposed"。
    _webViewController = null;
    _checkTimeout?.cancel();
    _focusEpoch.dispose();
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

  /// 历史记录（自建历史列表，替代旧插件的 getCopyBackForwardList）
  Future<void> _showHistory(BuildContext context) async {
    await showWebViewHistoryDialog(
      context,
      _history,
      onJump: (url) async {
        final controller = _webViewController;
        if (controller == null) return;
        await wv.loadUrl(controller, url);
      },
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
    final state = ref.watch(
      sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType),
    );
    final source = state.source;

    if (source == null) {
      return EmptyView(text: 'book_source_not_found'.getString(context));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${'login_source'.getString(context)} ${source.getTag()}'),
        // 关闭按钮固定在左上角，与浏览器页 / RSS 页 / 章节页统一。
        // 页面内的后退/前进/历史移至左下角按钮组。
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'close'.getString(context),
          onPressed: _finish,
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
          // WebView 创建失败：给出原因和重试，而不是留一片黑
          if (_initError != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    EmptyView(
                      text: AppI18n.tFormat('load_failed_format', [
                        _initError!,
                      ]),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () {
                        setState(() {
                          _initError = null;
                          _webViewReady = false;
                        });
                        unawaited(_initWebView());
                      },
                      icon: const Icon(Icons.refresh),
                      label: Text('retry'.getString(context)),
                    ),
                  ],
                ),
              ),
            ),
          // WebView
          if (_webViewReady && _webViewController != null)
            wv.WebViewFocusGuard(
              refocus: _focusEpoch,
              child: WebViewWidget(controller: _webViewController!),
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
    final state = ref.read(
      sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType),
    );
    final source = state.source;

    if (source != null && _webViewController != null) {
      final loginUrl = source.loginUrl;
      if (loginUrl != null) {
        final absoluteUrl = NetworkUtils.getAbsoluteURL(
          source.getKey(),
          loginUrl,
        );
        // 兜底：3 秒内没有 onPageFinished 也要退出，避免一直停在登录页
        _checkTimeout?.cancel();
        _checkTimeout = Timer(const Duration(seconds: 3), () {
          if (_checking) _finish();
        });
        await wv.loadUrl(
          _webViewController!,
          absoluteUrl,
          headers: state.headerMap,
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
      // 使用 webview_all 的 WebViewCookieManager 获取 Cookie
      // 对应原项目: val cookie = cookieManager.getCookie(url)
      final cookieManager = WebViewCookieManager();
      final cookies = await cookieManager.getCookies(domain: Uri.parse(url));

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
