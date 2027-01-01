/// RSS 阅读主页面 - 对应原项目的 ReadRssActivity.kt
library;

import 'package:legava/helpers/ui/ios_back_gesture.dart';

import 'dart:async';

import '../../../helpers/http/unified_http.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import 'package:keyboard_actions/keyboard_actions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_all/webview_all.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:legava/helpers/source/source_login_visibility.dart';
import 'package:legava/utils/i18n_format_extension.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/services/download_service.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/rss/favorites/rss_favorites_dialog.dart';
import 'package:legava/ui/rss/article/read_record_dialog.dart';
import 'package:legava/ui/rss/article/rss_read_record_navigator.dart';
import 'package:legava/ui/rss/source/edit/rss_source_edit_activity.dart';
import 'package:legava/ui/about/app_log_dialog.dart';
import 'package:legava/helpers/webview/webview_utils.dart' as wv;
import 'package:legava/helpers/webview/webview_history.dart';
import 'package:legava/ui/rss/read/read_rss_view_model.dart';
import 'package:legava/ui/rss/read/rss_webview_java_bridge.dart';
import 'package:legava/ui/rss/read/visible_web_view.dart';
import 'package:legava/ui/video/video_player_activity.dart';
import 'package:legava/ui/widget/browser/browser_chrome_bar.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/network_utils.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/utils/app_toast.dart';
import 'package:legava/helpers/download_path_helper.dart';

/// RSS 阅读主页面
class ReadRssActivity extends ConsumerStatefulWidget {
  final String origin;
  final String? link;
  final String? title;

  /// 启动页 HTML（对应上游 `ReadRssActivity` 的 `startHtml` extra）
  ///
  /// 由 `RssSource.startHtml` 求值得到（可为 `@js:` / `<js>` 脚本），
  /// 传入时直接渲染该页面，不再请求正文。
  final String? startHtml;

  const ReadRssActivity({
    super.key,
    required this.origin,
    this.link,
    this.title,
    this.startHtml,
  });

  @override
  ConsumerState<ReadRssActivity> createState() => _ReadRssActivityState();
}

class _ReadRssActivityState extends ConsumerState<ReadRssActivity>
    implements RssFavoritesDialogCallback {
  /// WebView 控制器（用于返回键处理）
  WebViewController? _webViewController;

  /// 浏览历史（webview_all 不提供历史列表，页面侧自建）
  final _history = WebViewHistoryTracker();

  /// 正文控制器是否已开始初始化（build 中只触发一次）
  bool _contentInitStarted = false;

  /// 正文 WebView 的 `java` 桥（对应上游 addJavascriptInterface(.., "java")）
  RssWebViewJavaBridge? _javaBridge;

  /// 页面标题（对应原项目 onPageFinished 中更新标题）
  String? _pageTitle;

  /// 当前页面地址（地址栏/分享/复制使用）
  String? _currentUrl;

  /// 页面加载进度（对应原项目 progressBar，0-100，100时隐藏）
  ///
  /// 用 ValueNotifier 而不是 setState：进度事件很密集，重建整个页面（含
  /// AppBar、工具栏和 WebView）既浪费又容易让 WebView 抖动。
  final ValueNotifier<int> _loadingProgress = ValueNotifier<int>(0);

  /// 导航兜底定时器（详见 BrowserPage 同名逻辑）
  ///
  /// `target="_blank"` 链接在 Windows 上被插件改为同窗导航时，WebView2 会
  /// 静默丢弃「取消-恢复」后的那次导航，导致首次点击不跳转。允许导航后若
  /// 迟迟没有 onPageStarted，主动重新加载一次。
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
      final controller = _webViewController;
      if (controller == null) return;
      AppLog().put('RSS 阅读页: 导航未启动，重试加载 $url');
      unawaited(wv.loadUrl(controller, url));
    });
  }

  void _cancelNavigationFallback() {
    _navigationFallbackTimer?.cancel();
    _navigationFallbackTimer = null;
    _pendingNavigationUrl = null;
  }

  /// 获取订阅源（对应原项目 Line 95-97）
  RssSource? getSource() {
    return ref
        .read(readRssViewModelProvider(widget.origin, widget.link).notifier)
        .rssSource;
  }

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.link;

    // 初始化数据。
    //
    // provider 已改为 family（以 origin + link 为 key），每篇文章都有独立
    // 实例与 state，不存在"残留上一篇"的问题，因此无需再手动重置，
    // 也不必用额外标志去推迟 WebView 的创建。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref
            .read(readRssViewModelProvider(widget.origin, widget.link).notifier)
            .initData(title: widget.title, startHtml: widget.startHtml),
      );
    });
  }

  @override
  void dispose() {
    // 不能调用 _webViewController.dispose()。
    //
    // 控制器由 InAppWebView 组件创建并持有：路由 pop 时框架先销毁该组件、
    // 插件随即释放控制器，而本方法在其**之后**执行，再调 dispose() 就是对
    // 已释放对象的使用 —— 抛
    // "A WindowsInAppWebViewController was used after being disposed"，
    // 并导致界面卡死。这里只丢弃引用，释放交给插件。
    _webViewController = null;
    _navigationFallbackTimer?.cancel();
    _loadingProgress.dispose();
    super.dispose();
  }

  /// 显示收藏对话框
  void _showFavoriteDialog() {
    final notifier = ref.read(
      readRssViewModelProvider(widget.origin, widget.link).notifier,
    );
    final article = notifier.rssArticle;

    if (article == null) return;

    unawaited(
      showDialog(
        context: context,
        builder: (context) => RssFavoritesDialog(
          title: article.title,
          group: article.group,
          callback: this,
        ),
      ),
    );
  }

  @override
  void updateFavorite(String? title, String? group) {
    // 更新收藏（对应原项目 Line 189-199）
    final notifier = ref.read(
      readRssViewModelProvider(widget.origin, widget.link).notifier,
    );
    final article = notifier.rssArticle;

    if (article != null) {
      // 更新标题和分组
      if (title != null) {
        article.title = title;
      }
      if (group != null) {
        article.group = group;
      }
    }

    // 调用 ViewModel 更新收藏
    unawaited(notifier.updateFavorite());
  }

  @override
  void deleteFavorite() {
    unawaited(
      ref
          .read(readRssViewModelProvider(widget.origin, widget.link).notifier)
          .delFavorite(),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 仅订阅 body 所需字段（content / url），避免 isStarred/isTtsPlaying 变化触发 WebView 重建
    final content = ref.watch(
      readRssViewModelProvider(
        widget.origin,
        widget.link,
      ).select((s) => s.content),
    );
    final url = ref.watch(
      readRssViewModelProvider(widget.origin, widget.link).select((s) => s.url),
    );
    final notifier = ref.read(
      readRssViewModelProvider(widget.origin, widget.link).notifier,
    );

    return KeyboardActions(
      enabled: true,
      child: PopScope(
        // 对应原项目 onBackPressedDispatcher.addCallback（修复4: 返回键处理）
        canPop: allowIosSystemBack(false),
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          // 提前捕获 Navigator，避免异步安全问题
          final navigator = Navigator.of(context);
          // 检查 WebView 是否可以返回（对应原项目 Line 108-118）
          //
          // 必须先判 mounted 再访问控制器，并吞掉其异常：
          // 组件销毁后控制器即被插件释放，此时调用会抛
          // "WindowsInAppWebViewController was used after being disposed"。
          if (mounted && _webViewController != null) {
            try {
              final canGoBack = await _webViewController!.canGoBack();
              if (canGoBack) {
                unawaited(_webViewController!.goBack());
                return;
              }
            } catch (_) {
              // 控制器已释放，按“不可回退”处理，继续退出页面
            }
          }
          if (!mounted) return;
          navigator.pop(result);
        },
        child: Scaffold(
          appBar: AppBar(
            // 对应原项目 onPageFinished 中更新标题（修复6: 页面标题同步）
            title: Text(
              _pageTitle ?? widget.title ?? 'rss_read'.getString(context),
            ),
            // 关闭按钮固定在左上角（替代默认的返回箭头）：
            // 页面内的前进/后退移至左下角按钮组，与浏览器页统一。
            leading: IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'close'.getString(context),
              onPressed: () => Navigator.of(context).pop(),
            ),
            actions: [
              // 刷新按钮（对应原项目 menu_rss_refresh, showAsAction="always"）
              // 原项目逻辑：refresh { webView.reload() }，即使有内容也会 reload WebView
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: () async {
                  // 对应原项目 viewModel.refresh { binding.webView.reload() }
                  // 有内容时直接 reload WebView，无内容时先加载内容再 reload
                  if (_webViewController != null) {
                    unawaited(_webViewController!.reload());
                  }
                  unawaited(notifier.refresh());
                },
                tooltip: 'refresh'.getString(context),
              ),
              // 收藏按钮与朗读按钮：通过 Consumer 仅订阅 isStarred/isTtsPlaying，
              // 这些字段变化时不触发 body WebView 重建
              Consumer(
                builder: (context, ref, _) {
                  final isStarred = ref.watch(
                    readRssViewModelProvider(
                      widget.origin,
                      widget.link,
                    ).select((s) => s.isStarred),
                  );
                  final isTtsPlaying = ref.watch(
                    readRssViewModelProvider(
                      widget.origin,
                      widget.link,
                    ).select((s) => s.isTtsPlaying),
                  );
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 收藏按钮（对应原项目 menu_rss_star, showAsAction="always"）
                      // 原项目行为：点击总是先 addFavorite() 再弹对话框，图标用 primaryTextColor 着色
                      IconButton(
                        icon: Icon(isStarred ? Icons.star : Icons.star_border),
                        onPressed: () {
                          // 对应原项目：总是先 addFavorite 再弹配置对话框
                          unawaited(notifier.addFavorite());
                          _showFavoriteDialog();
                        },
                        // tooltip 对齐原项目 ReadRssActivity.kt:323,326:
                        //   已收藏: R.string.in_favorites = "已收藏"
                        //   未收藏: R.string.out_favorites = "未收藏"
                        tooltip: isStarred
                            ? 'in_favorites'.getString(context)
                            : 'out_favorites'.getString(context),
                      ),
                      // 朗读按钮（对应原项目 menu_aloud, showAsAction="ifRoom"）
                      IconButton(
                        icon: Icon(isTtsPlaying ? Icons.stop : Icons.volume_up),
                        onPressed: () => _startTtsFromWebView(
                          notifier,
                          isTtsPlaying,
                          content,
                        ),
                        // tooltip 对齐原项目 ReadRssActivity.kt:335,338:
                        //   播放中: R.string.aloud_stop = "朗读停止"
                        //   未播放: R.string.read_aloud = "朗读"
                        tooltip: isTtsPlaying
                            ? 'aloud_stop'.getString(context)
                            : 'read_aloud'.getString(context),
                      ),
                    ],
                  );
                },
              ),
              // 分享按钮（对应原项目 menu_share_it, showAsAction="ifRoom"）
              // 原项目逻辑：优先取 binding.webView.url，再取 rssArticle?.link
              IconButton(
                icon: const Icon(Icons.share),
                onPressed: () async {
                  // 提前捕获本地化字符串，避免 async 后使用 BuildContext
                  final shareSubject =
                      widget.title ?? 'rss_article'.getString(context);
                  final nullUrlMsg = 'null_url'.getString(context);
                  // 对应原项目 Line 168-174：优先取 WebView 当前 URL
                  String? shareUrl;
                  if (_webViewController != null) {
                    try {
                      final currentUrl = await _webViewController!.currentUrl();
                      shareUrl = currentUrl?.toString();
                    } catch (_) {}
                  }
                  if (!mounted) return;
                  shareUrl ??= notifier.rssArticle?.link ?? url;

                  if (shareUrl != null && shareUrl.isNotEmpty) {
                    await SharePlus.instance.share(
                      ShareParams(text: shareUrl, subject: shareSubject),
                    );
                  } else {
                    AppToast.show(this.context, nullUrlMsg, bottomMargin: 56);
                  }
                },
                tooltip: 'share'.getString(context),
              ),
              // 更多菜单（对应原项目 showAsAction="never" 的菜单项）
              PopupMenuButton<String>(
                // 必须显式指定：PopupMenuButton 不会继承 AppBar 的 iconTheme，
                // 未设置时图标用默认色（黑），与同排其它按钮（白）不一致。
                iconColor: Theme.of(context).appBarTheme.foregroundColor,
                itemBuilder: (context) => [
                  // 阅读记录（对应上游 ReadRssActivity.kt:315，按当前源筛选）
                  PopupMenuItem(
                    value: 'read_record',
                    child: Text('read_record'.getString(context)),
                  ),
                  // 编辑源（对应上游 Line 309-313）
                  if (getSource()?.sourceUrl.isNotEmpty == true)
                    PopupMenuItem(
                      value: 'edit_source',
                      child: Text('edit_source'.getString(context)),
                    ),
                  // 日志（对应上游 Line 314）
                  PopupMenuItem(
                    value: 'log',
                    child: Text('log'.getString(context)),
                  ),
                  // 浏览器打开（对应原项目 Line 164-167）
                  PopupMenuItem(
                    value: 'open_in_browser',
                    child: Text('open_in_browser'.getString(context)),
                  ),
                  // 登录（对应原项目 Line 178-180）
                  if (hasLoginConfig(getSource()?.loginUrl))
                    PopupMenuItem(
                      value: 'login',
                      child: Text('login'.getString(context)),
                    ),
                ],
                onSelected: (value) async {
                  switch (value) {
                    case 'read_record':
                      await showDialog<void>(
                        context: context,
                        builder: (_) => ReadRecordDialog(
                          origin: getSource()?.sourceUrl ?? '',
                          onRecordTap: (record) =>
                              openRssReadRecord(context, record),
                        ),
                      );
                      break;
                    case 'edit_source':
                      final sourceUrl = getSource()?.sourceUrl;
                      if (sourceUrl != null &&
                          sourceUrl.isNotEmpty &&
                          mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                RssSourceEditActivity(sourceUrl: sourceUrl),
                          ),
                        );
                      }
                      break;
                    case 'log':
                      await showDialog<void>(
                        context: context,
                        builder: (_) => const AppLogDialog(),
                      );
                      break;
                    case 'open_in_browser':
                      // 浏览器打开（对应原项目 Line 164-167）
                      // 原项目逻辑：优先取 binding.webView.url
                      String? openUrl;
                      if (_webViewController != null) {
                        try {
                          final currentUrl = await _webViewController!
                              .currentUrl();
                          openUrl = currentUrl?.toString();
                        } catch (_) {}
                      }
                      if (!mounted) return;
                      openUrl ??= notifier.rssArticle?.link ?? url;
                      final messenger = ScaffoldMessenger.of(this.context);
                      if (openUrl != null && openUrl.isNotEmpty) {
                        final uri = Uri.tryParse(openUrl);
                        if (uri != null && await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        } else {
                          if (!mounted) return;
                          // 对齐原项目 ContextExtensions.kt:354:
                          //   toastOnUi(e.localizedMessage ?: "open url error")
                          AppToast.showMessenger(
                            messenger,
                            AppI18n.t('open_url_error'),
                            bottomMargin: 56,
                          );
                        }
                      } else {
                        if (!mounted) return;
                        // 对齐原项目 ReadRssActivity.kt:184: toastOnUi("url null")
                        AppToast.showMessenger(
                          messenger,
                          AppI18n.t('url_is_empty'),
                          bottomMargin: 56,
                        );
                      }
                      break;
                    case 'login':
                      // 登录（对应原项目 Line 177-179: startActivity<SourceLoginActivity>）
                      final rssSource = getSource();
                      if (rssSource != null && rssSource.sourceUrl.isNotEmpty) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SourceLoginActivity(
                              sourceType: 'rssSource',
                              sourceKey: rssSource.sourceUrl,
                            ),
                          ),
                        );
                      }
                      break;
                  }
                },
              ),
            ],
          ),
          body: Stack(
            children: [
              // 内容区域（对应原项目 Line 368-392）
              //
              // provider 已改为 family，state 按文章隔离，不会残留上一篇的
              // url/content，因此无需额外的"数据到位"闸门。
              if (content != null)
                // HTML 内容使用 WebView 渲染（对应原项目使用 WebView 加载 HTML）
                _buildContentWebView(content, notifier)
              else if (url != null)
                // WebView
                //
                // 刻意**不设 key**：按 key 重建会让 Windows 端走
                // InAppWebView 的 dispose/create，实测直接卡死
                //（[WindowsInAppWebViewWidget] calling "dispose"）。
                // 地址变化改由 VisibleWebView 内部 loadUrl 导航，见其
                // didUpdateWidget —— 复用同一个组件，不销毁重建。
                VisibleWebView(
                  initialUrl: url,
                  headers: notifier.headerMap.isNotEmpty
                      ? notifier.headerMap
                      : null,
                  rssSource: getSource(),
                  onWebViewCreated: (controller) {
                    _webViewController = controller;
                    // 历史标题回填依赖 titleProvider；浏览器页设置了它，
                    // 这里之前漏设，导致历史条目只有 URL 没有标题。
                    _history.titleProvider = () => controller.getTitle();
                    // 浏览器页同样注入 java 桥：上游正文页与浏览页是同一个
                    // WebView，`addJavascriptInterface(.., "java")` 对两者都生效。
                    // 这里没有解析后的正文，getString 系列会基于空内容求值。
                    _javaBridge = RssWebViewJavaBridge(
                      controller: controller,
                      source: getSource(),
                      article: notifier.rssArticle,
                      content: '',
                      baseUrl: url,
                      onContentReplaced: (html, newBaseUrl) {
                        final styled = _prepareContentHtml(
                          html,
                          notifier,
                          getSource(),
                        );
                        unawaited(
                          wv.loadHtml(controller, styled, baseUrl: newBaseUrl),
                        );
                      },
                    );
                    unawaited(_javaBridge!.register());
                  },
                  onPageStarted: (_) {
                    if (mounted) _loadingProgress.value = 0;
                  },
                  onProgress: (progress) {
                    if (mounted) _loadingProgress.value = progress;
                  },
                  onPageFinished: (pageUrl) {
                    if (mounted) _loadingProgress.value = 100;
                    unawaited(_updatePageTitle());
                    // 页面加载完成后刷新「后退/前进」可用性
                    unawaited(_updateNavState());
                    // 页面 JS 上下文已重置，重新注入 java shim
                    unawaited(
                      _javaBridge?.injectShim() ?? Future<void>.value(),
                    );
                  },
                )
              else
                // 加载中
                const Center(child: CircularProgressIndicator()),
              // 导航按钮组已改为底部工具栏（见 Scaffold.bottomNavigationBar），
              // 不再悬浮在内容之上。
              // 页面加载进度条（对应原项目 progressBar，accentColor 着色，加载完成时隐藏）
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ValueListenableBuilder<int>(
                  valueListenable: _loadingProgress,
                  builder: (context, progress, _) {
                    if (progress <= 0 || progress >= 100) {
                      return const SizedBox.shrink();
                    }
                    return LinearProgressIndicator(
                      value: progress / 100.0,
                      backgroundColor: Colors.transparent,
                      // 对齐原项目 ReadRssActivity.kt:221:
                      //   binding.progressBar.fontColor = accentColor
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(ThemeConfig.getAccentColor()),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          // 关闭按钮已移到 AppBar 左上角（leading），
          // 原先右下角的悬浮关闭按钮造成两个「关闭」入口，故删除。
          // 导航作为底部工具栏：占独立空间，内容区自动上移，不遮挡内容。
          bottomNavigationBar: ValueListenableBuilder<int>(
            valueListenable: _loadingProgress,
            builder: (context, progress, _) => BrowserChromeBar(
              url: _currentUrl ?? widget.link ?? '',
              canGoBack: _canGoBack,
              canGoForward: _canGoForward,
              isLoading: progress < 100,
              onBack: _goBack,
              onForward: _goForward,
              onReload: () async {
                await _webViewController?.reload();
                unawaited(
                  ref
                      .read(
                        readRssViewModelProvider(
                          widget.origin,
                          widget.link,
                        ).notifier,
                      )
                      .refresh(),
                );
              },
              onStop: _stopLoading,
              onHistory: () => _showHistory(context),
              onCopy: _copyUrl,
              onUrlSubmitted: _navigateTo,
              onUserAgentModeChanged: (_) =>
                  unawaited(_applyUserAgentAndReload()),
            ),
          ),
        ),
      ),
    );
  }

  /// 从 WebView 提取渲染后的内容进行 TTS 朗读（对应原项目 Line 345-361）
  ///
  /// 原项目逻辑：
  /// 1. binding.webView.evaluateJavascript("document.documentElement.outerHTML")
  /// 2. Jsoup.parse(html).textArray() 提取文本
  /// 3. 使用 TTS 朗读提取的文本
  Future<void> _startTtsFromWebView(
    ReadRssViewModel notifier,
    bool isTtsPlaying,
    String? content,
  ) async {
    // 如果正在朗读，则停止
    if (isTtsPlaying) {
      await notifier.stopReadAloud();
      return;
    }

    // 尝试从 WebView 获取渲染后的 HTML（对应原项目 evaluateJavascript）
    if (_webViewController != null) {
      try {
        final result = await _webViewController!.runJavaScriptReturningResult(
          'document.documentElement.outerHTML',
        );

        if (result is String && result.isNotEmpty) {
          // evaluateJavascript 返回的字符串可能是 JSON 编码的（带引号和转义），
          // 需要解码获取实际 HTML
          String html = result;
          if (html.startsWith('"') && html.endsWith('"')) {
            try {
              html = jsonDecode(html) as String;
            } catch (_) {
              // JSON 解码失败，使用原始字符串
            }
          }

          // 解析 HTML 提取文本（对应原项目 Jsoup.parse(html).textArray()）
          final text = _parseHtmlToText(html);

          if (text.isNotEmpty) {
            await notifier.readAloud(text);
            return;
          }
        }
      } catch (e) {
        AppLog().put('TTS: 从 WebView 提取内容失败: $e');
      }
    }

    // WebView 不可用或提取失败，回退到原始数据
    final articleContent = notifier.rssArticle?.description;
    if (articleContent != null && articleContent.isNotEmpty) {
      await notifier.readAloud(articleContent);
    } else if (content != null && content.isNotEmpty) {
      await notifier.readAloud(content);
    }
    // 原项目无 else 分支提示，朗读失败时静默处理
  }

  /// 解析 HTML 提取纯文本（对应原项目 Jsoup.parse(html).textArray()）
  ///
  /// 剥离 HTML 标签，解码 HTML 实体，返回干净的文本内容
  String _parseHtmlToText(String html) {
    try {
      final document = html_parser.parse(html);
      final body = document.body;
      if (body == null) return '';

      // 收集所有文本节点，按块级元素分段（对应原项目 textArray()）
      final buffer = StringBuffer();
      _extractTextNodes(body, buffer);
      return buffer.toString().trim();
    } catch (e) {
      AppLog().put('HTML 解析失败: $e');
      // 后备方案：正则移除标签
      var text = html.replaceAll(RegExp(r'<[^>]*>'), '');
      text = _decodeHtmlEntities(text);
      return text.trim();
    }
  }

  /// 递归提取 DOM 节点中的文本，块级元素后添加换行（对应原项目 textArray 逻辑）
  void _extractTextNodes(dom.Node node, StringBuffer buffer) {
    // 块级元素标签（对应原项目 Jsoup 块级元素分段行为）
    const blockTags = {
      'p',
      'div',
      'br',
      'h1',
      'h2',
      'h3',
      'h4',
      'h5',
      'h6',
      'li',
      'tr',
      'blockquote',
      'section',
      'article',
      'header',
      'footer',
      'main',
      'aside',
      'nav',
      'details',
      'summary',
    };

    if (node is dom.Text) {
      final text = node.text;
      if (text.isNotEmpty) {
        buffer.write(text);
      }
    } else if (node is dom.Element) {
      final tag = node.localName?.toLowerCase() ?? '';
      final isBlock = blockTags.contains(tag);

      if (tag == 'br') {
        buffer.write('\n');
        return;
      }

      // 块级元素前换行
      if (isBlock && buffer.isNotEmpty && !buffer.toString().endsWith('\n')) {
        buffer.write('\n');
      }

      // 递归处理子节点
      for (final child in node.nodes) {
        _extractTextNodes(child, buffer);
      }

      // 块级元素后换行
      if (isBlock) {
        buffer.write('\n');
      }
    } else {
      // 其他节点类型（如注释等），递归处理子节点
      for (final child in node.nodes) {
        _extractTextNodes(child, buffer);
      }
    }
  }

  /// 解码常见 HTML 实体
  String _decodeHtmlEntities(String text) {
    return text
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ');
  }

  /// 保存图片到下载目录（对应原项目 saveImage Line 265-272）
  Future<void> _saveImage(String webPic) async {
    try {
      final messenger = ScaffoldMessenger.of(context);
      final directory = await DownloadPathHelper.getDownloadDir();

      final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      final filePath = '${directory.path}${Platform.pathSeparator}$fileName';

      // 判断是 URL 还是 Base64 数据（对应原项目 webData2bitmap Line 190-198）
      if (webPic.startsWith('http')) {
        // URL 图片，使用 Dio 下载
        final ok = await UnifiedHttp().download(webPic, filePath);
        if (!ok) debugPrint('保存图片失败: ${UnifiedHttp().lastError}');
      } else if (webPic.startsWith('data:')) {
        // Base64 图片
        final base64Data = webPic.split(',').last;
        final bytes = base64Decode(base64Data);
        final file = File(filePath);
        await file.writeAsBytes(bytes);
      } else {
        if (!mounted) return;
        AppToast.showMessenger(
          messenger,
          'unsupported_image_format'.getString(context),
          bottomMargin: 56,
        );
        return;
      }

      if (!mounted) return;
      AppToast.showMessenger(
        messenger,
        'save_image_success_with_arg'.getStringFormat(context, [fileName]),
        bottomMargin: 56,
      );
    } catch (e) {
      AppLog().put(
        'save_image_failed_with_arg'.getStringFormat(context, ['$e']),
      );
      if (!mounted) return;
      AppToast.show(
        context,
        'save_image_failed_with_arg'.getStringFormat(context, ['$e']),
        bottomMargin: 56,
      );
    }
  }

  /// 长按图片弹出保存选项（由页面脚本通过 `RssImageLongPress` 通道回调）
  ///
  /// webview_all 没有 `onLongPressHitTestResult`，改为注入长按检测脚本，
  /// 把图片地址回传到这里（触摸 600ms / 桌面右键）。
  void _showImageMenu(String imgSrc) {
    if (imgSrc.isEmpty) return;
    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.save),
                // R.string.action_save = "保存"
                title: Text('action_save'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_saveImage(imgSrc));
                },
              ),
              ListTile(
                leading: const Icon(Icons.folder),
                // R.string.select_folder = "选择文件夹"
                title: Text('select_folder'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_selectFolderAndSave(imgSrc));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 选择文件夹并保存图片（对应原项目 selectSaveFolder Line 274-284）
  Future<void> _selectFolderAndSave(String webPic) async {
    // 提前捕获本地化字符串，避免 async 后使用 BuildContext
    final selectFolderLabel = 'select_folder_to_save'.getString(context);
    try {
      // 实际保存位置由 _saveImage 统一走 DownloadPathHelper 解析
      await _saveImage(webPic);
    } catch (e) {
      AppLog().put('$selectFolderLabel: $e');
    }
  }

  /// 更新页面标题（对应原项目 onPageFinished Line 449-462）
  Future<void> _updatePageTitle() async {
    if (_webViewController == null) return;
    try {
      final title = await _webViewController!.getTitle();
      final url = await _webViewController!.currentUrl();
      // 等待期间页面可能已被销毁（onPageFinished 与路由 pop 存在竞态），
      // 此时 setState 会抛 "setState() called after dispose()"
      if (!mounted) return;
      if (title != null &&
          title.isNotEmpty &&
          title != (url?.toString() ?? '') &&
          (url?.toString() ?? '') != 'about:blank' &&
          !(url?.toString() ?? '').contains(title)) {
        setState(() {
          _pageTitle = title;
          if (url != null && url.toString().isNotEmpty) {
            _currentUrl = url.toString();
          }
        });
      } else {
        setState(() {
          _pageTitle = widget.title;
          if (url != null && url.toString().isNotEmpty) {
            _currentUrl = url.toString();
          }
        });
      }
    } catch (e) {
      AppLog().put('获取页面标题失败: $e');
    }
  }

  /// shouldOverrideUrlLoading 完整逻辑（对应原项目 Line 478-519）
  Future<bool> _handleShouldOverrideUrlLoading(
    RssSource? source,
    Uri uri,
  ) async {
    // 提前捕获 Navigator 和 ScaffoldMessenger，避免异步后使用 BuildContext
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // 对应原项目 shouldOverrideUrlLoading JS 规则
    final rule = source?.shouldOverrideUrlLoading;
    if (rule != null && rule.isNotEmpty) {
      try {
        // 对齐上游 ReadRssActivity.kt:873-894：
        //   result.isTrue() → return true（宿主已处理，WebView 不再加载）
        //   否则 → handleCommonSchemes(url)：http/https 继续加载
        //
        // 此前语义是反的：脚本返回 true 反而放行、返回 false/其它反而 CANCEL，
        // 配置了跳转拦截 JS 的源行为全乱。
        //
        // 注：source 是 RssSource 时规则引擎会注入 `java`（RssJsExtensions）
        // 与 `url`（当前地址），与上游 put("java"/"url") 等价。
        final analyzeRule = AnalyzeRule(source: source);
        final result = await analyzeRule.evalJSAsync(
          rule,
          result: uri.toString(),
        );
        if (result == true || result == 'true') {
          return false;
        }
        if (result is String && result.startsWith('http')) {
          final parsedUri = Uri.tryParse(result);
          if (parsedUri != null) {
            await launchUrl(parsedUri, mode: LaunchMode.externalApplication);
          }
          return false;
        }
        // 其余情况交给下面的 scheme 处理（http/https → ALLOW）
      } catch (e) {
        AppLog().put('shouldOverrideUrlLoading error: $e');
      }
    }

    // 对应原项目 Line 500-518: scheme 处理
    final scheme = uri.scheme.toLowerCase();
    switch (scheme) {
      case 'http':
      case 'https':
      case 'jsbridge':
        return true;
      case 'legado':
      case 'yuedu':
      case 'legava':
        // 对应原项目 Line 505-509: 跳转在线导入页面
        if (mounted) {
          navigator.push(
            MaterialPageRoute(
              builder: (context) => OnLineImportActivity(url: uri.toString()),
            ),
          );
        }
        return false;
      default:
        // 对应原项目 Line 512-517:
        //   binding.root.longSnackbar(R.string.jump_to_another_app, R.string.confirm) {
        //     openUrl(url)
        //   }
        // 使用 SnackBar + action 替代 AlertDialog，对齐原项目 longSnackbar 行为
        if (mounted) {
          AppToast.showActionMessenger(
            messenger,
            message: '${'jump_to_another_app'.getString(context)}\n$uri',
            actionLabel: 'confirm'.getString(context),
            duration: const Duration(seconds: 10),
            bottomMargin: 56,
            onAction: () async {
              final parsedUri = Uri.tryParse(uri.toString());
              if (parsedUri != null) {
                await launchUrl(
                  parsedUri,
                  mode: LaunchMode.externalApplication,
                );
              }
            },
          );
        }
        return false;
    }
  }

  /// 是否可后退 / 前进（用于禁用左下角导航按钮，而不是点击后才提示）
  bool _canGoBack = false;
  bool _canGoForward = false;

  /// 刷新导航按钮可用状态
  Future<void> _updateNavState() async {
    final controller = _webViewController;
    if (controller == null) return;
    bool back = false;
    bool forward = false;
    try {
      // 控制器可能已被释放（onPageFinished 与路由 pop 存在竞态），
      // 调用会抛 use-after-dispose，不能让它冒泡
      back = await controller.canGoBack();
      forward = await controller.canGoForward();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _canGoBack = back;
      _canGoForward = forward;
    });
  }

  /// 返回上一页（仅回退 WebView 历史，不退出页面）
  ///
  /// 与「关闭」区分：关闭是完全退出页面，不回退历史。
  Future<void> _goBack() async {
    final controller = _webViewController;
    if (controller == null) return;
    try {
      // 控制器可能已被释放，调用会抛 use-after-dispose
      if (await controller.canGoBack()) {
        await controller.goBack();
        await _updateNavState();
      }
    } catch (_) {
      // 已释放，忽略
    }
  }

  /// 切换移动/桌面 UA 后立刻重载当前 WebView，避免底栏菜单点了没反应。
  Future<void> _applyUserAgentAndReload() async {
    final controller = _webViewController;
    if (controller == null) return;
    try {
      await wv.withWebViewTimeout(
        controller.setUserAgent(AppConfig.instance.browserUserAgent),
        'setUserAgent',
      );
      await wv.withWebViewTimeout(controller.reload(), 'reload');
    } catch (e) {
      AppLog().put('RSS 阅读页切换 UA 失败', error: e);
    }
  }

  /// 停止加载（真实浏览器的刷新/停止切换）
  Future<void> _stopLoading() async {
    final controller = _webViewController;
    if (controller == null) return;
    try {
      await controller.stopLoading();
    } catch (_) {}
    if (!mounted) return;
    _loadingProgress.value = 100;
  }

  /// 在地址栏输入新地址后，直接让 WebView 导航过去
  Future<void> _navigateTo(String value) async {
    final controller = _webViewController;
    if (controller == null) return;
    final url = value.trim();
    if (url.isEmpty) return;
    final normalized = url.startsWith('http://') || url.startsWith('https://')
        ? url
        : 'https://$url';
    await wv.loadUrl(controller, normalized);
  }

  Future<void> _copyUrl() async {
    final url = _currentUrl ?? widget.link;
    if (url == null || url.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      AppToast.show(context, AppI18n.t('copied_to_clipboard'));
    }
  }

  /// 前进（仅前进 WebView 历史，不退出页面）
  Future<void> _goForward() async {
    final controller = _webViewController;
    if (controller == null) return;
    try {
      // 控制器可能已被释放，调用会抛 use-after-dispose
      if (await controller.canGoForward()) {
        await controller.goForward();
        await _updateNavState();
      }
    } catch (_) {
      // 已释放，忽略
    }
  }

  /// 在 HTML 中注入 base 标签（`<base href>`）
  ///
  /// data: URI 加载时不携带 baseUrl，若不注入，正文里的相对路径资源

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
      AppLog().put('RSS 阅读页注入 Cookie 失败', error: e);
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

  /// 正文 HTML 预处理：加样式 + 内联 java 桥 / preloadJs
  ///
  /// 与上游一致：`preloadJs` 配置了就随文档一起注入（页面脚本执行前
  /// `java` 已可用）；没配置也注入 shim，页面里的源脚本同样能调用。
  String _prepareContentHtml(
    String content,
    ReadRssViewModel notifier,
    RssSource? source,
  ) {
    final styled = notifier.clHtml(content);
    if (source == null) return styled;
    return RssWebViewJavaBridge.injectIntoHtml(
      styled,
      shim: RssWebViewJavaBridge.shimCode(
        tag: source.sourceUrl,
        sourceJson: RssWebViewJavaBridge.sourceJsonOf(source),
      ),
      preloadJs: source.preloadJs,
    );
  }

  /// 构建 HTML 内容 WebView（对应原项目使用 WebView 加载 HTML 内容）
  Widget _buildContentWebView(String content, ReadRssViewModel notifier) {
    final source = notifier.rssSource;
    final styledContent = _prepareContentHtml(content, notifier, source);

    // 判断是否使用 baseUrl 加载（对应原项目 loadWithBaseUrl）
    //
    // 对齐上游 ReadRssActivity.kt:410-416：
    //   baseUrl = 绝对(article.origin, article.link).substringBefore("@js")
    // 即用**文章地址**作基准，而不是订阅源首页——子路径文章的相对路径
    // 图片/资源以首页为基准会大面积 404。
    final article = notifier.rssArticle;
    var baseUrl = source?.sourceUrl ?? '';
    if (article != null) {
      final articleUrl = NetworkUtils.getAbsoluteURL(
        article.origin,
        article.link,
      );
      if (articleUrl.isNotEmpty) {
        baseUrl = articleUrl.split('@js').first;
      }
    }

    // 正文用 HTML 直接渲染（webview_all 的 loadHtmlString 自带 baseUrl，
    // 不再需要 iOS/Windows 的 data: URI 兜底路径）。
    if (_webViewController == null) {
      if (!_contentInitStarted) {
        _contentInitStarted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(
            _initContentWebView(
              html: styledContent,
              baseUrl: baseUrl,
              notifier: notifier,
              source: source,
            ),
          );
        });
      }
      return const Center(child: CircularProgressIndicator());
    }
    return WebViewWidget(controller: _webViewController!);
  }

  /// 创建正文 WebView 控制器：Cookie / 导航回调 / java 桥 / 加载 HTML
  Future<void> _initContentWebView({
    required String html,
    required String baseUrl,
    required ReadRssViewModel notifier,
    required RssSource? source,
  }) async {
    final WebViewController controller;
    try {
      controller = await wv.createWebViewController(
        // 对应原项目：enableJs == true 时才启用，默认不启用
        javaScriptEnabled: source?.enableJs ?? false,
        // 与浏览器页一致：底栏的移动/桌面 UA 菜单必须能影响本页。
        userAgent: AppConfig.instance.browserUserAgent,
      );
    } catch (e) {
      // 对应原项目：Android 的 WebView 始终可用，没有这个分支；只记日志。
      AppLog().put('RSS 阅读页创建 WebView 失败', error: e);
      return;
    }
    if (!mounted) return;
    _webViewController = controller;

    // 注入 Cookie（对应原项目 CookieManager.applyToWebView）
    await _applyCookiesToWebView(baseUrl);

    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageStarted: (url) {
          _cancelNavigationFallback();
          // 与浏览器页一致：在新地址处截断前进分支并记录历史。
          // 只靠 onPageFinished 补记会让连续跳转的中间页丢失、标题错位。
          _history.onPageStarted(url);
          if (!mounted) return;
          _loadingProgress.value = 0;
        },
        onProgress: (progress) {
          if (!mounted) return;
          _loadingProgress.value = progress;
        },
        onPageFinished: (url) async {
          if (mounted) {
            _loadingProgress.value = 100;
          }
          _history.onPageFinished(url);
          // 对应原项目 onPageFinished：同步标题 / 重装 java 桥 / 注入 injectJs
          await _updatePageTitle();
          await _javaBridge?.injectShim();
          final injectJs = source?.injectJs;
          if (injectJs != null && injectJs.isNotEmpty) {
            await controller.runJavaScript(injectJs);
          }
        },
        onNavigationRequest: _handleNavigationRequest,
        // 对应原项目 onReceivedSslError → handler.proceed()
        onSslAuthError: (request) => request.proceed(),
      ),
    );

    // 页面脚本执行前注入 thisActivity + 长按图片通道
    try {
      await controller.addJavaScriptChannel(
        'RssImageLongPress',
        onMessageReceived: (message) => _showImageMenu(message.message),
      );
      await controller.addUserScript(
        WebViewUserScript(source: _startupScript()),
      );
    } catch (e) {
      AppLog().put('RSS 阅读页注入启动脚本失败', error: e);
    }

    // 对应原项目 addJavascriptInterface(webJsExtensions, "java") Line 460
    _javaBridge = RssWebViewJavaBridge(
      controller: controller,
      source: source,
      article: notifier.rssArticle,
      content: html,
      baseUrl: baseUrl,
      onContentReplaced: (newHtml, newBaseUrl) {
        final styled = _prepareContentHtml(newHtml, notifier, source);
        unawaited(
          wv.loadHtml(controller, styled, baseUrl: newBaseUrl ?? baseUrl),
        );
      },
    );
    await _javaBridge!.register();

    if (!mounted) return;
    setState(() {});
    await wv.loadHtml(controller, html, baseUrl: baseUrl);
  }

  /// 页面启动脚本：thisActivity + 长按图片（替代 onLongPressHitTestResult）
  String _startupScript() {
    return '''
(function() {
  var g = (typeof globalThis !== 'undefined') ? globalThis : window;
  g.thisActivity = { isNightTheme: function() { return ; } };
  if (g.__legadoRssReadInit) return;
  g.__legadoRssReadInit = true;
  function post(src) {
    try {
      if (g.RssImageLongPress && g.RssImageLongPress.postMessage) {
        g.RssImageLongPress.postMessage(src);
      }
    } catch (e) {}
  }
  var timer = null, sx = 0, sy = 0, moved = false;
  document.addEventListener('touchstart', function(e) {
    var t = e.target;
    if (!t || t.tagName !== 'IMG' || !t.src) return;
    moved = false;
    sx = e.touches[0].clientX; sy = e.touches[0].clientY;
    timer = setTimeout(function() { if (!moved) post(t.src); }, 600);
  }, true);
  document.addEventListener('touchmove', function(e) {
    if (!timer) return;
    var dx = e.touches[0].clientX - sx, dy = e.touches[0].clientY - sy;
    if (Math.abs(dx) > 10 || Math.abs(dy) > 10) {
      moved = true; clearTimeout(timer); timer = null;
    }
  }, true);
  ['touchend', 'touchcancel'].forEach(function(n) {
    document.addEventListener(n, function() { clearTimeout(timer); timer = null; }, true);
  });
  document.addEventListener('contextmenu', function(e) {
    var t = e.target;
    if (t && t.tagName === 'IMG' && t.src) { e.preventDefault(); post(t.src); }
  }, true);
})();
''';
  }

  /// 导航拦截（对应原项目 shouldOverrideUrlLoading Line 478-519）
  Future<NavigationDecision> _handleNavigationRequest(
    NavigationRequest request,
  ) async {
    // 子框架（iframe/广告）交给 WebView 自己处理：iOS 的 WKWebView 会对
    // 每个子框架都回调，若在这里执行 JS 规则/弹确认框，会拖慢整页加载。
    if (!wv.shouldHandleNavigationRequest(request)) {
      return NavigationDecision.navigate;
    }
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.navigate;
    // 正文 <video> 点击（由 clHtml 注入的 legadovideo:// 链接触发）：
    // 打开 RSS 视频播放器，按文章 origin/link 续播并回写进度。
    if (uri.scheme == 'legadovideo') {
      final directUrl = Uri.decodeComponent(uri.host);
      if (directUrl.isNotEmpty) {
        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VideoPlayerActivity(
                bookUrl: widget.link ?? '',
                origin: widget.origin,
                record: widget.link ?? '',
                directUrl: directUrl,
                videoTitle: getSource()?.sourceName,
              ),
            ),
          ),
        );
      }
      return NavigationDecision.prevent;
    }
    // 下载链接：交给下载器（替代 onDownloadStartRequest）
    if (wv.isLikelyDownloadUrl(request.url)) {
      _showDownloadMenu(request.url);
      return NavigationDecision.prevent;
    }
    final allowed = await _handleShouldOverrideUrlLoading(getSource(), uri);
    if (allowed) {
      // `target="_blank"` 链接在 Windows 上被插件改为同窗导航后，WebView2
      // 可能丢弃「取消-恢复」的那次导航；允许后若迟迟没有 onPageStarted
      // 就主动补一次，避免首次点击有按压动画却不跳转。
      _scheduleNavigationFallback(request.url);
    }
    return allowed ? NavigationDecision.navigate : NavigationDecision.prevent;
  }

  /// 下载提示（对应原项目 setDownloadListener）
  void _showDownloadMenu(String url) {
    final fileName = Uri.tryParse(url)?.pathSegments.lastOrNull ?? url;
    if (!mounted) return;
    AppToast.showActionContext(
      context,
      message: fileName,
      actionLabel: 'action_download'.getString(context),
      bottomMargin: 56,
      onAction: () {
        unawaited(DownloadService().startDownload(url, fileName: fileName));
      },
    );
  }
}
