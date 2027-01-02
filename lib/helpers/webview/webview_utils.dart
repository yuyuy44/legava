/// WebView 通用工具（webview_all 迁移后的公共逻辑）
///
/// webview_all 与 `webview_flutter` API 兼容：`WebViewController` +
/// `WebViewWidget` + `NavigationDelegate` + `JavaScriptChannel`。
/// 这里放各页面共用的少量封装，避免每个页面重复处理平台差异。
///
/// 从 flutter_inappwebview 迁出的原因（见提交 9473c3c5 / 9d427e86）：
/// - Windows 端 InAppWebView 在 WebView 释放后继续调用会卡死；
/// - flutter_inappwebview 要求 WebView 挂在 Widget 树中，上游那种纯后台
///   `BackstageWebView` 只能改成 Offstage/Overlay；
/// - webview_all 对 Android/iOS/Windows 的 API 更一致，缺失的
///   `onLoadResource` / `forceDark` / 同步 JS 接口改用 performance entries、
///   CSS 滤镜与 JS Channel 等价替代。
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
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

/// 夜间模式暗化 CSS（对齐上游：不做整页 invert，图片/视频/SVG 保持原色）
///
/// 旧实现用 `filter: invert(1) hue-rotate(180deg)` 再对媒体二次反相，
/// 但 background-image、内嵌 SVG image、iframe 内媒体等无法被二次反相，
/// 在深色模式下直接变成相反色。改为只声明 color-scheme 与背景/文字/链接色，
/// 媒体完全不参与滤镜。
const String darkModeCss = """
:root { color-scheme: dark; }
html, body {
  background-color: #121212 !important;
  color: #E8E8E8 !important;
}
a, a:link, a:visited { color: #8AB4F8 !important; }
input, textarea, select, button {
  background-color: #1E1E1E !important;
  color: #E8E8E8 !important;
}
""";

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
    this.onControllerReady,
  });

  final String html;

  /// 解析相对资源（图片等）的基地址
  final String? baseUrl;
  final bool javaScriptEnabled;
  final Future<NavigationDecision> Function(NavigationRequest request)?
  onNavigationRequest;

  /// 页面加载完成回调（用于收起 loading）
  final void Function()? onPageFinished;

  /// 控制器就绪但尚未加载 HTML：供调用方注册 JS Channel / 注入桥。
  final void Function(WebViewController controller)? onControllerReady;

  @override
  State<SimpleHtmlWebView> createState() => _SimpleHtmlWebViewState();
}

class _SimpleHtmlWebViewState extends State<SimpleHtmlWebView> {
  WebViewController? _controller;

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _init() async {
    final controller = await createWebViewController(
      javaScriptEnabled: widget.javaScriptEnabled,
    );
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: widget.onNavigationRequest,
        onPageStarted: (_) {},
        onPageFinished: (_) {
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
    // 必须在 loadHtml 之前注册 JS Channel，否则首屏内联 onclick 调用会丢失
    widget.onControllerReady?.call(controller);
    setState(() => _controller = controller);
    await loadHtml(controller, widget.html, baseUrl: widget.baseUrl);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return WebViewWidget(controller: controller);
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
