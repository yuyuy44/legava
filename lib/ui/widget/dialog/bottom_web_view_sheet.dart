import 'dart:async';

import '../../../constants/app_schemes.dart';

import 'package:keyboard_actions/keyboard_actions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/source/source_call_back.dart';
import 'package:legava/helpers/webview/webview_utils.dart' as wv;
import 'package:legava/ui/association/on_line_import_activity.dart';
import 'package:legava/ui/widget/browser/browser_chrome_bar.dart';
import 'package:webview_all/webview_all.dart';
import 'package:legava/utils/app_toast.dart';

/// 底部半屏 WebView - 对应上游 `ui/widget/dialog/BottomWebViewDialog.kt`
///
/// 上游用它承载书源登录、验证码、书源 JS 里 `java.open` 打开的网页，
/// 以及「自定义按钮」回调页。与全屏浏览页的区别只是形态：高度约 3/4、
/// 可下滑关闭，其余（UA、Cookie、外链跳转）与浏览页一致。
Future<void> showBottomWebViewSheet(
  BuildContext context, {
  String? url,
  String? html,
  String? title,
  String? userAgent,
  Map<String, String>? headers,
  String? customButtonKey,
  String? preloadJs,
  double heightFactor = 0.75,
  bool isDismissible = true,
}) async {
  // 对应上游 BottomWebViewDialog.handlesCustomButton(browserKey)：
  // 回调脚本里 java.showBrowser 打开网页时，把当前 customButtonKey 登记为
  // 「已由这个半屏 WebView 处理」，后续同样的自定义按钮点击会被去重丢弃。
  // 未显式传 key 时回退到当前正在执行的回调上下文。
  final key = customButtonKey ?? SourceCallBack.currentCustomButtonKey;
  final registered = key != null && key.isNotEmpty;
  if (registered) SourceCallBack.registerActiveCustomButton(key);
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: isDismissible,
      builder: (_) => FractionallySizedBox(
        heightFactor: heightFactor.clamp(0.2, 1.0),
        child: BottomWebViewSheet(
          url: url,
          html: html,
          title: title,
          userAgent: userAgent,
          headers: headers,
          preloadJs: preloadJs,
        ),
      ),
    );
  } finally {
    // sheet 关闭后释放，避免长期占用导致后续点击永远被丢弃
    if (registered) SourceCallBack.unregisterActiveCustomButton(key);
  }
}

class BottomWebViewSheet extends StatefulWidget {
  const BottomWebViewSheet({
    super.key,
    this.url,
    this.html,
    this.title,
    this.userAgent,
    this.headers,
    this.preloadJs,
  });

  final String? url;
  final String? html;
  final String? title;
  final String? userAgent;
  final Map<String, String>? headers;

  /// 页面开始加载时注入的脚本（对应上游 `BottomWebViewDialog.preloadJs`）
  ///
  /// 书源用它提前设置 cookie、填充表单或绕过检测。上游按响应内容类型
  /// （仅 HTML）决定是否注入；本端在首个页面 `onPageStarted` 注入一次，
  /// 避免重定向链上重复执行带副作用的脚本。
  final String? preloadJs;

  @override
  State<BottomWebViewSheet> createState() => _BottomWebViewSheetState();
}

class _BottomWebViewSheetState extends State<BottomWebViewSheet> {
  WebViewController? _controller;
  bool _ready = false;
  String? _error;
  String _currentUrl = '';
  bool _canGoBack = false;
  bool _canGoForward = false;
  bool _isLoading = true;
  final ValueNotifier<double> _chromeProgress = ValueNotifier<double>(0);

  @override
  void dispose() {
    _chromeProgress.dispose();
    super.dispose();
  }

  /// preloadJs 是否已注入（只在首个页面注入，避免重定向链重复执行）
  bool _preloadInjected = false;

  /// 页面开始加载时注入 preloadJs（对应上游 onPageStarted 注入）
  ///
  /// 注入失败不阻断页面本身，只记日志——书源脚本写错时用户仍能看到网页。
  void _injectPreloadJs() {
    if (_preloadInjected) return;
    final js = widget.preloadJs;
    if (js == null || js.isEmpty) return;
    final controller = _controller;
    if (controller == null) return;
    _preloadInjected = true;
    unawaited(
      controller.runJavaScript(js).catchError((Object error) {
        AppLog().put('BottomWebView preloadJs 注入失败：$error', error: error);
      }),
    );
  }

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    _currentUrl = widget.url ?? '';
    try {
      final controller = await wv.createWebViewController(
        userAgent: widget.userAgent ?? AppConfig.instance.browserUserAgent,
      );
      if (!mounted) return;
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            if (!mounted) return;
            setState(() {
              _currentUrl = url;
              _isLoading = true;
              _chromeProgress.value = 0;
              _error = null;
            });
            _injectPreloadJs();
          },
          onPageFinished: (url) async {
            if (!mounted) return;
            setState(() {
              _currentUrl = url;
              _isLoading = false;
              _chromeProgress.value = 1;
            });
            unawaited(_updateNavState());
          },
          onProgress: (progress) {
            _chromeProgress.value = progress / 100.0;
          },
          onNavigationRequest: _handleNavigationRequest,
          onWebResourceError: (error) {
            if (!mounted) return;
            // 主框架失败才提示；子框架（广告/iframe）失败忽略
            if (error.isForMainFrame == false) return;
            setState(() {
              _isLoading = false;
              _error = error.description;
            });
          },
        ),
      );
      if (!mounted) return;
      setState(() {
        _controller = controller;
        _ready = true;
      });

      final html = widget.html;
      if (html != null && html.isNotEmpty) {
        await controller.loadHtmlString(html);
        return;
      }
      final url = widget.url;
      if (url != null && url.isNotEmpty) {
        await wv.loadUrl(controller, url, headers: widget.headers);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    }
  }

  Future<void> _updateNavState() async {
    final controller = _controller;
    if (controller == null || !mounted) return;
    try {
      final back = await controller.canGoBack();
      final forward = await controller.canGoForward();
      if (!mounted) return;
      setState(() {
        _canGoBack = back;
        _canGoForward = forward;
      });
    } catch (_) {}
  }

  /// scheme 分流：下载 / legado 导入 / 其它应用外跳，与全屏浏览器一致。
  Future<NavigationDecision> _handleNavigationRequest(
    NavigationRequest request,
  ) async {
    if (!wv.shouldHandleNavigationRequest(request)) {
      return NavigationDecision.navigate;
    }
    if (wv.isLikelyDownloadUrl(request.url)) {
      _showJumpConfirmSnackBar(request.url, download: true);
      return NavigationDecision.prevent;
    }
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.navigate;
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'http' || scheme == 'https') {
      return NavigationDecision.navigate;
    }
    if (isInternalScheme(scheme)) {
      if (mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => OnLineImportActivity(url: request.url),
          ),
        );
      }
      return NavigationDecision.prevent;
    }
    _showJumpConfirmSnackBar(request.url);
    return NavigationDecision.prevent;
  }

  void _showJumpConfirmSnackBar(String url, {bool download = false}) {
    if (!mounted) return;
    AppToast.showActionContext(
      context,
      message: download
          ? '${'download'.getString(context)}: ${Uri.tryParse(url)?.pathSegments.lastOrNull ?? url}'
          : 'jump_to_other_app'.getString(context),
      actionLabel: 'confirm'.getString(context),
      duration: const Duration(seconds: 10),
      onAction: () async {
        final uri = Uri.tryParse(url);
        if (uri == null) return;
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
    );
  }

  Future<void> _goBack() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      if (await controller.canGoBack()) {
        await controller.goBack();
        await _updateNavState();
      }
    } catch (_) {}
  }

  Future<void> _goForward() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      if (await controller.canGoForward()) {
        await controller.goForward();
        await _updateNavState();
      }
    } catch (_) {}
  }

  Future<void> _applyUserAgentAndReload() async {
    final controller = _controller;
    if (controller == null) return;
    await controller.setUserAgent(AppConfig.instance.browserUserAgent);
    await _reload();
  }

  Future<void> _reload() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      if (_currentUrl.isNotEmpty) {
        await wv.loadUrl(controller, _currentUrl, headers: widget.headers);
      } else {
        await controller.reload();
      }
    } catch (_) {}
  }

  Future<void> _stopLoading() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.stopLoading();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _chromeProgress.value = 1;
    });
  }

  Future<void> _navigateTo(String value) async {
    final controller = _controller;
    if (controller == null) return;
    var url = value.trim();
    if (url.isEmpty) return;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    await wv.loadUrl(controller, url, headers: widget.headers);
  }

  Future<void> _copyUrl() async {
    final url = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
    if (url == null || url.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    AppToast.showMessage('copied_to_clipboard'.getString(context));
  }

  Future<void> _share() async {
    final url = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
    if (url == null || url.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(text: url, subject: widget.title),
    );
  }

  Future<void> _openExternal() async {
    final url = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null || !await canLaunchUrl(uri)) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return KeyboardActions(
      enabled: true,
      child: Column(
        children: [
          // 拖动条
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            children: [
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.title ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
                tooltip: 'close'.getString(context),
              ),
            ],
          ),
          Expanded(child: _buildBody()),
          BrowserChromeBar(
            url: _currentUrl,
            canGoBack: _canGoBack,
            canGoForward: _canGoForward,
            isLoading: _isLoading,
            progress: _chromeProgress,
            onBack: _goBack,
            onForward: _goForward,
            onReload: _reload,
            onStop: _stopLoading,
            onCopy: _copyUrl,
            onShare: _share,
            onOpenExternal: _openExternal,
            onUrlSubmitted: _navigateTo,
            onUserAgentModeChanged: (_) =>
                unawaited(_applyUserAgentAndReload()),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  setState(() {
                    _error = null;
                    _ready = false;
                  });
                  unawaited(_init());
                },
                child: Text('retry'.getString(context)),
              ),
            ],
          ),
        ),
      );
    }
    if (!_ready || _controller == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return WebViewWidget(controller: _controller!);
  }
}
