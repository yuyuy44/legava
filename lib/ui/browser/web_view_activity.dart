/// WebView 验证页面
///
/// 用于显示网页并处理验证
///
/// 对应原项目: io.legado.app.ui.browser.WebViewActivity
library;

import 'package:legava/helpers/ui/ios_back_gesture.dart';
import 'package:legava/helpers/ui/system_ui_mode.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import '../../constants/app_schemes.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/bootstrap/app_container.dart'; // appContainer（全局唯一容器）
import 'package:legava/utils/color_utils.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/app_toast.dart';
import 'package:legava/utils/url_encoder.dart'; // UrlEncoder（java.net.URLDecoder 语义）
import 'package:legava/helpers/download_path_helper.dart';
import 'package:flutter/services.dart';
import 'package:webview_all/webview_all.dart';
import 'package:legava/helpers/webview/webview_utils.dart' as wv;
import 'package:legava/helpers/webview/webview_history.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/ui/file/internal_directory_picker.dart';

import '../widget/browser/browser_chrome_bar.dart';

import 'package:legava/constants/app_log.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/helpers/source/source_verification_help.dart';
import 'package:legava/helpers/source/source_help.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';
import 'package:legava/models/download.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';
import 'package:legava/ui/browser/web_view_model.dart';

/// WebView 验证页面
class WebViewVerificationPage extends StatefulWidget {
  /// URL
  final String url;

  /// 标题
  final String title;

  /// 源的键
  final String sourceKey;

  /// 源名称
  final String sourceName;

  /// 是否保存结果
  final bool? saveResult;

  /// 成功后是否重新获取
  final bool? refetchAfterSuccess;

  /// 请求头（对应原项目 WebViewModel.headerMap）
  final Map<String, String> headerMap;

  /// HTML 内容（对应原项目 WebViewModel.html）
  ///
  /// 当为 POST 请求时，viewModel.initData 会获取 HTML 内容
  /// 如果 html 不为空，使用 loadDataWithBaseURL 加载（对应原项目 Line 78）
  final String? html;

  const WebViewVerificationPage({
    super.key,
    required this.url,
    required this.title,
    required this.sourceKey,
    required this.sourceName,
    this.saveResult = false,
    this.refetchAfterSuccess = true,
    this.headerMap = const {},
    this.html,
  });

  @override
  State<WebViewVerificationPage> createState() =>
      _WebViewVerificationPageState();
}

class _WebViewVerificationPageState extends State<WebViewVerificationPage> {
  WebViewController? _controller;

  final _history = WebViewHistoryTracker();
  bool _webViewReady = false;
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);
  bool _isLoading = false;

  String _currentUrl = '';
  bool _isCloudflareChallenge = false; // 标记是否是 Cloudflare 挑战
  bool _isFullScreen = false; // 全屏模式（对应原项目 isFullScreen）
  String _pageTitle = ''; // 页面标题（对应原项目从 WebView 获取的标题）

  /// WebView ViewModel（对应原项目 WebViewModel）
  ///
  /// 走全局容器取 notifier：WebViewModel 是 Riverpod Notifier，手工 `new` 出来的
  /// 实例没有绑定 element，一旦调到读写 `state` 的方法就会抛 StateError。
  /// `webViewModelProvider` 是 keepAlive，每次取到的是同一实例。
  WebViewModel get _viewModel =>
      appContainer.read(webViewModelProvider.notifier);

  @override
  void dispose() {
    // 对应原项目 finish() 中调用 SourceVerificationHelp.checkResult
    if (widget.sourceKey.isNotEmpty) {
      SourceVerificationHelp.checkResult(widget.sourceKey);
    }
    // 退出全屏模式，恢复系统 UI
    if (_isFullScreen) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    // 网页视频全屏时锁了横屏：页面销毁时恢复，否则方向会卡住
    unawaited(SystemChrome.setPreferredOrientations(DeviceOrientation.values));
    // 不调用 _controller.dispose()：控制器由 InAppWebView 组件创建并持有，
    // 组件销毁时插件已将其释放；此处再释放就是 use-after-dispose，
    // Windows 端会抛
    // "A WindowsInAppWebViewController was used after being disposed"。
    _controller = null;
    _progress.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    unawaited(_initWebView());
  }

  /// 创建控制器并加载页面（html 优先，对应原项目 loadDataWithBaseURL）
  Future<void> _initWebView() async {
    final controller = await wv.createWebViewController(
      userAgent:
          widget.headerMap['User-Agent'] ?? AppConfig.instance.browserUserAgent,
    );
    if (!mounted) return;
    _controller = controller;

    _history.titleProvider = () => controller.getTitle();

    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageStarted: (url) {
          _history.onPageStarted(url);
          if (!mounted) return;
          setState(() {
            _currentUrl = url;
            _isLoading = true;
          });
          _progress.value = 0;
        },
        onPageFinished: (url) async {
          _history.onPageFinished(url);
          if (!mounted) return;
          _progress.value = 1.0;
          if (_isLoading) {
            setState(() => _isLoading = false);
          }

          // 1. 更新页面标题（对应原项目 Line 294-299）
          try {
            final title = await controller.getTitle();
            if (mounted && title != null && title.isNotEmpty && title != url) {
              setState(() => _pageTitle = title);
            }
          } catch (e) {
            AppLog().put('WebView: 获取页面标题失败: $e');
          }

          // 2. 保存 Cookie（对应原项目 Line 290-293）
          try {
            final cookies = await WebViewCookieManager().getCookies(
              domain: Uri.parse(url),
            );
            if (cookies.isNotEmpty) {
              final cookieStr = cookies
                  .map((c) => '${c.name}=${c.value}')
                  .join('; ');
              cookieStore.setCookie(url, cookieStr);
              AppLog().put('WebView: 保存 Cookie: ${cookieStr.length} 字符');
            }
          } catch (e) {
            AppLog().put('WebView: 保存 Cookie 失败: $e');
          }

          // 3. 注入 JavaScript 检测 Cloudflare 挑战（对应原项目 Line 300-308）
          try {
            final result = await controller.runJavaScriptReturningResult(
              '!!window._cf_chl_opt',
            );
            if (result == true || result == 'true') {
              _isCloudflareChallenge = true;
              AppLog().put('WebView: 检测到 Cloudflare 挑战');
            } else if (_isCloudflareChallenge && widget.saveResult == true) {
              AppLog().put('WebView: Cloudflare 挑战完成，自动保存验证结果');
              await _autoSaveVerificationResult(controller);
            }
          } catch (e) {
            AppLog().put('WebView: 检测 Cloudflare 挑战失败: $e');
          }

          // 4. 注入 HTML5 视频全屏监听（对应上游 onShowCustomView 的方向锁）
          //
          // webview_all 没有暴露 JavaScriptChannel / CustomViewCallback，
          // 所以用自定义 scheme 做 JS → Dart 通报：进入/退出全屏时导航到
          // `legavafullscreen://enter|exit`，由 _handleNavigationRequest 拦截。
          // 只切方向与系统栏，不接管播放器——网页视频仍由 WebView 渲染，
          // 避免丢掉 m3u8/cookie/弹幕等网页播放器状态。
          try {
            await controller.runJavaScript('''
              (function () {
                if (window.__legavaFullscreenHook) return;
                window.__legavaFullscreenHook = 1;
                function notify(on) {
                  try {
                    window.location.href = 'legavafullscreen://' +
                      (on ? 'enter' : 'exit');
                  } catch (e) {}
                }
                function check() {
                  var el = document.fullscreenElement ||
                    document.webkitFullscreenElement;
                  if (el && !window.__legavaFullscreenOn) {
                    window.__legavaFullscreenOn = 1;
                    notify(true);
                  } else if (!el && window.__legavaFullscreenOn) {
                    window.__legavaFullscreenOn = 0;
                    notify(false);
                  }
                }
                document.addEventListener('fullscreenchange', check);
                document.addEventListener('webkitfullscreenchange', check);
              })();
            ''');
          } catch (e) {
            AppLog().put('WebView: 注入全屏监听失败: $e');
          }
        },
        onProgress: (progress) {
          if (!mounted) return;
          _progress.value = progress / 100;
          if (progress >= 100) unawaited(_updateNavState());
        },
        onNavigationRequest: _handleNavigationRequest,
        onWebResourceError: (error) {
          if (error.isForMainFrame ?? false) {
            AppLog().put('WebView: 加载失败 ${error.description}');
          }
        },
        // 对应原项目 onReceivedSslError handler?.proceed()
        onSslAuthError: (request) => request.proceed(),
      ),
    );

    // 长按图片保存（对应原项目 setOnLongClickListener）
    try {
      await controller.addJavaScriptChannel(
        'WebViewImageLongPress',
        onMessageReceived: (message) {
          if (message.message.isNotEmpty) _showImageMenu(message.message);
        },
      );
      // 上游 JSInterface.lockOrientation / onCloseRequested
      await controller.addJavaScriptChannel(
        'LockOrientation',
        onMessageReceived: (message) =>
            unawaited(_lockWebOrientation(message.message)),
      );
      await controller.addJavaScriptChannel(
        'CloseRequested',
        onMessageReceived: (_) {
          if (mounted) Navigator.of(context).pop();
        },
      );
      await controller.addUserScript(
        WebViewUserScript(source: _startupScript()),
      );
    } catch (e) {
      AppLog().put('WebView: 注入启动脚本失败: $e');
    }

    if (!mounted) return;
    setState(() => _webViewReady = true);

    // 对应原项目：html 非空走 loadDataWithBaseURL，否则 loadUrl
    if (widget.html != null && widget.html!.isNotEmpty) {
      await wv.loadHtml(controller, widget.html!, baseUrl: widget.url);
    } else {
      await wv.loadUrl(controller, widget.url, headers: widget.headerMap);
    }
  }

  /// 启动脚本：长按图片回传 src + 夜间暗化
  String _startupScript() {
    final isNight = AppConfig.instance.isNightTheme;
    return '''
(function() {
  var g = (typeof globalThis !== 'undefined') ? globalThis : window;
  function post(src) {
    try {
      if (g.WebViewImageLongPress && g.WebViewImageLongPress.postMessage) {
        g.WebViewImageLongPress.postMessage(src);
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
  if ($isNight) {
    var s = document.createElement('style');
    s.textContent = ${jsonEncode(wv.darkModeCss)};
    document.documentElement.appendChild(s);
  }
})();
''';
  }

  /// 导航拦截（对应原项目 shouldOverrideUrlLoading Line 312-331）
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
      if (mounted) setState(() => _currentUrl = request.url);
      return NavigationDecision.navigate;
    }
    // HTML5 视频全屏通报（见 onPageFinished 注入的 fullscreenchange 监听）
    if (scheme == 'legavafullscreen') {
      unawaited(_setWebFullscreen(uri.host == 'enter'));
      return NavigationDecision.prevent;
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

  /// 下载提示（对应原项目 setDownloadListener Line 203-209）
  void _showDownload(String downloadUrl) {
    if (!mounted) return;
    var fileName =
        Uri.tryParse(downloadUrl)?.pathSegments.lastOrNull ?? downloadUrl;
    try {
      fileName = UrlEncoder.javaUrlDecode(fileName);
    } catch (_) {
      // 解码失败使用原始文件名
    }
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
              AppLog().put('WebView: 下载进度 $progress%');
            },
            onComplete: (path) {
              AppLog().put('WebView: 下载完成 $path');
            },
            onError: (error) {
              AppLog().put('WebView: 下载失败 $error');
            },
          ),
        );
      },
    );
  }

  /// 长按图片菜单（由页面脚本通过 `WebViewImageLongPress` 通道回调）
  void _showImageMenu(String imgSrc) {
    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.save),
                title: Text('save_image'.getString(context)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  unawaited(_saveImage(imgSrc));
                },
              ),
              ListTile(
                leading: const Icon(Icons.folder),
                title: Text('select_folder'.getString(context)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  unawaited(_selectFolderAndSave(imgSrc));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 使用 PopScope 处理返回键（对应原项目 onBackPressedDispatcher）
    return PopScope(
      canPop: allowIosSystemBack(false),
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBackButton();
      },
      child: Scaffold(
        appBar: _isFullScreen
            ? null
            : AppBar(
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _pageTitle.isNotEmpty ? _pageTitle : widget.title,
                      style: const TextStyle(fontSize: 18),
                    ),
                    if (widget.sourceName.isNotEmpty)
                      Text(
                        widget.sourceName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.normal,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                  ],
                ),
                // 关闭按钮固定在左上角，与其他 webview 页面统一。
                // 页面内的后退/前进/历史移至左下角按钮组。
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'close'.getString(context),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                actions: [
                  // 完成按钮（对应原项目 menu_ok，showAsAction="always"，自动保存验证结果或直接关闭）
                  IconButton(
                    icon: const Icon(Icons.check),
                    onPressed: _onOkPressed,
                  ),
                  // 更多菜单（对应原项目 web_view.xml）
                  PopupMenuButton<String>(
                    iconColor: Theme.of(context).appBarTheme.foregroundColor,
                    tooltip: 'more_options'.getString(context),
                    onSelected: _onMenuSelected,
                    itemBuilder: (context) => [
                      // 在浏览器中打开（对应原项目 menu_open_in_browser）
                      PopupMenuItem(
                        value: 'open_in_browser',
                        child: Row(
                          children: [
                            Icon(
                              Icons.open_in_browser,
                              color: ColorUtils.popupMenuForeground(
                                Theme.of(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('open_in_browser'.getString(context)),
                          ],
                        ),
                      ),
                      // 复制URL（对应原项目 menu_copy_url）
                      PopupMenuItem(
                        value: 'copy_url',
                        child: Row(
                          children: [
                            Icon(
                              Icons.content_copy,
                              color: ColorUtils.popupMenuForeground(
                                Theme.of(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('copy_url_label'.getString(context)),
                          ],
                        ),
                      ),
                      // 全屏（对应原项目 menu_full_screen）
                      PopupMenuItem(
                        value: 'full_screen',
                        child: Row(
                          children: [
                            Icon(
                              _isFullScreen
                                  ? Icons.fullscreen_exit
                                  : Icons.fullscreen,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _isFullScreen
                                  ? 'exit_full_screen'.getString(context)
                                  : 'full_screen'.getString(context),
                            ),
                          ],
                        ),
                      ),
                      // 禁用书源（对应原项目 menu_disable_source，visible=false 默认隐藏）
                      if (widget.sourceKey.isNotEmpty)
                        PopupMenuItem(
                          value: 'disable_source',
                          child: Row(
                            children: [
                              Icon(
                                Icons.block,
                                color: ColorUtils.popupMenuForeground(
                                  Theme.of(context),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text('disable_book_source'.getString(context)),
                            ],
                          ),
                        ),
                      // 删除书源（对应原项目 menu_delete_source，visible=false 默认隐藏）
                      if (widget.sourceKey.isNotEmpty)
                        PopupMenuItem(
                          value: 'delete_source',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete,
                                color: ColorUtils.popupMenuForeground(
                                  Theme.of(context),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text('delete_book_source'.getString(context)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
        body: Stack(
          children: [
            Column(
              children: [
                // 进度条：只重建这一行，不重建 AppBar / 菜单 / 底栏。
                ValueListenableBuilder<double>(
                  valueListenable: _progress,
                  builder: (context, progress, _) => progress < 1.0
                      ? LinearProgressIndicator(value: progress)
                      : const SizedBox.shrink(),
                ),

                // WebView
                Expanded(
                  child: _webViewReady && _controller != null
                      ? WebViewWidget(controller: _controller!)
                      : const Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
            // 导航按钮组已改为底部工具栏（见下方 bottomNavigationBar），
            // 不再悬浮在内容之上。
          ],
        ),
        // 导航作为底部工具栏：占独立空间，内容区自动上移，不遮挡内容。
        bottomNavigationBar: BrowserChromeBar(
          url: _currentUrl.isNotEmpty ? _currentUrl : widget.url,
          canGoBack: _canGoBack,
          canGoForward: _canGoForward,
          progress: _progress,
          isLoading: _isLoading,
          onBack: _goBack,
          onForward: _goForward,
          onReload: () => unawaited(_controller?.reload()),
          onHistory: () => _showHistory(context),
          onUrlSubmitted: _navigateTo,
          onUserAgentModeChanged: (_) => unawaited(_applyUserAgentAndReload()),
        ),
      ),
    );
  }

  /// 保存图片到下载目录（对应原项目 saveImage Line 67-84）
  Future<void> _saveImage(String webPic) async {
    try {
      final directory = await DownloadPathHelper.getDownloadDir();

      // 对应原项目 viewModel.saveImage(webPic)
      await _viewModel.saveImage(
        webPic,
        directory.path,
        onSuccess: (msg) {
          if (!mounted) return;
          AppToast.show(context, msg, bottomMargin: 56);
        },
        onError: (msg) {
          if (!mounted) return;
          AppToast.show(context, msg, bottomMargin: 56);
        },
      );
    } catch (e) {
      AppLog().put('保存图片失败: $e');
      if (!mounted) return;
      AppToast.show(
        context,
        I18nFmt.saveImageFailedFormat(e),
        bottomMargin: 56,
      );
    }
  }

  /// 选择文件夹并保存图片（对应原项目 selectSaveFolder Line 203-213）
  Future<void> _selectFolderAndSave(String webPic) async {
    try {
      // 对应原项目 selectSaveFolder: 使用 file_selector 的 getDirectoryPath 选择文件夹
      final String? selectedPath = await pickDirectory(context);
      if (selectedPath == null) return;

      // 对应原项目 viewModel.saveImage(webPic, path)
      await _viewModel.saveImage(
        webPic,
        selectedPath,
        onSuccess: (msg) {
          if (!mounted) return;
          AppToast.show(context, msg, bottomMargin: 56);
        },
        onError: (msg) {
          if (!mounted) return;
          AppToast.show(context, msg, bottomMargin: 56);
        },
      );
    } catch (e) {
      AppLog().put('选择文件夹保存图片失败: $e');
      if (!mounted) return;
      AppToast.show(
        context,
        I18nFmt.selectFolderSaveImageFailedFormat(e),
        bottomMargin: 56,
      );
    }
  }

  /// 是否可后退 / 前进（用于禁用导航按钮，而不是点击后才提示）
  bool _canGoBack = false;
  bool _canGoForward = false;

  /// 只做一次平台查询，结果同时更新前进/后退按钮状态。
  Future<void> _updateNavState() async {
    final controller = _controller;
    if (controller == null) return;
    final back = await controller.canGoBack();
    final forward = await controller.canGoForward();
    if (!mounted) return;
    if (_canGoBack != back || _canGoForward != forward) {
      setState(() {
        _canGoBack = back;
        _canGoForward = forward;
      });
    }
  }

  Future<void> _goForward() async {
    final controller = _controller;
    if (controller == null || !_canGoForward) return;
    await controller.goForward();
    await _updateNavState();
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

  /// 切换移动/桌面 UA 后立刻重载当前页
  Future<void> _applyUserAgentAndReload() async {
    final controller = _controller;
    if (controller == null) return;
    await controller.setUserAgent(AppConfig.instance.browserUserAgent);
    final url = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
    if (url.isEmpty) return;
    await wv.loadUrl(controller, url);
    await _updateNavState();
  }

  /// 底部地址栏输入后加载目标 URL
  Future<void> _navigateTo(String url) async {
    final controller = _controller;
    if (controller == null) return;
    await wv.loadUrl(controller, url);
    await _updateNavState();
  }

  /// 返回上一页（仅回退 WebView 历史，不退出页面）
  ///
  /// 与「关闭」区分：关闭是完全退出页面，不回退历史。
  Future<void> _goBack({bool showUnavailableToast = true}) async {
    final controller = _controller;
    if (controller == null || !_canGoBack) {
      if (showUnavailableToast && mounted) {
        AppToast.show(
          context,
          'no_prev_page'.getString(context),
          bottomMargin: 56,
        );
      }
      return;
    }
    await controller.goBack();
    await _updateNavState();
  }

  /// 处理返回按钮（对应原项目 onBackPressedDispatcher Line 81-96）
  Future<void> _handleBackButton() async {
    // 1. 如果全屏模式，先退出全屏
    if (_isFullScreen) {
      _toggleFullScreen();
      return;
    }

    // 2. 复用已同步的导航状态；不必再查一次 canGoBack。
    if (_canGoBack) {
      await _goBack(showUnavailableToast: false);
      return;
    }

    // 3. 关闭页面
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  /// 显示跳转外部应用确认 SnackBar（对应原项目 Line 325-330）
  ///
  /// 原项目逻辑: binding.root.longSnackbar(R.string.jump_to_another_app, R.string.confirm) { openUrl(url) }
  /// Flutter 中使用 SnackBar 实现长按提示，用户点击"确认"后用外部浏览器打开
  void _showJumpConfirmSnackBar(String url) {
    AppToast.showActionContext(
      context,
      message: AppI18n.t('jump_to_other_app'),
      actionLabel: 'confirm'.getString(context),
      duration: const Duration(seconds: 10),
      bottomMargin: 56,
      onAction: () async {
        // 对应原项目 openUrl(url)
        try {
          final uri = Uri.parse(url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } else {
            if (mounted) {
              AppToast.show(
                context,
                I18nFmt.cannotOpenLinkFormat(url),
                bottomMargin: 56,
              );
            }
          }
        } catch (e) {
          AppLog().put('WebView: 打开外部链接失败: $e');
        }
      },
    );
  }

  /// 菜单选择处理（对应原项目 WebViewActivity.onCompatOptionsItemSelected Line 112-146）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      // 在浏览器中打开（对应原项目 Line 114: openUrl(viewModel.baseUrl)）
      case 'open_in_browser':
        final url = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
        try {
          final uri = Uri.parse(url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } else {
            if (mounted) {
              AppToast.show(
                context,
                I18nFmt.cannotOpenUrlFormat(url),
                bottomMargin: 56,
              );
            }
          }
        } catch (e) {
          if (mounted) {
            AppToast.show(
              context,
              I18nFmt.openBrowserFailedFormat(e),
              bottomMargin: 56,
            );
          }
        }
        break;

      // 复制URL（对应原项目 Line 115: sendToClip(viewModel.baseUrl)）
      case 'copy_url':
        final url = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
        await Clipboard.setData(ClipboardData(text: url));
        if (mounted) {
          AppToast.show(context, AppI18n.t('url_copied'), bottomMargin: 56);
        }
        break;

      // 全屏（对应原项目 Line 126: toggleFullScreen()）
      case 'full_screen':
        _toggleFullScreen();
        break;

      // 禁用书源（对应原项目 Line 127-131）
      case 'disable_source':
        try {
          await SourceHelp.enableSource(
            widget.sourceKey,
            isBookSource: true,
            enable: false,
          );
          if (mounted) {
            AppToast.show(
              context,
              AppI18n.t('source_disabled'),
              bottomMargin: 56,
            );
            Navigator.of(context).pop();
          }
        } catch (e) {
          if (mounted) {
            AppToast.show(
              context,
              I18nFmt.disableSourceFailedFormat(e),
              bottomMargin: 56,
            );
          }
        }
        break;

      // 删除书源（对应原项目 Line 133-143）
      // alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + viewModel.sourceName) ... }
      case 'delete_source':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('draw'.getString(context)),
            content: Text(I18nFmt.confirmDeleteSourceFormat(widget.sourceName)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text('no'.getString(context)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text('yes'.getString(context)),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          try {
            await SourceHelp.deleteSource(widget.sourceKey, 0);
            if (mounted) {
              AppToast.show(
                context,
                AppI18n.t('source_deleted'),
                bottomMargin: 56,
              );
              Navigator.of(context).pop();
            }
          } catch (e) {
            if (mounted) {
              AppToast.show(
                context,
                I18nFmt.deleteSourceFailedFormat(e),
                bottomMargin: 56,
              );
            }
          }
        }
        break;
    }
  }

  /// 完成按钮处理（对应原项目 menu_ok Line 116-124）
  /// 如果 sourceVerificationEnable（saveResult），自动保存验证结果；否则直接关闭
  Future<void> _onOkPressed() async {
    if (widget.saveResult == true && _controller != null) {
      // 对应原项目: viewModel.saveVerificationResult(binding.webView) { finish() }
      await _autoSaveVerificationResult(_controller!);
    } else {
      // 对应原项目: finish()
      // 用 canPop 兜底：WebView 若是栈底页面（历史实现用 go 打开），
      // pop 会让 go_router 抛 currentConfiguration.isNotEmpty 断言。
      if (mounted && Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }
    }
  }

  /// 页面脚本请求锁定方向（对应上游 JSInterface.lockOrientation）
  Future<void> _lockWebOrientation(String orientation) async {
    switch (orientation.toLowerCase()) {
      case 'landscape':
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      case 'portrait':
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      default:
        // 空串/auto 恢复全方向；其它值保持不动
        if (orientation.isEmpty || orientation.toLowerCase() == 'auto') {
          await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
        }
    }
  }

  /// 网页视频进入/退出全屏（对应上游 WebViewActivity.showCustomView /
  /// hideCustomView 的系统层面部分）
  ///
  /// 上游把 Chromium 的全屏视频 View 移到全屏容器并锁横屏；本端 WebView
  /// 无 custom-view 回调，只通过 fullscreenchange 做等价的方向/系统栏切换，
  /// 视频仍由 WebView 渲染（不交给 media_kit，避免丢网页播放器状态）。
  Future<void> _setWebFullscreen(bool enter) async {
    if (enter) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await setImmersiveSystemUi();
      return;
    }
    // 上游会恢复到进入前的方向；本端此前没有主动锁向，恢复为全方向即可
    await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    // 若用户同时开了「按钮全屏」，退出网页全屏后仍保持沉浸式
    if (!_isFullScreen) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  /// 切换全屏模式（对应原项目 toggleFullScreen Line 149-159）
  void _toggleFullScreen() {
    setState(() {
      _isFullScreen = !_isFullScreen;
    });

    // 对应原项目 toggleSystemBar(!isFullScreen)
    if (_isFullScreen) {
      // 全屏模式：隐藏系统状态栏和导航栏
      unawaited(setImmersiveSystemUi());
    } else {
      // 非全屏模式：恢复系统 UI
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
  }

  /// 自动保存验证结果（对应原项目 saveVerificationResult Line 96-124）
  Future<void> _autoSaveVerificationResult(WebViewController controller) async {
    if (widget.saveResult != true) {
      // 不需要保存结果，直接关闭
      if (mounted) {
        Navigator.of(context).pop();
      }
      return;
    }

    try {
      String htmlContent;

      if (widget.refetchAfterSuccess == true) {
        // 重新获取页面内容（对应原项目 Line 100-113）
        AppLog().put('WebView: 重新获取页面内容');

        try {
          // 1. 从数据库获取书源
          final bookSource = await appDb.bookSourceDao.getBookSource(
            widget.sourceKey,
          );

          if (bookSource != null) {
            // 2. 使用 AnalyzeUrl 重新获取页面内容
            final analyzeUrl = AnalyzeUrl(
              mUrl: widget.url,
              source: bookSource,
              headerMapF: {}, // 空 headerMap，AnalyzeUrl 会从书源中获取
            );

            // 3. 发送 HTTP 请求获取页面内容
            final response = await analyzeUrl.getStrResponseAwait(
              useWebViewParam: false, // 不使用 WebView，直接 HTTP 请求
            );

            htmlContent = response.body ?? '';
            AppLog().put(
              'WebView: 通过 AnalyzeUrl 重新获取成功 (${htmlContent.length} 字符)',
            );
          } else {
            // 书源不存在，降级为 JavaScript 获取
            AppLog().put('WebView: 书源不存在，降级为 JavaScript 获取');
            final result = await controller.runJavaScriptReturningResult(
              'document.documentElement.outerHTML',
            );
            htmlContent = result.toString();
          }
        } catch (e) {
          AppLog().put('WebView: AnalyzeUrl 重新获取失败: $e，降级为 JavaScript 获取');
          // 降级为 JavaScript 获取
          final result = await controller.runJavaScriptReturningResult(
            'document.documentElement.outerHTML',
          );
          htmlContent = result.toString();
        }
      } else {
        // 通过 JavaScript 获取当前页面 HTML（对应原项目 Line 115-122）
        final result = await controller.runJavaScriptReturningResult(
          'document.documentElement.outerHTML',
        );
        htmlContent = result.toString();
      }

      // 清理 HTML 字符串（去除转义字符）
      htmlContent = htmlContent.replaceAll('\\"', '"').replaceAll('\\n', '\n');

      // 保存验证结果
      SourceVerificationHelp.setResult(widget.sourceKey, htmlContent);

      AppLog().put('WebView: 验证结果已保存 (${htmlContent.length} 字符)');

      // 关闭页面
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      AppLog().put('WebView: 自动保存验证结果失败: $e');
      if (mounted) {
        AppToast.show(
          context,
          I18nFmt.autoSaveFailedFormat(e),
          bottomMargin: 56,
        );
      }
    }
  }
}

/// 导航到 WebView 验证页面
///
/// [context] BuildContext
/// [url] URL
/// [title] 标题
/// [sourceKey] 源的键
/// [sourceName] 源名称
/// [saveResult] 是否保存结果
/// [refetchAfterSuccess] 成功后是否重新获取
/// [headerMap] 请求头
/// [html] HTML 内容（POST 请求时使用，对应原项目 loadDataWithBaseURL Line 78）
Future<void> navigateToWebViewVerification({
  required BuildContext context,
  required String url,
  required String title,
  required String sourceKey,
  required String sourceName,
  bool? saveResult = false,
  bool? refetchAfterSuccess = true,
  Map<String, String> headerMap = const {},
  String? html,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (context) => WebViewVerificationPage(
        url: url,
        title: title,
        sourceKey: sourceKey,
        sourceName: sourceName,
        saveResult: saveResult,
        refetchAfterSuccess: refetchAfterSuccess,
        headerMap: headerMap,
        html: html,
      ),
    ),
  );
}
