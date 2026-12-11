/// 通用浏览器页面
///
/// 用于「订阅源 → 浏览器功能区」打开网址（地址栏输入或收藏项）。
///
/// 与 [WebViewVerificationPage] 的区别：后者是书源验证专用（必填
/// sourceKey/sourceName，且含验证/保存逻辑），不适合通用浏览；
/// 本页只做纯粹的网页浏览，仅接收 url。
library;

import 'dart:async';

import '../../constants/app_schemes.dart';

import 'package:flutter/services.dart';
import 'package:keyboard_actions/keyboard_actions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_all/webview_all.dart';
import 'package:legava/helpers/webview/webview_utils.dart' as wv;
import 'package:legava/helpers/webview/webview_history.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/ui/widget/browser/browser_chrome_bar.dart';
// String.getString(context) 扩展由 flutter_localization 提供
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_toast.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/models/download.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';

/// 通用浏览器页面
///
/// 页面内的「收藏」操作只写入 AppConfig.browserBookmarks（浏览器功能区专用），
/// 与 RSS 的收藏（书签/星标）互不影响。
class BrowserPage extends StatefulWidget {
  /// 初始 URL
  final String url;

  /// 标题（为空时显示网页标题）
  final String? title;

  const BrowserPage({super.key, required this.url, this.title});

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> {
  WebViewController? _controller;

  final _history = WebViewHistoryTracker();
  bool _webViewReady = false;
  String? _currentUrl;
  String? _currentTitle;
  bool _isLoading = true;
  String? _errorMessage;

  /// 加载进度（0-1），用 ValueNotifier 避免进度回调频繁重建整个页面。
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);

  /// 是否可后退 / 前进（用于禁用左下角导航按钮，而不是点击后才提示）
  bool _canGoBack = false;
  bool _canGoForward = false;

  /// 导航兜底定时器
  ///
  /// `webview_all` 在 Windows 上把 `target="_blank"` 弹窗改成同窗导航时，
  /// 走的是「原生取消 → Dart 允许 → 原生重新 Navigate」链路；WebView2 会
  /// 静默丢弃恢复的那次导航（NavigationStarting 根本不触发），表现为第一
  /// 次点击有按压动画、click 也触发了但不跳转。允许导航后若迟迟没有
  /// onPageStarted，就主动重新加载该地址。
  Timer? _navigationFallbackTimer;
  String? _pendingNavigationUrl;
  static const Duration _navigationFallbackDelay = Duration(milliseconds: 600);

  void _scheduleNavigationFallback(String url) {
    final uri = Uri.tryParse(url);
    final scheme = uri?.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return;
    _navigationFallbackTimer?.cancel();
    _pendingNavigationUrl = url;
    _navigationFallbackTimer = Timer(_navigationFallbackDelay, () {
      if (!mounted || _pendingNavigationUrl != url) return;
      final controller = _controller;
      if (controller == null) return;
      AppLog().put('浏览器: 导航未启动，重试加载 $url');
      unawaited(wv.loadUrl(controller, url));
    });
  }

  void _cancelNavigationFallback() {
    _navigationFallbackTimer?.cancel();
    _navigationFallbackTimer = null;
    _pendingNavigationUrl = null;
  }

  /// 刷新导航按钮可用状态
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

  @override
  void initState() {
    super.initState();
    _currentUrl = _normalize(widget.url);
    _currentTitle = widget.title;
    unawaited(_initWebView());
  }

  @override
  void dispose() {
    _navigationFallbackTimer?.cancel();
    _progress.dispose();
    super.dispose();
  }

  /// 创建控制器、装配导航回调，并加载首个地址
  Future<void> _initWebView() async {
    final initialUrl = _normalize(widget.url);
    final controller = await wv.createWebViewController(
      // 默认请求移动版网站，页面宽度才适配 WebView；可在底栏菜单切换。
      userAgent: AppConfig.instance.browserUserAgent,
    );
    if (!mounted) return;
    _controller = controller;

    _history.titleProvider = () => controller.getTitle();

    // 单 URL 订阅源/浏览器入口共用的 Cookie 上下文。
    try {
      final cookieStr = cookieStore.getCookie(initialUrl);
      final host = Uri.tryParse(initialUrl)?.host ?? '';
      if (cookieStr != null && cookieStr.isNotEmpty && host.isNotEmpty) {
        await wv.applyCookiesToWebView(
          cookieManager: WebViewCookieManager(),
          cookieStr: cookieStr,
          host: host,
        );
      }
    } catch (_) {
      // Cookie 注入失败不阻断页面加载
    }

    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageStarted: (url) {
          _cancelNavigationFallback();
          _history.onPageStarted(url);
          if (!mounted) return;
          setState(() {
            _isLoading = true;
            _progress.value = 0;
            _errorMessage = null;
            if (url.isNotEmpty) _currentUrl = url;
          });
        },
        onPageFinished: (url) async {
          _history.onPageFinished(url);
          // 页面加载完成后刷新按钮可用性
          unawaited(_updateNavState());
          if (mounted) {
            setState(() {
              _isLoading = false;
              _progress.value = 1;
              if (url.isNotEmpty) _currentUrl = url;
            });
          }
          // getTitle 可能抛异常（平台不支持），单独异步取，避免卡在加载态
          try {
            final title = await controller.getTitle();
            if (mounted && title != null && title.isNotEmpty) {
              setState(() => _currentTitle = title);
            }
          } catch (_) {
            // 忽略标题获取失败
          }
        },
        onProgress: (progress) {
          _progress.value = progress / 100.0;
        },
        onNavigationRequest: _handleNavigationRequest,
        onWebResourceError: (error) {
          if (error.isForMainFrame ?? false) {
            AppLog().put('浏览器: 加载失败 ${error.description}');
            if (!mounted) return;
            setState(() {
              _isLoading = false;
              _errorMessage = error.description;
            });
          }
        },
        // 对应原 onReceivedSslError → handler.proceed()
        onSslAuthError: (request) => request.proceed(),
      ),
    );

    if (!mounted) return;
    setState(() => _webViewReady = true);
    await wv.loadUrl(controller, _normalize(widget.url));
  }

  /// 导航拦截：下载 → 下载器；legado/yuedu → 导入页；其它 scheme → 确认后交系统
  Future<NavigationDecision> _handleNavigationRequest(
    NavigationRequest request,
  ) async {
    // 子框架（iframe/广告）交给 WebView 自己处理：iOS 的 WKWebView 会对
    // 每个子框架都回调，若在这里拦截下载/弹跳转提示，会拖慢整页加载。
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
    if (scheme == 'http' || scheme == 'https') {
      // `target="_blank"` 链接在 Windows 上被插件改为同窗导航后，WebView2
      // 可能丢弃「取消-恢复」的那次导航；允许后若迟迟没有 onPageStarted
      // 就主动补一次，避免首次点击有按压动画却不跳转。
      _scheduleNavigationFallback(request.url);
      return NavigationDecision.navigate;
    }
    if (isInternalScheme(scheme)) {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => OnLineImportActivity(url: request.url),
          ),
        );
      }
      return NavigationDecision.prevent;
    }
    if (mounted) _showJumpConfirmSnackBar(request.url);
    return NavigationDecision.prevent;
  }

  /// 下载网页中的资源（对应原项目 setDownloadListener）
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
              AppLog().put('浏览器: 下载进度 $progress%');
            },
            onComplete: (path) {
              AppLog().put('浏览器: 下载完成 $path');
            },
            onError: (error) {
              AppLog().put('浏览器: 下载失败 $error');
            },
          ),
        );
      },
    );
  }

  /// 地址栏输入解析：域名直接访问，关键词走浏览器设置的搜索引擎。
  static String _resolveInput(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final looksLikeUrl =
        !trimmed.contains(' ') &&
        RegExp(r'^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+(:\d+)?(/.*)?$')
            .hasMatch(trimmed);
    if (looksLikeUrl) return 'https://$trimmed';
    return AppConfig.instance.searchEngineUrl.replaceAll(
      '%s',
      Uri.encodeComponent(trimmed),
    );
  }

  /// 规范化 URL：缺少 scheme 时补 https（保留给历史等 URL 场景）
  static String _normalize(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return 'https://$trimmed';
  }

  /// 是否已被收藏
  bool get _isBookmarked {
    final url = _currentUrl;
    if (url == null) return false;
    return AppConfig.instance.browserBookmarks.any((e) => e['url'] == url);
  }

  /// 收藏/取消收藏当前网址（仅影响浏览器功能区）
  void _toggleBookmark() {
    final url = _currentUrl;
    if (url == null || url.isEmpty) return;

    final list = [...AppConfig.instance.browserBookmarks];
    final existingIndex = list.indexWhere((e) => e['url'] == url);
    if (existingIndex >= 0) {
      list.removeAt(existingIndex);
    } else {
      list.add({'name': _currentTitle ?? url, 'url': url});
    }
    AppConfig.instance.browserBookmarks = list;

    if (!mounted) return;
    setState(() {});
    AppToast.show(
      context,
      existingIndex >= 0
          ? AppI18n.t('removed_from_bookmarks')
          : AppI18n.t('added_to_bookmarks'),
      bottomMargin: 56,
    );
  }

  /// 用系统外部浏览器打开
  Future<void> _openExternal() async {
    final url = _currentUrl;
    if (url == null) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          '${AppI18n.t('open_failed')}: $e',
          bottomMargin: 56,
        );
      }
    }
  }

  /// 显示跳转外部应用确认 SnackBar（对齐 web_view_activity.dart）
  ///
  /// 点击非 http/https 链接时提示用户，确认后用外部应用打开。
  void _showJumpConfirmSnackBar(String url) {
    AppToast.showActionContext(
      context,
      message: AppI18n.t('jump_to_other_app'),
      actionLabel: 'confirm'.getString(context),
      duration: const Duration(seconds: 10),
      bottomMargin: 56,
      onAction: () async {
        try {
          final uri = Uri.parse(url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        } catch (e) {
          // 打开失败时忽略（已通过 canLaunchUrl 预判）
        }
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
      await _updateNavState();
    }
  }

  /// 前进（仅前进 WebView 历史，不退出页面）
  Future<void> _goForward() async {
    final controller = _controller;
    if (controller == null) return;
    if (await controller.canGoForward()) {
      await controller.goForward();
      await _updateNavState();
    }
  }

  /// 停止加载（对应真实浏览器的刷新/停止切换）
  Future<void> _stopLoading() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.stopLoading();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _progress.value = 1;
    });
  }

  /// 在地址栏输入新地址后导航
  Future<void> _navigateTo(String value) async {
    final controller = _controller;
    if (controller == null) return;
    final url = _resolveInput(value);
    if (url.isEmpty) return;
    await wv.loadUrl(controller, url);
  }

  /// 切换移动/桌面 UA 后立刻重载当前页，避免菜单点了没反应。
  Future<void> _applyUserAgentAndReload() async {
    final controller = _controller;
    if (controller == null) return;
    await controller.setUserAgent(AppConfig.instance.browserUserAgent);
    final url = _currentUrl ?? _normalize(widget.url);
    if (url.isEmpty) return;
    await wv.loadUrl(controller, url);
  }

  Future<void> _copyUrl() async {
    final url = _currentUrl ?? widget.url;
    if (url.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      AppToast.show(context, AppI18n.t('copied_to_clipboard'));
    }
  }

  Future<void> _share() async {
    final url = _currentUrl ?? widget.url;
    if (url.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(text: url, subject: _currentTitle ?? widget.title),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return KeyboardActions(
      enabled: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _currentTitle ?? widget.title ?? AppI18n.t('browser'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15),
          ),
          // 左上角固定为「关闭」（直接退出页面，不回退历史）。
          // 页面内的后退/前进/历史统一放在左下角按钮组，与 RSS 阅读页一致，
          // 避免 AppBar 上出现多个方向图标造成歧义。
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: AppI18n.t('close'),
            onPressed: () => Navigator.of(context).pop(),
          ),
          actions: [
            // 收藏（仅影响浏览器功能区的收藏）
            IconButton(
              icon: Icon(
                _isBookmarked ? Icons.star : Icons.star_border,
                // 已收藏用琥珀色：原先使用 colorScheme.primary，但在部分主题下
                // primary 与 AppBar 背景色接近甚至相同，导致切换到「取消收藏」
                // 后图标几乎与背景融为一体、难以分辨。琥珀色是收藏的通用语义色，
                // 且对浅色与深色背景都有稳定对比度。
                color: _isBookmarked ? Colors.amber : null,
              ),
              tooltip: _isBookmarked
                  ? AppI18n.t('remove_bookmark')
                  : AppI18n.t('add_bookmark'),
              onPressed: _toggleBookmark,
            ),
          ],
        ),
        body: Stack(
          children: [
            if (_webViewReady && _controller != null)
              WebViewWidget(controller: _controller!)
            else
              const Center(child: CircularProgressIndicator()),
            // 导航按钮组已改为底部工具栏（Scaffold.bottomNavigationBar），
            // 不再悬浮在内容之上：悬浮既遮挡内容，又要为避开 SnackBar 而
            // 抬得很高，观感不佳。作为独立工具栏时内容区自动上移，不重叠。
            if (_errorMessage != null)
              // 铺满不透明背景：原先错误层透明地叠在 WebView 上，网页内容
              // 仍从下方透出，观感像是一层"去不掉的透明浮层"。
              ColoredBox(
                color: theme.scaffoldBackgroundColor,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline, size: 40),
                        const SizedBox(height: 12),
                        // 原先直接把 WebView 的原始错误描述（多为英文，如
                        // "The operation couldn't be completed..."）顶在
                        // 「用外部浏览器打开」上方，对用户基本无意义。
                        // 改为：本地化的主提示 + 出错地址 + 原始详情（弱化处理）。
                        Text(
                          AppI18n.t('load_failed'),
                          style: theme.textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        if (_currentUrl != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            _currentUrl!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          _errorMessage!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _openExternal,
                          icon: const Icon(Icons.open_in_browser),
                          label: Text(AppI18n.t('open_in_external_browser')),
                        ),
                        // 关闭提示：原先只能等下一次 onLoadStart 才清除，
                        // 加载失败后便一直停留在页面最上方且无法关闭。
                        TextButton.icon(
                          onPressed: () => setState(() => _errorMessage = null),
                          icon: const Icon(Icons.close),
                          label: Text(AppI18n.t('close')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        // 关闭按钮已统一移到 AppBar 左上角（leading），
        // 原先右下角的悬浮关闭按钮会造成两个「关闭」入口，故删除。
        // 导航作为底部工具栏：占独立空间，内容区自动上移，不遮挡网页内容。
        bottomNavigationBar: BrowserChromeBar(
          url: _currentUrl ?? widget.url,
          canGoBack: _canGoBack,
          canGoForward: _canGoForward,
          isLoading: _isLoading,
          progress: _progress,
          onBack: _goBack,
          onForward: _goForward,
          onReload: () =>
              unawaited(_controller?.reload() ?? Future<void>.value()),
          onStop: _stopLoading,
          onHistory: () => _showHistory(context),
          onCopy: _copyUrl,
          onShare: _share,
          onOpenExternal: _openExternal,
          onUrlSubmitted: _navigateTo,
          onUserAgentModeChanged: (_) => unawaited(_applyUserAgentAndReload()),
        ),
      ),
    );
  }
}
