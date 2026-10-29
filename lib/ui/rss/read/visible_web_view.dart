/// 可见的 WebView - 对应原项目的 VisibleWebView.kt
///
/// 注意：Flutter 中 WebView 始终可见，此组件主要用于兼容性
library;

import 'dart:async';
import '../../../helpers/http/unified_http.dart';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_all/webview_all.dart';
import 'package:webview_all_windows/webview_all_windows.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/webview/webview_utils.dart' as wv;
import 'package:legava/utils/network_utils.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';
import 'package:legava/helpers/download_path_helper.dart';

/// 可见的 WebView 组件
class VisibleWebView extends StatefulWidget {
  final String initialUrl;
  final Map<String, String>? headers;
  final Function(String)? onPageStarted;
  final Function(String)? onPageFinished;

  /// 加载进度 0-100（对应原项目 `onProgressChanged` → progressBar）
  final Function(int)? onProgress;
  final Function(WebViewController)? onWebViewCreated;
  final RssSource? rssSource;

  /// 是否始终让 WebView 原生处理 http/https 导航。
  ///
  /// 单 URL 订阅源直接显示网页，不需要 Dart 侧拦截 http/https；置为 true 后
  /// WebView 会像上游 `ReadRssActivity` 一样自行跟随 301/302 重定向，避免
  /// webview_all 取消导航再由 Dart 重放导致的偶发卡住。
  final bool keepNativeNavigation;

  const VisibleWebView({
    super.key,
    required this.initialUrl,
    this.headers,
    this.onPageStarted,
    this.onPageFinished,
    this.onProgress,
    this.onWebViewCreated,
    this.rssSource,
    this.keepNativeNavigation = false,
  });

  @override
  State<VisibleWebView> createState() => _VisibleWebViewState();
}

class _VisibleWebViewState extends State<VisibleWebView> {
  /// WebView 控制器
  ///
  /// 地址变化时用它导航，而不是销毁重建组件（重建会丢失页面状态）。
  WebViewController? _controller;
  bool _ready = false;

  /// Windows 冷启动时 WebView2 偶尔吞掉第一次导航：loadRequest 正常返回，
  /// 但没有任何 onPageStarted。此时在短时间内重试加载，避免页面停在
  /// http 地址上一直转圈。
  Timer? _loadRetryTimer;
  bool _pageStarted = false;
  int _loadAttempt = 0;
  int _loadGeneration = 0;

  /// 当前导航委托。Android 端需要用它切换原生重定向拦截。
  NavigationDelegate? _navigationDelegate;

  /// 是否启用 `webview_all` 的「取消原生导航再由 Dart 重放」行为。
  ///
  /// 首屏加载期间关闭，让 WebView 原生跟随 HTTP→HTTPS 301；页面结束后恢复。
  bool _navigationInterceptionEnabled = true;

  /// 页面开始/结束加载时递增，通知 WebViewFocusGuard 重新确认 WebView2 焦点。
  ///
  /// 仅 Windows 使用；其他平台 guard 不会监听。
  final ValueNotifier<int> _focusEpoch = ValueNotifier<int>(0);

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
      final controller = _controller;
      if (controller == null) return;
      AppLog().put('VisibleWebView: 导航未启动，重试加载 $url');
      unawaited(wv.loadUrl(controller, url, headers: widget.headers));
    });
  }

  void _cancelNavigationFallback() {
    _navigationFallbackTimer?.cancel();
    _navigationFallbackTimer = null;
    _pendingNavigationUrl = null;
  }

  /// 长按图片回调的 JS 通道名
  static const String _imageChannel = 'RssImageLongPress';

  /// Windows 上暂时保留上一个页面的 controller，等新 controller 创建并
  /// 完成首帧后再释放，避免 WebView2 环境在旧 controller 关闭后立刻重建。
  static WebViewController? _pendingDisposeController;
  static Timer? _pendingDisposeTimer;
  static const Duration _pendingDisposeDelay = Duration(seconds: 5);

  /// 夜间暗化脚本（对应原 `forceDark: ForceDark.ON`）
  static final String _nightModeScript =
      "var s=document.getElementById('__legado_dark__');"
      "if(!s){s=document.createElement('style');s.id='__legado_dark__';"
      "s.textContent=${jsonEncode(wv.darkModeCss)};"
      "document.documentElement.appendChild(s);}";

  @override
  void initState() {
    super.initState();
    // 修复1: Cookie 注入 - 在加载 URL 前注入 Cookie（对应原项目 CookieManager.applyToWebView）
    unawaited(_initController());
  }

  @override
  void didUpdateWidget(covariant VisibleWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 地址变化时导航到新地址：控制器复用，不重建 WebView。
    if (widget.initialUrl != oldWidget.initialUrl) {
      unawaited(_loadUrl(widget.initialUrl));
    }
  }

  static bool get _isWindows => Platform.isWindows;

  static void _disposeWindowsController(WebViewController controller) {
    final platform = controller.platform;
    if (platform is WindowsWebViewController) {
      unawaited(platform.dispose());
    }
  }

  static void _disposePendingController() {
    final pending = _pendingDisposeController;
    if (pending == null) return;
    _pendingDisposeController = null;
    _pendingDisposeTimer?.cancel();
    _pendingDisposeTimer = null;
    _disposeWindowsController(pending);
  }

  static void _parkController(WebViewController controller) {
    if (!_isWindows) return;
    _pendingDisposeTimer?.cancel();
    final previous = _pendingDisposeController;
    _pendingDisposeController = controller;
    if (previous != null && !identical(previous, controller)) {
      _disposeWindowsController(previous);
    }
    _pendingDisposeTimer = Timer(_pendingDisposeDelay, () {
      final pending = _pendingDisposeController;
      _pendingDisposeController = null;
      _pendingDisposeTimer = null;
      if (pending != null) {
        _disposeWindowsController(pending);
      }
    });
  }

  @override
  void dispose() {
    _loadRetryTimer?.cancel();
    _navigationFallbackTimer?.cancel();
    _focusEpoch.dispose();
    final controller = _controller;
    if (controller != null) {
      _parkController(controller);
    }
    super.dispose();
  }

  /// 创建控制器、装配页面脚本与导航回调，然后加载首地址
  Future<void> _initController() async {
    final source = widget.rssSource;
    final WebViewController controller;
    try {
      controller = await wv.createWebViewController(
        // 对应原项目：enableJs == true 时才启用，默认不启用
        javaScriptEnabled: source?.enableJs ?? false,
      );
    } catch (e) {
      // 对应原项目：Android 的 WebView 始终可用，没有这个分支；
      // 这里只记日志，不在界面上编造提示文案。
      AppLog().put('VisibleWebView: 创建 WebView 失败', error: e);
      return;
    }
    if (!mounted) {
      _disposeWindowsController(controller);
      return;
    }
    _controller = controller;
    widget.onWebViewCreated?.call(controller);

    final navigationDelegate = NavigationDelegate(
      onPageStarted: (url) {
        _cancelNavigationFallback();
        _pageStarted = true;
        _loadRetryTimer?.cancel();
        if (mounted) _focusEpoch.value++;
        widget.onPageStarted?.call(url);
      },
      onPageFinished: (url) {
        _pageStarted = true;
        _loadRetryTimer?.cancel();
        if (mounted) _focusEpoch.value++;
        // 页面已经完成加载，恢复导航拦截（自定义 scheme / 外链确认框）。
        // 单 URL 源保持原生处理，后续 http/https 跳转也不再取消重放。
        if (!widget.keepNativeNavigation) {
          unawaited(_setNavigationInterceptionEnabled(true));
        }
        // 夜间暗化：webview_all 无 forceDark，用 CSS 滤镜近似
        if (mounted && AppConfig.instance.isNightTheme) {
          unawaited(controller.runJavaScript(_nightModeScript));
        }
        widget.onPageFinished?.call(url);
      },
      // 加载进度（对应原项目 onProgressChanged → progressBar）
      onProgress: (progress) => widget.onProgress?.call(progress),
      onNavigationRequest: _handleNavigationRequest,
      // 对应原项目：ReadRssActivity / WebViewActivity 都没有重写
      // onReceivedError（由 WebView 自己显示错误页），这里同样只记日志。
      onWebResourceError: (error) {
        if (error.isForMainFrame ?? false) {
          AppLog().put('VisibleWebView: 加载失败 ${error.description}');
          if (!widget.keepNativeNavigation) {
            unawaited(_setNavigationInterceptionEnabled(true));
          }
        }
      },
      // SSL 错误按原实现放行（onReceivedSslError → handler.proceed()）
      onSslAuthError: (request) => request.proceed(),
    );

    try {
      await wv.withWebViewTimeout(
        controller.setNavigationDelegate(navigationDelegate),
        'setNavigationDelegate',
      );
      _navigationDelegate = navigationDelegate;

      // 与上游 ReadRssActivity 对齐：http/https 交给 WebView 原生处理。
      // webview_all 默认会把主框架导航（含 301 重定向）取消后由 Dart 重放，
      // 首屏反复进入时可能卡在 http:// 地址。这里先关闭拦截；普通文章页在
      // 页面加载完成后再恢复，单 URL 源则一直保持关闭。
      await _setNavigationInterceptionEnabled(false);
    } catch (e) {
      AppLog().put('VisibleWebView: 装配导航回调失败', error: e);
      return;
    }

    // 页面脚本执行前注入：thisActivity + 长按图片通道 + 黑白名单拦截
    try {
      await wv.withWebViewTimeout(
        controller.addUserScript(
          WebViewUserScript(source: _buildStartupScript()),
        ),
        'addUserScript',
      );
    } catch (e) {
      AppLog().put('VisibleWebView: 注入启动脚本失败: $e');
    }

    if (source?.enableJs ?? false) {
      try {
        await wv.withWebViewTimeout(
          controller.addJavaScriptChannel(
            _imageChannel,
            onMessageReceived: (message) {
              if (message.message.isNotEmpty) {
                _showImageMenu(message.message);
              }
            },
          ),
          'addJavaScriptChannel',
        );
      } catch (e) {
        AppLog().put('VisibleWebView: 注册图片长按通道失败: $e');
      }
    }

    if (!mounted) return;
    setState(() => _ready = true);
    if (_isWindows) {
      // 等 WebViewWidget 完成首帧、WebView2 surface 附加后再发起导航。
      // 否则 Windows 上偶尔会出现 loadRequest 已返回、但 WebView2 没有
      // 任何 NavigationStarting/onPageStarted 事件的“假死”状态。
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    _disposePendingController();
    try {
      await _loadUrl(widget.initialUrl);
    } catch (e) {
      AppLog().put('VisibleWebView: 加载地址失败', error: e);
    }
  }

  /// 启动脚本：夜间主题标记 + 长按图片 + 黑白名单资源拦截
  String _buildStartupScript() {
    final isNight = AppConfig.instance.isNightTheme;
    final source = widget.rssSource;
    // 黑白名单转成 JS 字符串数组（与原实现一致：前缀匹配或整串正则匹配）
    String toJsList(String? raw) {
      if (raw == null || raw.trim().isEmpty) return '[]';
      final items = raw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .map((e) => "'${e.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}'")
          .join(',');
      return '[$items]';
    }

    final black = toJsList(source?.contentBlacklist);
    final white = toJsList(source?.contentWhitelist);

    return '''
(function() {
  var g = (typeof globalThis !== 'undefined') ? globalThis : window;
  g.thisActivity = { isNightTheme: function() { return $isNight; } };
  if (g.__legadoRssInit) return;
  g.__legadoRssInit = true;

  // 黑白名单：拦截 img.src / fetch / XHR（替代 shouldInterceptRequest）
  var black = $black;
  var white = $white;
  function hit(u) {
    for (var i = 0; i < this.length; i++) {
      var p = this[i];
      if (u.indexOf(p) === 0) return true;
      try { if (new RegExp(p).test(u)) return true; } catch (e) {}
    }
    return false;
  }
  function blocked(u) {
    if (!u) return false;
    if (black.length > 0) return hit.call(black, u);
    if (white.length > 0) return !hit.call(white, u);
    return false;
  }
  try {
    var d = Object.getOwnPropertyDescriptor(HTMLImageElement.prototype, 'src');
    if (d && d.set) {
      Object.defineProperty(HTMLImageElement.prototype, 'src', {
        get: d.get,
        set: function(v) { if (!blocked('' + v)) d.set.call(this, v); }
      });
    }
  } catch (e) {}
  try {
    var of = g.fetch;
    if (of) {
      g.fetch = function(input) {
        var u = (input && input.url) ? input.url : ('' + input);
        if (blocked(u)) return Promise.reject(new Error('blocked'));
        return of.apply(this, arguments);
      };
    }
  } catch (e) {}
  try {
    var oo = XMLHttpRequest.prototype.open;
    var os = XMLHttpRequest.prototype.send;
    XMLHttpRequest.prototype.open = function(m, u) {
      this.__legadoBlocked = blocked('' + u);
      return oo.apply(this, arguments);
    };
    XMLHttpRequest.prototype.send = function() {
      if (this.__legadoBlocked) return undefined;
      return os.apply(this, arguments);
    };
  } catch (e) {}

  // 长按图片：触摸 600ms / 桌面右键，通过通道回传 src
  function post(src) {
    try {
      if (g.$_imageChannel && g.$_imageChannel.postMessage) {
        g.$_imageChannel.postMessage(src);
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

  /// 切换 Android 端「原生导航拦截」开关
  ///
  /// `enabled = false` 时原生 `shouldOverrideUrlLoading` 返回 false，WebView 会
  /// 自己跟随重定向；`enabled = true` 时恢复 webview_all 默认行为，由 Dart 决定
  /// 是否放行（自定义 scheme、外链确认框依赖这个能力）。
  Future<void> _setNavigationInterceptionEnabled(bool enabled) async {
    final delegate = _navigationDelegate;
    if (delegate == null || _navigationInterceptionEnabled == enabled) return;
    try {
      final applied = await wv.setAndroidNavigationOverride(delegate, enabled);
      // 非 Android 平台没有这层拦截，保持原分支逻辑，避免误挡导航。
      if (applied) _navigationInterceptionEnabled = enabled;
    } catch (e) {
      AppLog().put('VisibleWebView: 切换导航拦截失败: $e');
    }
  }

  /// 导航到指定地址（先注入 Cookie，与 initState 中的顺序保持一致）
  Future<void> _loadUrl(String url) async {
    final controller = _controller;
    if (controller == null) return;
    final generation = ++_loadGeneration;
    _pageStarted = false;
    _loadAttempt = 0;
    _loadRetryTimer?.cancel();
    await _applyCookiesToWebView(url);
    await wv.loadUrl(controller, url, headers: widget.headers);
    _scheduleLoadRetry(url, generation);
  }

  void _scheduleLoadRetry(String url, int generation) {
    if (!_isWindows) return;
    _loadRetryTimer?.cancel();
    _loadRetryTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted ||
          generation != _loadGeneration ||
          _pageStarted ||
          _loadAttempt >= 2) {
        return;
      }
      unawaited(_retryLoad(url, generation));
    });
  }

  Future<void> _retryLoad(String url, int generation) async {
    final controller = _controller;
    if (controller == null) return;
    _loadAttempt++;
    try {
      await wv.loadUrl(controller, url, headers: widget.headers);
      if (!mounted || generation != _loadGeneration) return;
      _scheduleLoadRetry(url, generation);
    } catch (_) {
      // 重试失败时保留原页面；下一次重试或用户操作仍可继续。
    }
  }

  /// 注入 Cookie 到 WebView（对应原项目 CookieManager.applyToWebView Line 143-151）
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
      AppLog().put('VisibleWebView: 注入 Cookie 失败: $e');
    }
  }

  /// 导航拦截（对应原项目 shouldOverrideUrlLoading ReadRssActivity Line 478-519）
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

    // 首屏加载期间原生 shouldOverrideUrlLoading 返回 false，WebView 会自己
    // 继续加载当前 URL。此时 Dart 侧必须返回 prevent，否则 webview_all 还会
    // 用 loadRequest 再加载一次，造成重复请求甚至互相取消。
    if (!_navigationInterceptionEnabled) {
      final scheme = uri.scheme.toLowerCase();
      if (scheme != 'http' && scheme != 'https' && scheme != 'jsbridge') {
        // 自定义 scheme 仍然执行导入/外部打开逻辑（仅副作用，不重放导航）。
        await _handleShouldOverrideUrlLoading(uri);
      }
      return NavigationDecision.prevent;
    }

    final allowed = await _handleShouldOverrideUrlLoading(uri);
    if (allowed) {
      // `target="_blank"` 链接在 Windows 上被插件改为同窗导航后，WebView2
      // 可能丢弃「取消-恢复」的那次导航；允许后若迟迟没有 onPageStarted
      // 就主动补一次，避免首次点击有按压动画却不跳转。
      _scheduleNavigationFallback(request.url);
    }
    return allowed ? NavigationDecision.navigate : NavigationDecision.prevent;
  }

  /// 返回 true 表示放行，false 表示拦截
  Future<bool> _handleShouldOverrideUrlLoading(Uri uri) async {
    final source = widget.rssSource;

    // 对应原项目 shouldOverrideUrlLoading JS 规则
    final rule = source?.shouldOverrideUrlLoading;
    if (rule != null && rule.isNotEmpty) {
      // JS 规则由外层 _buildContentWebView 处理，此处直接允许
      // 因为 VisibleWebView 是 URL 模式，JS 规则拦截逻辑与内容 WebView 一致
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
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => OnLineImportActivity(url: uri.toString()),
            ),
          );
        }
        return false;
      default:
        // 对应原项目 Line 512-517: 非 http/https 弹出确认对话框
        if (mounted) {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text('jump_hint'.getString(context)),
              content: Text(
                'jump_to_other_app_confirm_arg'
                    .getString(context)
                    .replaceAll('%s', '$uri'),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text('cancel'.getString(context)),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text('confirm'.getString(context)),
                ),
              ],
            ),
          );
          if (confirmed == true) {
            final parsedUri = Uri.tryParse(uri.toString());
            if (parsedUri != null) {
              await launchUrl(parsedUri, mode: LaunchMode.externalApplication);
            }
          }
        }
        return false;
    }
  }

  /// 保存图片到下载目录（对应原项目 saveImage Line 265-272）
  Future<void> _saveImage(String webPic) async {
    try {
      final messenger = ScaffoldMessenger.of(context);
      final directory = await DownloadPathHelper.getDownloadDir();
      if (!mounted) return;

      final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      final filePath = '${directory.path}${Platform.pathSeparator}$fileName';

      if (webPic.startsWith('http')) {
        final ok = await UnifiedHttp().download(webPic, filePath);
        if (!ok) debugPrint('保存图片失败: ${UnifiedHttp().lastError}');
      } else if (webPic.startsWith('data:')) {
        final base64Data = webPic.split(',').last;
        final bytes = base64Decode(base64Data);
        final file = File(filePath);
        await file.writeAsBytes(bytes);
      } else {
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text('unsupported_image_format'.getString(context)),
          ),
        );
        return;
      }

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'save_image_success_with_arg'
                .getString(context)
                .replaceAll('%s', fileName),
          ),
        ),
      );
    } catch (e) {
      AppLog().put(
        'save_image_failed_with_arg'.getString(context).replaceAll('%s', '$e'),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'save_image_failed_with_arg'
                .getString(context)
                .replaceAll('%s', '$e'),
          ),
        ),
      );
    }
  }

  /// 长按图片弹出保存选项（由页面脚本通过 RssImageLongPress 通道回调）
  ///
  /// webview_all 没有 onLongPressHitTestResult，改为在注入脚本里做
  /// 长按检测（触摸 600ms / 桌面右键），把图片地址回传到这里。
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
                title: Text('save_image'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_saveImage(imgSrc));
                },
              ),
              ListTile(
                leading: const Icon(Icons.folder),
                title: Text('select_folder_to_save'.getString(context)),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_saveImage(imgSrc));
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
    final controller = _controller;
    // 对应原项目：控制器就绪前只显示加载中，不做额外的错误占位
    // （加载失败由 WebView 自己显示错误页）。
    if (!_ready || controller == null) {
      return const Center(child: CircularProgressIndicator());
    }
    // 夜间暗化：webview_all 无 forceDark，用注入的 CSS 近似
    //
    // Windows 上先让 WebView2 获得焦点，避免第一次点击只用于聚焦、
    // 链接需要点两次（详见 WebViewFocusGuard）。
    return wv.WebViewFocusGuard(
      refocus: _focusEpoch,
      child: WebViewWidget(controller: controller),
    );
  }
}
