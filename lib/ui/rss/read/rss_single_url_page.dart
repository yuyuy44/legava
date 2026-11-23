/// 单 URL 订阅源（`RssSource.singleUrl == true`）的浏览页
///
/// 对应上游 `ReadRssActivity` 的 singleUrl 模式：这类源没有分类、也没有列表
/// 规则，打开时直接把地址当网页显示，而不是走「解析文章列表 → 正文」。
///
/// **界面与上游 `ReadRssActivity` 对齐**：
/// - 左上角：关闭按钮（对应上游 AppBar leading 的关闭）；
/// - 常驻图标：刷新、分享；
/// - 溢出菜单：登录、在浏览器打开、阅读记录、编辑订阅源、日志；
/// - 底部工具栏：后退 / 前进 / 历史（与 RSS 阅读页一致，刷新见顶部栏）；
/// - 上游的「收藏 / 朗读」依赖 `rssArticle`（单 URL 源没有文章），
///   因此不放，避免出现点击无反应的按钮。
library;

import '../../../helpers/source/source_login_visibility.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:webview_all/webview_all.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/entities/rss_source.dart';
import '../../../utils/app_i18n.dart';
import '../../../utils/app_toast.dart';
import '../../../helpers/webview/webview_utils.dart' as wv;
import '../../../helpers/webview/webview_history.dart';
import '../../about/app_log_dialog.dart';
import '../../login/source_login_activity.dart';
import '../article/read_record_dialog.dart';
import '../article/rss_read_record_navigator.dart';
import '../source/edit/rss_source_edit_activity.dart';
import 'visible_web_view.dart';

class RssSingleUrlPage extends StatefulWidget {
  const RssSingleUrlPage({super.key, required this.source, required this.url});

  final RssSource source;
  final String url;

  @override
  State<RssSingleUrlPage> createState() => _RssSingleUrlPageState();
}

class _RssSingleUrlPageState extends State<RssSingleUrlPage> {
  /// 由 VisibleWebView 回传的控制器（用于导航按钮）
  WebViewController? _controller;

  final _history = WebViewHistoryTracker();
  bool _canGoBack = false;
  bool _canGoForward = false;
  bool _isLoading = true;

  /// 加载进度（0-1）。
  ///
  /// 用 ValueNotifier 而不是 setState：进度事件很密集，重建整个页面（含
  /// WebView）既浪费又容易让 WebView 抖动。
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);

  /// 加载看门狗：部分页面的子资源长期不结束，onPageFinished 可能很久都
  /// 不触发。超过这个时间就收起进度动画，避免界面看起来永远卡在加载。
  static const Duration _loadWatchdogTimeout = Duration(seconds: 20);
  Timer? _loadWatchdog;

  /// 当前页面地址（分享 / 浏览器打开用，跟随重定向后的最终地址）
  String _currentUrl = '';

  /// 底部网址状态栏显示的内容（增强功能，用户要求保留）
  String _statusBarText = '';

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.url;
    _statusBarText = widget.url;
    _startLoadWatchdog();
  }

  @override
  void dispose() {
    _stopLoadWatchdog();
    _progress.dispose();
    super.dispose();
  }

  void _startLoadWatchdog() {
    _stopLoadWatchdog();
    _loadWatchdog = Timer(_loadWatchdogTimeout, () {
      if (!mounted) return;
      setState(() => _isLoading = false);
    });
  }

  void _stopLoadWatchdog() {
    _loadWatchdog?.cancel();
    _loadWatchdog = null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        // 左上角关闭按钮（对应上游 AppBar leading 的关闭）
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'close'.getString(context),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(widget.source.sourceName),
        actions: [
          // 刷新（对应上游 menu_rss_refresh，showAsAction=always）
          // 上游 singleUrl 模式：currentWebView.reload()
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'refresh'.getString(context),
            onPressed: _reload,
          ),
          // 分享（对应上游 menu_share_it，ifRoom）：分享当前网页地址
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'share'.getString(context),
            onPressed: _share,
          ),
          // 溢出菜单（对应上游 showAsAction=never 的各项）
          PopupMenuButton<String>(
            // 必须显式指定：PopupMenuButton 不会继承 AppBar 的 iconTheme，
            // 未设置时图标用默认色（黑），与同排其它按钮（白）不一致。
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            onSelected: _onMenuSelected,
            itemBuilder: (_) => [
              // 对齐上游 ReadRssActivity.onMenuOpened：仅 loginUrl 非空时可见。
              if (hasLoginConfig(widget.source.loginUrl))
                PopupMenuItem(
                  value: 'login',
                  child: Text('login'.getString(context)),
                ),
              PopupMenuItem(
                value: 'browser_open',
                child: Text('open_in_browser'.getString(context)),
              ),
              PopupMenuItem(
                value: 'read_record',
                child: Text('read_record'.getString(context)),
              ),
              PopupMenuItem(
                value: 'edit_source',
                child: Text('edit_source'.getString(context)),
              ),
              PopupMenuItem(
                value: 'log',
                child: Text('log'.getString(context)),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          VisibleWebView(
            initialUrl: widget.url,
            rssSource: widget.source,
            // 单 URL 源对齐上游：http/https 交给 WebView 原生处理，
            // 不在 Dart 侧取消后重放（否则反复进入可能卡在 http 地址）。
            keepNativeNavigation: true,
            onWebViewCreated: _onWebViewCreated,
            onPageStarted: (current) {
              // 与浏览器页一致：记录访问地址并截断前进分支，
              // 否则「历史记录」对话框始终为空。
              _history.onPageStarted(current);
              if (!mounted) return;
              _progress.value = 0;
              _startLoadWatchdog();
              setState(() {
                _isLoading = true;
                _currentUrl = current;
                _statusBarText = current;
              });
            },
            onPageFinished: (current) {
              // 回填历史标题（titleProvider 在 _onWebViewCreated 中设置）
              _history.onPageFinished(current);
              if (!mounted) return;
              _stopLoadWatchdog();
              _progress.value = 1;
              unawaited(_updateNavState());
              setState(() {
                _isLoading = false;
                _currentUrl = current;
                _statusBarText = current;
              });
            },
            // 加载进度（对应原项目 onProgressChanged → progressBar）
            onProgress: (progress) {
              if (!mounted) return;
              _progress.value = progress / 100;
            },
          ),
          // 页面加载进度条（对应原项目 ReadRssActivity 的 progressBar：
          // onProgressChanged 更新，加载完成隐藏）
          if (_isLoading)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ValueListenableBuilder<double>(
                valueListenable: _progress,
                builder: (context, progress, _) => LinearProgressIndicator(
                  // 有真实进度时按进度走，否则 indeterminate
                  value: progress > 0 && progress < 1 ? progress : null,
                  minHeight: 2,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
        ],
      ),
      // 底部：网址状态栏 + 导航工具栏
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 网址状态栏（增强功能：显示当前地址与加载状态，用户要求保留）
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 28),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            color: theme.colorScheme.surfaceContainerHighest,
            child: Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: _isLoading
                      ? ValueListenableBuilder<double>(
                          valueListenable: _progress,
                          builder: (context, progress, _) =>
                              CircularProgressIndicator(
                                value: progress > 0 && progress < 1
                                    ? progress
                                    : null,
                                strokeWidth: 2,
                              ),
                        )
                      : Icon(
                          Icons.link,
                          size: 14,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _statusBarText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          // 导航作为底部工具栏：后退 / 前进 / 历史（与 RSS 阅读页一致）
          // 刷新已由顶部 AppBar 提供，此处不再重复
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(top: BorderSide(color: theme.dividerColor)),
            ),
            child: Row(
              children: [
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'back'.getString(context),
                  onPressed: _canGoBack ? _goBack : null,
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  tooltip: 'forward'.getString(context),
                  onPressed: _canGoForward ? _goGoForward : null,
                ),
                IconButton(
                  icon: const Icon(Icons.history),
                  tooltip: 'history'.getString(context),
                  onPressed: _showHistory,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _onWebViewCreated(WebViewController controller) {
    _controller = controller;

    _history.titleProvider = () => controller.getTitle();
  }

  Future<void> _updateNavState() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      final back = await controller.canGoBack();
      final forward = await controller.canGoForward();
      if (!mounted) return;
      setState(() {
        _canGoBack = back;
        _canGoForward = forward;
      });
    } catch (_) {
      // 控制器已释放时忽略
    }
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

  Future<void> _goGoForward() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      if (await controller.canGoForward()) {
        await controller.goForward();
        await _updateNavState();
      }
    } catch (_) {}
  }

  Future<void> _reload() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      // 对应上游 singleUrl 模式：currentWebView.reload()
      // 不能重新加载 widget.url（可能是 http://），否则会再次触发首屏重定向。
      await wv.withWebViewTimeout(controller.reload(), 'reload');
    } catch (_) {}
  }

  /// 历史记录（自建历史列表，替代旧插件的 getCopyBackForwardList）
  Future<void> _showHistory() async {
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

  /// 分享当前网页地址
  ///
  /// 对应上游 `menu_share_it`：`currentWebView.url?.let { share(it) }`
  /// （单 URL 源没有文章，所以分享的是页面地址本身）。
  Future<void> _share() async {
    final url = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
    if (url.isEmpty) {
      if (mounted) {
        AppToast.show(context, AppI18n.t('url_is_empty'), bottomMargin: 56);
      }
      return;
    }
    await SharePlus.instance.share(
      ShareParams(text: url, subject: widget.source.sourceName),
    );
  }

  /// 溢出菜单（对应上游 onCompatOptionsItemSelected）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'login':
        // 对应上游：startActivity<SourceLoginActivity> { type=rssSource, key=sourceUrl }
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SourceLoginActivity(
              sourceType: 'rssSource',
              sourceKey: widget.source.sourceUrl,
            ),
          ),
        );
      case 'browser_open':
        // 对应上游：currentWebView.url?.let { openUrl(it) }
        await _openExternal();
      case 'read_record':
        // 对应上游 ReadRecordDialog(viewModel.rssSource?.sourceUrl)：
        // 是 RSS 文章阅读记录，不是「我的」页的书籍阅读统计页。
        await showDialog<void>(
          context: context,
          builder: (_) => ReadRecordDialog(
            origin: widget.source.sourceUrl,
            onRecordTap: (record) => openRssReadRecord(context, record),
          ),
        );
      case 'edit_source':
        // 对应上游 editSourceResult.launch { putExtra("sourceUrl", it) }
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                RssSourceEditActivity(sourceUrl: widget.source.sourceUrl),
          ),
        );
      case 'log':
        // 对应上游 showDialogFragment<AppLogDialog>()
        await showDialog<void>(
          context: context,
          builder: (_) => const AppLogDialog(),
        );
    }
  }

  /// 在系统浏览器中打开（对应上游 menu_browser_open / openUrl）
  Future<void> _openExternal() async {
    final target = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
    final uri = Uri.tryParse(target);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
