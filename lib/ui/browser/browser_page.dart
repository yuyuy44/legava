/// 通用浏览器页面
///
/// 用于「订阅源 → 浏览器功能区」打开网址（地址栏输入或收藏项）。
///
/// 与 [WebViewVerificationPage] 的区别：后者是书源验证专用（必填
/// sourceKey/sourceName，且含验证/保存逻辑），不适合通用浏览；
/// 本页只做纯粹的网页浏览，仅接收 url。
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
// String.getString(context) 扩展由 flutter_localization 提供
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/webview_env.dart';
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
  InAppWebViewController? _controller;
  String? _currentUrl;
  String? _currentTitle;
  bool _isLoading = true;
  String? _errorMessage;

  /// 是否可后退 / 前进（用于禁用左下角导航按钮，而不是点击后才提示）
  bool _canGoBack = false;
  bool _canGoForward = false;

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

  /// 底部导航工具栏：后退 / 前进 / 历史记录
  ///
  /// 作为 Scaffold 的 bottomNavigationBar，占据独立空间（内容区自动上移），
  /// 比悬浮按钮更整洁，也不会遮挡网页内容。按钮靠左排列。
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
            tooltip: AppI18n.t('prev_page'),
            onPressed: _canGoBack ? _goBack : null,
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward),
            tooltip: AppI18n.t('next_page'),
            onPressed: _canGoForward ? _goForward : null,
          ),
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: AppI18n.t('history'),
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
        title: Text(AppI18n.t('history')),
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
            child: Text(AppI18n.t('close')),
          ),
        ],
      ),
    );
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
              // 关键：开启 useShouldOverrideUrlLoading 必须同时提供
              // shouldOverrideUrlLoading 回调（与 text_dialog.dart、
              // visible_web_view.dart 等其它 WebView 一致）。
              // 只设开关而缺回调会导致导航被吞、最终退回 about:blank。
              useShouldOverrideUrlLoading: true,
              mediaPlaybackRequiresUserGesture: false,
              // 必须开启并配合 onDownloadStartRequest：否则点击网页中的下载
              // 链接时，WebView 会把它当作普通导航去加载，最终显示
              // 「无法访问此页面」而不是触发下载。
              useOnDownloadStart: true,
            ),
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
            },
            // 拦截非 http/https 协议（如 weixin://、alipay://、market:// 等
            // 可跳转其他 App 的链接）。
            //
            // 此前本页一律 ALLOW，WebView 会尝试加载这些协议并失败，触发
            // onReceivedError，进而在页面上叠一层**透明且无法关闭**的错误提示
            // （该层只在下次 onLoadStart 才清除，因此会一直卡在最上方）。
            // 现与 web_view_activity.dart 对齐：交由外部处理并 CANCEL。
            shouldOverrideUrlLoading: (controller, navigationAction) async {
              final url = navigationAction.request.url;
              if (url == null) return NavigationActionPolicy.ALLOW;
              final scheme = url.scheme.toLowerCase();
              if (scheme == 'http' || scheme == 'https') {
                return NavigationActionPolicy.ALLOW;
              }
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
              if (mounted) {
                _showJumpConfirmSnackBar(url.toString());
              }
              return NavigationActionPolicy.CANCEL;
            },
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
              // 页面加载完成后刷新「后退/前进」可用性，使按钮正确启用或置灰
              unawaited(_updateNavState());
              // 注意：getTitle() 可能抛异常（如平台不支持），此前直接 await
              // 会跳过 setState，导致 _isLoading 永远为 true（表现为一直加载）。
              // 故先无条件结束加载态，标题再单独异步获取。
              if (mounted) {
                setState(() {
                  _isLoading = false;
                  _currentUrl = url?.toString() ?? _currentUrl;
                });
              }
              unawaited(
                controller
                    .getTitle()
                    .then((title) {
                      if (mounted && title != null && title.isNotEmpty) {
                        setState(() => _currentTitle = title);
                      }
                    })
                    .catchError((_) {}),
              );
            },
            onReceivedError: (controller, request, error) {
              if (!mounted) return;
              // 只对主框架（网页文档本身）显示错误层。
              //
              // 图片、脚本、接口等子资源失败不应打扰用户：Android WebView 上
              // 常见 net::ERR_BLOCKED_BY_ORB（Opaque Response Blocking ——
              // Chrome 对 no-cors 且响应带 nosniff、MIME 又非可渲染类型时
              // 的拦截），这类错误几乎每次点击链接都会触发。此前不加区分，
              // 导致「用外部浏览器打开」频繁弹出，实际页面本身是好的。
              if (request.isForMainFrame != true) {
                return;
              }
              setState(() {
                _isLoading = false;
                _errorMessage = error.description;
              });
            },
          ),
          // 导航按钮组已改为底部工具栏（Scaffold.bottomNavigationBar），
          // 不再悬浮在内容之上：悬浮既遮挡内容，又要为避开 SnackBar 而
          // 抬得很高，观感不佳。作为独立工具栏时内容区自动上移，不重叠。
          if (_isLoading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 2),
            ),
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
      bottomNavigationBar: _buildNavToolbar(context),
    );
  }
}
