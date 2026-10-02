/// 章节 WebView 页面
///
/// 用于在应用内打开章节的原始网页
///
/// 对应原项目: io.legado.app.ui.browser.WebViewActivity
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/utils/network_utils.dart';
import 'package:legava/utils/app_toast.dart';
import 'package:legava/models/download.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';
import 'package:legava/helpers/webview_env.dart';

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
  // 进度条改用 ValueNotifier 局部重建（对应原项目 ProgressBar 视图直接更新，
  // 避免 onProgressChanged 高频 setState 重建整个 Scaffold + InAppWebView）
  final ValueNotifier<double> _progressNotifier = ValueNotifier<double>(0);
  String _currentUrl = '';

  @override
  void initState() {
    super.initState();
    // 在加载 URL 前注入 Cookie（对应原项目 CookieManager.applyToWebView）
    unawaited(_applyCookiesToWebView(widget.url));
  }

  @override
  void dispose() {
    // 不调用 _controller.dispose()：控制器由 InAppWebView 组件创建并持有，
    // 组件销毁时插件已将其释放；本方法在其之后执行，再释放就是
    // use-after-dispose，Windows 端会抛
    // "A WindowsInAppWebViewController was used after being disposed"。
    _controller = null;
    _progressNotifier.dispose();
    super.dispose();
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

  /// 显示浏览历史，点击可跳转到对应条目
  Future<void> _showHistory(BuildContext context) async {
    final controller = _controller;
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
          InAppWebView(
            webViewEnvironment: WebViewEnv.instance,
            initialUrlRequest: URLRequest(url: WebUri(widget.url)),
            initialSettings: InAppWebViewSettings(
              useShouldOverrideUrlLoading: true,
              mediaPlaybackRequiresUserGesture: false,
              allowsInlineMediaPlayback: true,
              iframeAllow: "camera; microphone",
              iframeAllowFullscreen: true,
              // 必须开启并配合 onDownloadStartRequest：否则点击网页中的下载
              // 链接时 WebView 会当作普通导航加载，显示「无法访问此页面」。
              useOnDownloadStart: true,
            ),
            onWebViewCreated: (controller) {
              _controller = controller;
            },
            onLoadStart: (controller, url) {
              // _currentUrl 仅在按钮 onPressed 中读取，无需 setState 重建
              _currentUrl = url?.toString() ?? '';
            },
            onLoadStop: (controller, url) async {
              _progressNotifier.value = 100;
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
              _progressNotifier.value = progress / 100;
              // 加载完成后刷新「后退/前进」可用性，使按钮正确启用或置灰
              if (progress >= 100) unawaited(_updateNavState());
            },
            // 下载网页中的资源（对应原项目 setDownloadListener）
            onDownloadStartRequest: (controller, request) async {
              final downloadUrl = request.url.toString();
              if (!mounted) return;
              final fileName =
                  Uri.tryParse(downloadUrl)?.pathSegments.lastOrNull ??
                  downloadUrl;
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
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    }
                  } catch (e) {
                    AppLog().put('ChapterWebViewPage: 打开外部链接失败: $e');
                  }
                  return NavigationActionPolicy.CANCEL;
                }
                // _currentUrl 仅在按钮 onPressed 中读取，无需 setState 重建
                _currentUrl = url.toString();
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
          // 进度条（ValueListenableBuilder 仅重建进度条，避免重建 InAppWebView）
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
