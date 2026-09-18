/// 通用浏览器页面
///
/// 用于「订阅源 → 浏览器功能区」打开网址（地址栏输入或收藏项）。
///
/// 与 [WebViewVerificationPage] 的区别：后者是书源验证专用（必填
/// sourceKey/sourceName，且含验证/保存逻辑），不适合通用浏览；
/// 本页只做纯粹的网页浏览，仅接收 url。
library;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
// String.getString(context) 扩展由 flutter_localization 提供
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/webview_env.dart';
import 'package:legava/utils/app_i18n.dart';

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
  InAppWebViewController? _controller;
  String? _currentUrl;
  String? _currentTitle;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _currentUrl = _normalize(widget.url);
    _currentTitle = widget.title;
  }

  /// 规范化 URL：缺少 scheme 时补 https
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          existingIndex >= 0
              ? AppI18n.t('removed_from_bookmarks')
              : AppI18n.t('added_to_bookmarks'),
        ),
      ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${AppI18n.t('open_failed')}: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _currentTitle ?? widget.title ?? AppI18n.t('browser'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15),
            ),
            if (_currentUrl != null)
              Text(
                _currentUrl!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: theme.textTheme.bodySmall?.color?.withValues(
                    alpha: 0.6,
                  ),
                ),
              ),
          ],
        ),
        actions: [
          // 收藏（仅影响浏览器功能区的收藏）
          IconButton(
            icon: Icon(
              _isBookmarked ? Icons.star : Icons.star_border,
              color: _isBookmarked ? theme.colorScheme.primary : null,
            ),
            tooltip: _isBookmarked
                ? AppI18n.t('remove_bookmark')
                : AppI18n.t('add_bookmark'),
            onPressed: _toggleBookmark,
          ),
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            tooltip: AppI18n.t('open_in_external_browser'),
            onPressed: _openExternal,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'refresh'.getString(context),
            onPressed: () => _controller?.reload(),
          ),
        ],
      ),
      body: Stack(
        children: [
          InAppWebView(
            webViewEnvironment: WebViewEnv.instance,
            initialUrlRequest: URLRequest(url: WebUri(_normalize(widget.url))),
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              // 关键：开启 useShouldOverrideUrlLoading 必须同时提供
              // shouldOverrideUrlLoading 回调（与 text_dialog.dart、
              // visible_web_view.dart 等其它 WebView 一致）。
              // 只设开关而缺回调会导致导航被吞、最终退回 about:blank。
              useShouldOverrideUrlLoading: true,
              mediaPlaybackRequiresUserGesture: false,
            ),
            // 本页不拦截任何导航，全部交由 WebView 正常加载
            shouldOverrideUrlLoading: (controller, navigationAction) async =>
                NavigationActionPolicy.ALLOW,
            // SSL 证书处理：与 RSS 可见 WebView(visible_web_view.dart) 对齐。
            // 某些网络环境（代理/证书拦截）下证书不受信任，不作处理会导致
            // WebView 拒绝加载并退回 about:blank。
            onReceivedServerTrustAuthRequest: (controller, challenge) async =>
                ServerTrustAuthResponse(
                  action: ServerTrustAuthResponseAction.PROCEED,
                ),
            onWebViewCreated: (controller) => _controller = controller,
            onLoadStart: (controller, url) {
              if (!mounted) return;
              setState(() {
                _isLoading = true;
                _errorMessage = null;
                _currentUrl = url?.toString() ?? _currentUrl;
              });
            },
            onLoadStop: (controller, url) {
              // 注意：getTitle() 可能抛异常（如平台不支持），此前直接 await
              // 会跳过 setState，导致 _isLoading 永远为 true（表现为一直加载）。
              // 故先无条件结束加载态，标题再单独异步获取。
              if (mounted) {
                setState(() {
                  _isLoading = false;
                  _currentUrl = url?.toString() ?? _currentUrl;
                });
              }
              controller
                  .getTitle()
                  .then((title) {
                    if (mounted && title != null && title.isNotEmpty) {
                      setState(() => _currentTitle = title);
                    }
                  })
                  .catchError((_) {});
            },
            onReceivedError: (controller, request, error) {
              if (!mounted) return;
              setState(() {
                _isLoading = false;
                _errorMessage = error.description;
              });
            },
          ),
          if (_isLoading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (_errorMessage != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 40),
                    const SizedBox(height: 12),
                    Text(
                      _errorMessage!,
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
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
