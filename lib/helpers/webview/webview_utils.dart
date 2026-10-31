/// WebView 通用工具（webview_all 迁移后的公共逻辑）
///
/// webview_all 与 `webview_flutter` API 兼容：`WebViewController` +
/// `WebViewWidget` + `NavigationDelegate` + `JavaScriptChannel`。
/// 这里放各页面共用的少量封装，避免每个页面重复处理平台差异。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_all/webview_all.dart';
import 'package:webview_all_android/webview_all_android.dart';

/// WebView 平台不可用（原生插件未注册 / 未安装 WebView2 运行时）
///
/// 典型报错：
/// `PlatformException(channel-error, Unable to establish connection on channel:
/// "com.abandoft.pigeon.webview_all_windows.WindowsWebViewHostApi.createWebView")`
class WebViewUnavailableError implements Exception {
  WebViewUnavailableError(this.cause);

  final Object cause;

  @override
  String toString() => 'WebView 不可用: $cause';
}

/// 单次原生调用的超时时间
///
/// 原生插件没注册时通道调用会**永远挂住**（既不返回也不抛错），页面就变成
/// 「一直转圈/空白」。加超时把它变成可见的错误，并能从错误信息里看出
/// 具体卡在哪一次调用上。
const Duration kWebViewCallTimeout = Duration(seconds: 15);

/// 带超时地执行一次 WebView 原生调用
///
/// [step] 只用于错误信息，说明这是哪一步（如 `setNavigationDelegate`）。
Future<T> withWebViewTimeout<T>(Future<T> future, String step) async {
  try {
    return await future.timeout(kWebViewCallTimeout);
  } on TimeoutException {
    throw WebViewUnavailableError(
      TimeoutException('$step 超过 ${kWebViewCallTimeout.inSeconds} 秒没有响应'),
    );
  }
}

/// 获取 WebView 的默认 User-Agent（对应上游 `WebSettings.getDefaultUserAgent`）
///
/// 不再为此创建临时 WebView：`WebViewController()` 会立刻向原生发
/// `createWebView`，在没有真实页面的启动阶段既浪费资源，又可能在
/// 原生插件尚未就绪时抛 channel-error。直接返回 null，
/// 调用方回退到 `AppConfig.userAgent` / `HttpHelper.defaultUserAgent`。
Future<String?> webViewDefaultUserAgent() async => null;

/// 创建配置好的 WebViewController
///
/// - [javaScriptEnabled] 对应原 `javaScriptEnabled` 设置；
/// - [userAgent] 非空时覆盖 UA（对应原 `settings.userAgentString`）。
/// 平台不可用（或原生调用挂住）时抛 [WebViewUnavailableError]，
/// 页面可据此显示提示而不是永远转圈。
Future<WebViewController> createWebViewController({
  bool javaScriptEnabled = true,
  String? userAgent,
  bool zoomEnabled = false,
}) async {
  try {
    final controller = WebViewController();
    await withWebViewTimeout(
      controller.setJavaScriptMode(
        javaScriptEnabled
            ? JavaScriptMode.unrestricted
            : JavaScriptMode.disabled,
      ),
      'setJavaScriptMode',
    );
    // 对齐上游 WebViewPool：MIXED_CONTENT_ALWAYS_ALLOW。
    // HTTPS 页面加载 HTTP 图片/脚本时，Android 默认会拦截（NEVER_ALLOW），
    // 表现为资源一直加载、页面不完整甚至像卡死。书源/订阅源大量依赖 http
    // 资源，因此这里与上游保持一致，显式放开。
    final platform = controller.platform;
    if (platform is AndroidWebViewController) {
      await withWebViewTimeout(
        platform.setMixedContentMode(MixedContentMode.alwaysAllow),
        'setMixedContentMode',
      );
    }
    if (userAgent != null && userAgent.isNotEmpty) {
      await withWebViewTimeout(
        controller.setUserAgent(userAgent),
        'setUserAgent',
      );
    }
    if (!zoomEnabled) {
      await withWebViewTimeout(controller.enableZoom(false), 'enableZoom');
    }
    return controller;
  } catch (e) {
    // 原生插件未注册（未全量重建）或缺少 WebView2 运行时
    throw WebViewUnavailableError(e);
  }
}

/// 加载 URL（带请求头 / 方法 / 请求体）
///
/// 对应原 `URLRequest(url: WebUri(url), headers: headerMap)` 与
/// `loadUrl(urlRequest:)`；`webview_all` 统一为 `loadRequest`。
Future<void> loadUrl(
  WebViewController controller,
  String url, {
  Map<String, String>? headers,
  LoadRequestMethod method = LoadRequestMethod.get,
  Uint8List? body,
}) {
  return withWebViewTimeout(
    controller.loadRequest(
      Uri.parse(url),
      method: method,
      headers: headers ?? const <String, String>{},
      body: body,
    ),
    'loadRequest($url)',
  );
}

/// 加载 HTML（可带 baseUrl，用于相对资源解析）
Future<void> loadHtml(
  WebViewController controller,
  String html, {
  String? baseUrl,
}) {
  return withWebViewTimeout(
    controller.loadHtmlString(
      html,
      baseUrl: (baseUrl == null || baseUrl.isEmpty) ? null : baseUrl,
    ),
    'loadHtmlString',
  );
}

/// 判断是否应当交给系统/下载器处理（webview_all 没有 `onDownloadStart`）
///
/// 上游 `setDownloadListener` 能拿到带 `Content-Disposition` 的响应；
/// 新插件没有该回调，只能在**导航发起时**按扩展名/协议拦截。
/// 覆盖常见资源类型，避免点下载链接后 WebView 显示「无法访问此页面」。
bool isLikelyDownloadUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  if (uri.scheme == 'blob' || uri.scheme == 'data') return true;
  final path = uri.path.toLowerCase();
  const extensions = <String>[
    '.zip',
    '.rar',
    '.7z',
    '.tar',
    '.gz',
    '.apk',
    '.exe',
    '.msi',
    '.dmg',
    '.pdf',
    '.epub',
    '.mobi',
    '.azw3',
    '.txt',
    '.doc',
    '.docx',
    '.xls',
    '.xlsx',
    '.ppt',
    '.pptx',
    '.mp3',
    '.m4a',
    '.flac',
    '.wav',
    '.mp4',
    '.mkv',
    '.avi',
    '.rmvb',
    '.torrent',
  ];
  return extensions.any(path.endsWith);
}

/// 导航请求是否应由应用层处理。
///
/// Android/Windows 插件只在主框架回调 `onNavigationRequest`；iOS 的
/// `WKWebView` 会对 iframe、广告等子框架也回调
/// `decidePolicyForNavigationAction`。上游 `shouldOverrideUrlLoading` 只处理
/// 主框架；如果子框架也执行 JS 规则、弹确认框，会把整页加载拖慢甚至卡住。
/// 因此子框架一律交给 WebView 自己处理。
bool shouldHandleNavigationRequest(NavigationRequest request) =>
    request.isMainFrame;

/// 把 Cookie 写入 WebView，失败或超时都不阻塞页面加载。
///
/// `WKHTTPCookieStore.setCookie` / Android `CookieManager.setCookie` 都是跨
/// 平台调用。串行 await 多个 Cookie 时，只要其中一个迟迟不返回，后面的
/// `loadUrl` 就永远不会发起，表现就是页面一直转圈。这里并行写入，并给每个
/// 写入加超时，尽量不影响首屏。
Future<void> applyCookiesToWebView({
  required WebViewCookieManager cookieManager,
  required String cookieStr,
  required String host,
  Duration timeout = const Duration(seconds: 3),
}) async {
  final futures = <Future<void>>[];
  for (final cookie in cookieStr.split(';')) {
    final trimmed = cookie.trim();
    final eqIndex = trimmed.indexOf('=');
    if (eqIndex <= 0) continue;
    final name = trimmed.substring(0, eqIndex).trim();
    final value = trimmed.substring(eqIndex + 1).trim();
    futures.add(
      Future<void>.sync(
        () => cookieManager.setCookie(
          WebViewCookie(name: name, value: value, domain: host, path: '/'),
        ),
      ).timeout(timeout, onTimeout: () {}),
    );
  }
  if (futures.isEmpty) return;
  try {
    await Future.wait(futures);
  } catch (_) {
    // Cookie 只是登录态补充，写失败不应让页面停在加载中。
  }
}

/// 开启/关闭 Android 原生 `shouldOverrideUrlLoading` 的同步拦截
///
/// `webview_all` 一旦设置了 `NavigationDelegate.onNavigationRequest`，就会让
/// 原生 `shouldOverrideUrlLoading` 同步返回 true：主框架导航（包括
/// HTTP→HTTPS 301 重定向）会被取消，再由 Dart 侧通过 `loadRequest` 重放。
/// 上游 `ReadRssActivity` 对 http/https 返回 false，交给 WebView 自己处理。
///
/// 首屏加载期间传 `enabled = false`，让 WebView 原生跟随重定向；普通文章页
/// 可在页面加载完成后再恢复 true，保留自定义 scheme 的拦截能力。单 URL 源
/// 可以一直保持 false，后续 http/https 跳转也交给 WebView 自己处理。
///
/// 返回是否真的应用到了 Android 原生层；非 Android 平台返回 false，调用方
/// 不应据此改变 Dart 侧的分支判断。
Future<bool> setAndroidNavigationOverride(
  NavigationDelegate delegate,
  bool enabled,
) async {
  final platform = delegate.platform;
  if (platform is! AndroidNavigationDelegate) return false;
  await withWebViewTimeout(
    platform.androidWebViewClient
        .setSynchronousReturnValueForShouldOverrideUrlLoading(enabled),
    enabled ? 'enableNavigationOverride' : 'disableNavigationOverride',
  );
  return true;
}

/// 夜间模式暗化 CSS（对应原 `forceDark: ForceDark.ON`）
///
/// webview_all 没有 forceDark 设置，用 CSS 滤镜近似：
/// 反色 + 反相图片/视频，观感与系统暗化接近，且可被源的样式覆盖。
const String darkModeCss = '''
html { filter: invert(1) hue-rotate(180deg); background: #121212; }
img, video, iframe, canvas, svg { filter: invert(1) hue-rotate(180deg); }
''';

/// 把 CSS 注入 HTML 的 `<head>`（没有 head 则前置）
String injectCss(String html, String css) {
  if (html.isEmpty || css.isEmpty) return html;
  final style = '<style>$css</style>';
  final headIndex = html.indexOf('<head>');
  if (headIndex >= 0) {
    final insertAt = headIndex + '<head>'.length;
    return '${html.substring(0, insertAt)}$style${html.substring(insertAt)}';
  }
  final headUpper = html.indexOf('<HEAD>');
  if (headUpper >= 0) {
    final insertAt = headUpper + '<HEAD>'.length;
    return '${html.substring(0, insertAt)}$style${html.substring(insertAt)}';
  }
  return '$style$html';
}

/// Windows 上让 WebView2 在用户点击前先获得焦点。
///
/// WebView2 的鼠标输入由插件通过 `SendMouseInput` 注入。插件在鼠标按下时
/// 会先 `MoveFocus` 把焦点从 Flutter 转到 WebView2，再发送鼠标事件；首次
/// 点击时这次焦点切换偶尔会吞掉点击，表现为链接/按钮需要点两次。
///
/// 这里在 WebView 的 surface attach 后，把 Flutter 焦点主动交给子树里的
/// WebView FocusNode（插件内部 `debugLabel` 为 `Windows WebView`），并在
/// 页面开始/结束加载、鼠标移入时确认一次。
///
/// 注意：**不要周期性 `unfocus()` + `requestFocus()`**。那会主动触发
/// 插件 `onFocusChange(false/true)` → 原生 `SetFocus(false/true)`，正好与
/// 用户点击时的焦点切换撞车，反而吞掉第一次点击。只在节点尚未获得焦点
/// 且原生未接管（主焦点不是 rootScope）时请求一次。非 Windows 平台原样
/// 返回 [child]。
///
/// 升级插件时不要顺手删掉这层：`webview_all` 1.4.6 / 1.4.7 的 Windows 改动
/// 只涉及 WebView2 环境配置的复用与清理（`windows_host_api.cc` 与新增的
/// `environment_request.h`），鼠标注入路径（`MoveFocus` + `last_cursor_pos_`）
/// 未动，1.4.7 下「首次点击被吞」仍会复现。判断依据：比较
/// `webview_all_windows-<旧版本>` 与 `<新版本>` 的 `windows/src` 与
/// `lib/src/windows_webview_controller.dart` 里是否出现 focus/mouse/cursor
/// 相关改动。
class WebViewFocusGuard extends StatefulWidget {
  const WebViewFocusGuard({super.key, required this.child, this.refocus});

  final Widget child;

  /// 页面开始/结束加载时通知，用于重新确认 WebView2 焦点。
  ///
  /// 页面跳转后原生焦点可能重新回到 Flutter，仅靠挂载时的一次聚焦不够。
  final Listenable? refocus;

  @override
  State<WebViewFocusGuard> createState() => _WebViewFocusGuardState();
}

class _WebViewFocusGuardState extends State<WebViewFocusGuard> {
  static const Duration _pollInterval = Duration(milliseconds: 100);
  static const int _maxAttempts = 20;

  FocusScopeNode? _scopeNode;
  Timer? _focusTimer;
  int _attempts = 0;

  /// 最近一次鼠标在守卫区域内的全局位置。
  ///
  /// webview_all 的 Windows 实现只在 hover/move 时更新原生
  /// `last_cursor_pos_`，鼠标按下时直接复用该值。若页面在鼠标下方出现
  /// （用户点开页面后没有移动鼠标），Flutter 不会产生真实的 hover 事件，
  /// 原生坐标仍是初始的 (0,0)，第一次点击的 down/up 会落在不同位置而被
  /// 丢弃，表现为“要点两次”。这里在鼠标进入/页面加载完成时补发一次
  /// hover，让插件在用户按下前同步坐标。
  Offset? _lastPointerPosition;
  int _lastPointerDevice = 0;
  int _lastPointerViewId = 0;
  int _pointerButtons = 0;
  bool _pointerInside = false;
  bool _pointerSyncScheduled = false;

  /// 合成 hover 用的指针 id，避免与真实按下的指针共用 hit test 记录。
  static const int _syntheticHoverPointer = 0x7FFFFFF0;

  bool get _enabled => Platform.isWindows;

  @override
  void initState() {
    super.initState();
    if (!_enabled) return;
    _scopeNode = FocusScopeNode(debugLabel: 'WebView focus scope');
    widget.refocus?.addListener(_handleRefocus);
    _startFocusPolling();
  }

  @override
  void didUpdateWidget(covariant WebViewFocusGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refocus != widget.refocus) {
      oldWidget.refocus?.removeListener(_handleRefocus);
      widget.refocus?.addListener(_handleRefocus);
    }
  }

  /// 轮询等待 WebView surface attach。
  ///
  /// 插件只有在 surface 完成绘制后才会把内部 FocusNode 的
  /// `canRequestFocus` 置为 true；过早请求焦点会被忽略。
  void _startFocusPolling() {
    _focusTimer?.cancel();
    _attempts = 0;
    _focusTimer = Timer.periodic(_pollInterval, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_ensureFocus()) {
        timer.cancel();
        _focusTimer = null;
        return;
      }
      _attempts++;
      if (_attempts >= _maxAttempts) {
        timer.cancel();
        _focusTimer = null;
      }
    });
  }

  void _handleRefocus() {
    if (!_enabled || !mounted) return;
    if (!_ensureFocus()) {
      // surface 还没挂上，重新开始轮询。
      _startFocusPolling();
    }
  }

  void _handlePointerEnter(PointerEnterEvent event) {
    if (event.pointer == _syntheticHoverPointer) return;
    _rememberPointer(event);
    _schedulePointerSync();
  }

  void _handlePointerHover(PointerHoverEvent event) {
    if (event.pointer == _syntheticHoverPointer) return;
    _rememberPointer(event);
  }

  void _handlePointerExit(PointerExitEvent event) {
    if (event.pointer == _syntheticHoverPointer) return;
    _pointerInside = false;
    _pointerButtons = 0;
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (event.pointer == _syntheticHoverPointer) return;
    _rememberPointer(event);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer == _syntheticHoverPointer) return;
    _rememberPointer(event);
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer == _syntheticHoverPointer) return;
    _rememberPointer(event);
    // 抬起后补一次，保证下一次按下前原生坐标是最新的。
    _schedulePointerSync();
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer == _syntheticHoverPointer) return;
    _pointerButtons = 0;
  }

  void _rememberPointer(PointerEvent event) {
    if (event.kind == PointerDeviceKind.touch) return;
    _lastPointerPosition = event.position;
    _lastPointerDevice = event.device;
    _lastPointerViewId = event.viewId;
    _pointerButtons = event.buttons;
    _pointerInside = true;
  }

  /// 补发一次 hover，让 webview_all 更新原生 `last_cursor_pos_`。
  ///
  /// 用 microtask 延迟，避免在 MouseTracker 回调里重入指针分发。
  void _schedulePointerSync() {
    if (!_enabled || !mounted || !_pointerInside) return;
    if (_pointerSyncScheduled) return;
    _pointerSyncScheduled = true;
    scheduleMicrotask(() {
      _pointerSyncScheduled = false;
      _syncPluginPointer();
    });
  }

  void _syncPluginPointer() {
    if (!_enabled || !mounted || !_pointerInside) return;
    // 按住鼠标时真实的 move 事件已经在同步坐标，补发会插入额外的移动。
    if (_pointerButtons != 0) return;
    final position = _lastPointerPosition;
    if (position == null) return;
    GestureBinding.instance.handlePointerEvent(
      PointerHoverEvent(
        pointer: _syntheticHoverPointer,
        kind: PointerDeviceKind.mouse,
        device: _lastPointerDevice,
        position: position,
        viewId: _lastPointerViewId,
      ),
    );
  }

  /// 把焦点交给子树里第一个可聚焦节点（即 WebView 自己的 FocusNode）。
  ///
  /// 返回 false 表示节点还没出现（surface 未 attach）。
  /// 原生 WebView2 接管焦点后 Flutter 主焦点会回到 rootScope，此时不能再
  /// requestFocus，否则会把焦点从原生抢回 Flutter。
  bool _ensureFocus() {
    final node = _firstFocusableNode();
    if (node == null) return false;
    // surface 已挂上（节点可聚焦），此时补一次 hover 能让插件真正收到坐标。
    _schedulePointerSync();
    final primary = FocusManager.instance.primaryFocus;
    if (primary == FocusManager.instance.rootScope) {
      return true;
    }
    if (!node.hasFocus) {
      node.requestFocus();
    }
    return true;
  }

  FocusNode? _firstFocusableNode() {
    final scope = _scopeNode;
    if (scope == null) return null;
    for (final node in scope.traversalDescendants) {
      if (!node.canRequestFocus || node.skipTraversal) continue;
      return node;
    }
    return null;
  }

  @override
  void dispose() {
    widget.refocus?.removeListener(_handleRefocus);
    _focusTimer?.cancel();
    _focusTimer = null;
    _scopeNode?.dispose();
    _scopeNode = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = _scopeNode;
    if (scope == null) return widget.child;
    return FocusScope(
      node: scope,
      child: Listener(
        // 只用于跟踪真实鼠标按键状态：按下期间不能再补发 hover，否则
        // down/up 之间插入一次移动会把点击取消（表现为有按压动画但不跳转）。
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerUp,
        onPointerCancel: _handlePointerCancel,
        child: MouseRegion(
          // 焦点被工具栏/弹窗拿走后再移回 WebView 时补一次，避免下一次点击
          // 又变成“第一次点击只用来聚焦”。只补请求，不主动 unfocus。
          onEnter: (event) {
            _handlePointerEnter(event);
            _ensureFocus();
          },
          onHover: _handlePointerHover,
          onExit: _handlePointerExit,
          child: widget.child,
        ),
      ),
    );
  }
}

/// 只读 HTML 的简易 WebView（用于弹窗/详情页展示富文本）
///
/// 对应原 `InAppWebView(initialData: ..., initialSettings: ...)`：
/// 控制器异步创建后 `loadHtmlString`，不支持缩放、可拦截导航。
class SimpleHtmlWebView extends StatefulWidget {
  const SimpleHtmlWebView({
    super.key,
    required this.html,
    this.baseUrl,
    this.javaScriptEnabled = true,
    this.onNavigationRequest,
    this.onPageFinished,
  });

  final String html;

  /// 解析相对资源（图片等）的基地址
  final String? baseUrl;
  final bool javaScriptEnabled;
  final Future<NavigationDecision> Function(NavigationRequest request)?
  onNavigationRequest;

  /// 页面加载完成回调（用于收起 loading）
  final void Function()? onPageFinished;

  @override
  State<SimpleHtmlWebView> createState() => _SimpleHtmlWebViewState();
}

class _SimpleHtmlWebViewState extends State<SimpleHtmlWebView> {
  WebViewController? _controller;

  /// 页面开始/结束加载时递增，通知 WebViewFocusGuard 重新确认 WebView2 焦点。
  final ValueNotifier<int> _focusEpoch = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  @override
  void dispose() {
    _focusEpoch.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final controller = await createWebViewController(
      javaScriptEnabled: widget.javaScriptEnabled,
    );
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: widget.onNavigationRequest,
        onPageStarted: (_) {
          if (mounted) _focusEpoch.value++;
        },
        onPageFinished: (_) {
          if (mounted) _focusEpoch.value++;
          widget.onPageFinished?.call();
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame ?? false) widget.onPageFinished?.call();
        },
        // 对应原 onReceivedSslError → handler.proceed()
        onSslAuthError: (request) => request.proceed(),
      ),
    );
    if (!mounted) return;
    setState(() => _controller = controller);
    await loadHtml(controller, widget.html, baseUrl: widget.baseUrl);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return WebViewFocusGuard(
      refocus: _focusEpoch,
      child: WebViewWidget(controller: controller),
    );
  }
}

/// 等待页面加载完成的简易封装（超时返回 false）
///
/// webview_all 没有 `onLoadStop` 的同步 Future，页面加载靠
/// `NavigationDelegate.onPageFinished`，这里提供一次性等待。
class PageLoadWaiter {
  final Completer<bool> _completer = Completer<bool>();
  Timer? _timer;

  PageLoadWaiter({Duration timeout = const Duration(seconds: 30)}) {
    _timer = Timer(timeout, () {
      if (!_completer.isCompleted) _completer.complete(false);
    });
  }

  Future<bool> get future => _completer.future;

  /// 页面加载完成（由 onPageFinished 调用）
  void complete() {
    _timer?.cancel();
    if (!_completer.isCompleted) _completer.complete(true);
  }

  /// 加载失败/取消
  void fail() {
    _timer?.cancel();
    if (!_completer.isCompleted) _completer.complete(false);
  }

  void dispose() {
    _timer?.cancel();
    if (!_completer.isCompleted) _completer.complete(false);
  }
}
