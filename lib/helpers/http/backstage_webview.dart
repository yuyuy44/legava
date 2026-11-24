/// 后台 WebView - 对应原项目的 help/http/BackstageWebView.kt
///
/// 优先由 [BackstageWebViewHelper] 用 `OffscreenWebViewSession` 在 Widget 树外
/// 运行；[BackstageWebViewRunner] 负责加载 → JS/嗅探 → 回调 → 销毁。
/// 本类保留 `getStrResponse` / `buildWidget` 作为平台不支持离屏时的回退。
///
/// 能力差异（webview_all 相对旧插件）：
/// - `OnLoadResource` 由 `setRequestDelegate` 在原生 HTTP(S) 请求发出时观察，
///   `performance.getEntriesByType('resource')` 仅作 delegate 不可用时的兜底；
/// - 没有 `cacheMode` / `blockNetworkImage` / `forceDark`，相关设置不再生效；
/// - `shouldOverrideUrlLoading` 由 `NavigationDelegate.onNavigationRequest`
///   + `NavigationDecision.prevent` 等价实现。
library;

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:webview_all/webview_all.dart';

import 'str_response.dart';
import 'cookie_store.dart';
import 'http_helper.dart'; // HttpHelper.currentUserAgent（UA 兜底）

import 'package:legava/helpers/webview/webview_utils.dart' as wv;
import 'package:legava/utils/java_regex.dart'; // JavaRegex（Java 内联标志兼容层）
import 'package:legava/utils/network_utils.dart';

/// 回调接口 - 对应原项目的 abstract class Callback
abstract class BackstageWebViewCallback {
  /// 成功回调 - 对应原项目: abstract fun onResult(response: StrResponse)
  void onResult(StrResponse response);

  /// 错误回调 - 对应原项目: abstract fun onError(error: Throwable)
  void onError(dynamic error);
}

/// 后台 WebView
///
/// 对应原项目: io.legado.app.help.http.BackstageWebView
class BackstageWebView {
  /// URL地址 - 对应原项目: private val url: String? = null
  final String? url;

  /// HTML内容 - 对应原项目: private val html: String? = null
  final String? html;

  /// 编码格式 - 对应原项目: private val encode: String? = null
  final String? encode;

  /// 标签（用于保存Cookie）- 对应原项目: private val tag: String? = null
  final String? tag;

  /// 请求头 - 对应原项目: private val headerMap: Map< String, String >? = null
  final Map<String, String>? headerMap;

  /// 资源正则表达式（用于嗅探资源URL）- 对应原项目: private val sourceRegex: String? = null
  final String? sourceRegex;

  /// 覆盖URL正则表达式（用于拦截特定URL）- 对应原项目: private val overrideUrlRegex: String? = null
  final String? overrideUrlRegex;

  /// JavaScript代码 - 对应原项目: private val javaScript: String? = null
  final String? javaScript;

  /// 延迟时间（毫秒）- 对应原项目: private val delayTime: Long = 0
  final int delayTime;

  /// 优先使用缓存 - 对应原项目: private val cacheFirst: Boolean = false
  ///
  /// 为 true 时 WebView 走 `LOAD_CACHE_ELSE_NETWORK`（上游
  /// BackstageWebView 的 cacheFirst 语义）。
  final bool cacheFirst;

  /// 控制器就绪回调：供 @webjs Promise RPC 在页面加载前注册 JS Channel
  final void Function(WebViewController controller)? onControllerReady;

  /// 回调 - 对应原项目: private var callback: Callback? = null
  BackstageWebViewCallback? _callback;

  /// WebView控制器 - 对应原项目: private var mWebView: WebView? = null
  /// 是否走嗅探模式（配了 sourceRegex / overrideUrlRegex）
  bool get _useSnifferMode => sourceRegex != null || overrideUrlRegex != null;

  /// 定时器 - 对应原项目: private val mHandler = Handler(Looper.getMainLooper())
  Timer? _timer;

  /// 是否重定向 - 对应原项目: private var isRedirect = false
  bool _isRedirect = false;

  /// 默认JavaScript代码（获取页面HTML）- 对应原项目: const val JS = "document.documentElement.outerHTML"
  static const String defaultJs = 'document.documentElement.outerHTML';

  /// 引用正则（移除首尾引号）- 对应原项目: private val quoteRegex = "^\"|\"$".toRegex()
  static final RegExp quoteRegex = RegExp(r'^"|"$$');

  /// 超时时间（毫秒）- 对应原项目: withTimeout(60000L)
  static const int timeout = 60000;

  /// 构造函数
  BackstageWebView({
    this.url,
    this.html,
    this.encode,
    this.tag,
    this.headerMap,
    this.sourceRegex,
    this.overrideUrlRegex,
    this.javaScript,
    this.delayTime = 0,
    this.cacheFirst = false,
    this.onControllerReady,
  });

  /// 获取字符串响应
  ///
  /// ⚠️ **重要说明**：
  /// Flutter 的 WebView 必须嵌入 Widget 树才能工作。
  /// 此方法会自动创建隐藏的 Overlay 来承载 WebView。
  ///
  /// [context] BuildContext（用于获取 Overlay）
  ///
  /// 对应原项目: suspend fun getStrResponse(): StrResponse = withTimeout(60000L) { ... }
  Future<StrResponse> getStrResponse(BuildContext context) async {
    final completer = Completer<StrResponse>();
    OverlayEntry? overlayEntry;
    bool isCompleted = false;

    // 设置回调 - 对应原项目: callback = object : Callback() { ... }
    _callback = _FutureCallback(
      completer: completer,
      onDestroy: () {
        _destroy();
        // 移除 Overlay Entry
        overlayEntry?.remove();
      },
    );

    // 创建隐藏的 Widget（使用 Offstage）- 对齐原项目的 runOnUI + load()
    final widget = Offstage(
      child: buildWidget(
        onSuccess: (response) {
          // 成功回调
          if (!isCompleted) {
            isCompleted = true;
            completer.complete(response);
            // 移除 Overlay Entry
            overlayEntry?.remove();
          }
        },
        onError: (error) {
          // 错误回调
          if (!isCompleted) {
            isCompleted = true;
            completer.completeError(error);
            // 移除 Overlay Entry
            overlayEntry?.remove();
          }
        },
      ),
    );

    try {
      // 创建 Overlay Entry
      overlayEntry = OverlayEntry(builder: (context) => widget);

      // 插入到 Overlay（使用 rootOverlay 确保在最顶层）
      Overlay.of(context, rootOverlay: true).insert(overlayEntry);

      // 调试日志已移除：WebView 启动信息在换源并行场景下产生大量控制台输出，导致 IDE 卡顿
    } catch (e) {
      // 如果插入失败，立即返回错误
      if (!isCompleted) {
        isCompleted = true;
        completer.completeError(Exception('无法创建 WebView: $e'));
        _destroy();
      }
    }

    // 等待结果（对应原项目的 withTimeout(60000L)）
    return await completer.future.timeout(
      const Duration(seconds: 60),
      onTimeout: () {
        _destroy();
        overlayEntry?.remove();
        throw TimeoutException('WebView 执行超时（60秒）');
      },
    );
  }

  /// 创建 WebView Widget
  ///
  /// 对应原项目: @Throws(AndroidRuntimeException::class) private fun load()
  Widget buildWidget({
    required void Function(StrResponse) onSuccess,
    required void Function(dynamic) onError,
  }) {
    // 设置回调
    _callback = _SimpleCallback(
      onSuccess: onSuccess,
      onError: onError,
      onDestroy: _destroy,
    );

    return _BackstageWebViewWidget(webView: this);
  }

  /// 加载内容
  ///
  /// 对应原项目: @Throws(AndroidRuntimeException::class) private fun load()
  Future<void> _load(WebViewController controller) async {
    try {
      // 在加载 URL 前注入 Cookie（对应原项目 CookieManager.applyToWebView）
      final loadUrl = url ?? '';
      if (loadUrl.isNotEmpty) {
        await _applyCookiesToWebView(loadUrl);
      }

      // 对应原项目: when { !html.isNullOrEmpty() -> ... else -> ... }
      if (html != null && html!.isNotEmpty) {
        if (url == null || url!.isEmpty) {
          // webView.loadData(html, "text/html", getEncoding())
          unawaited(wv.loadHtml(controller, html!));
        } else {
          // webView.loadDataWithBaseURL(url, html, "text/html", getEncoding(), url)
          unawaited(wv.loadHtml(controller, html!, baseUrl: url));
        }
      } else if (url != null && url!.isNotEmpty) {
        // webView.loadUrl(url!![, headerMap])
        unawaited(wv.loadUrl(controller, url!, headers: headerMap));
      }
    } catch (e) {
      _callback?.onError(e);
    }
  }

  /// 获取JavaScript代码
  ///
  /// 对应原项目: private fun getJs(): String { ... return JS }
  String _getJs() {
    if (javaScript != null && javaScript!.isNotEmpty) {
      return javaScript!;
    }
    return defaultJs;
  }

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
      // 调试日志已移除：Cookie 注入信息在换源并行场景下产生大量控制台输出
    } catch (e) {
      // Cookie 注入失败不中断流程
    }
  }

  /// 保存Cookie
  ///
  /// 对应原项目: private fun setCookie(url: String) { ... CookieStore.setCookie(it, cookie) }
  Future<void> _saveCookie(String url) async {
    if (tag == null) return;

    try {
      // 对应原项目: val cookie = CookieManager.getInstance().getCookie(url)
      final cookieManager = WebViewCookieManager();
      final cookies = await cookieManager.getCookies(domain: Uri.parse(url));

      // 构建Cookie字符串
      final cookieBuilder = StringBuffer();
      for (var i = 0; i < cookies.length; i++) {
        if (i > 0) cookieBuilder.write(';');
        cookieBuilder.write('${cookies[i].name}=${cookies[i].value}');
      }

      // 保存到CookieStore
      // 对应原项目: Coroutine.async(executeContext = IO) { CookieStore.setCookie(it, cookie) }
      if (cookieBuilder.isNotEmpty) {
        cookieStore.setCookie(tag!, cookieBuilder.toString());
        // 调试日志已移除：Cookie 内容可能很长，换源并行场景下产生大量控制台输出
      }
    } catch (e) {
      // Cookie 保存失败不中断流程
    }
  }

  /// 销毁WebView
  ///
  /// 对应原项目: private fun destroy() { mWebView?.destroy(); mWebView = null }
  void _destroy() {
    _timer?.cancel();
    _timer = null;

    _callback = null;
    _isRedirect = false;
  }

  /// 构建字符串响应
  ///
  /// 对应原项目: private fun buildStrResponse(content: String): StrResponse
  StrResponse _buildStrResponse(String content, String currentUrl) {
    if (!_isRedirect) {
      // 对应原项目: return StrResponse(url, content)
      return StrResponse(
        url: currentUrl,
        code: 200,
        message: 'OK',
        body: content,
      );
    }

    // 处理重定向
    // 对应原项目:
    // val originResponse = Response.Builder().code(302)...build()
    // val response = Response.Builder().code(200)...priorResponse(originResponse).build()
    // return StrResponse(response, content)
    //
    // Flutter优化：Dio自动处理重定向，StrResponse.url字段已记录最终URL
    return StrResponse(
      url: currentUrl, // currentUrl 已经是重定向后的最终URL
      code: 200,
      message: 'OK',
      body: content,
    );
  }
}

/// Future回调实现 - 用于 getStrResponse()
class _FutureCallback implements BackstageWebViewCallback {
  final Completer<StrResponse> completer;
  final void Function() onDestroy;

  _FutureCallback({required this.completer, required this.onDestroy});

  @override
  void onResult(StrResponse response) {
    // 对应原项目: if (!block.isCompleted) { block.resume(response) }
    if (!completer.isCompleted) {
      completer.complete(response);
      onDestroy();
    }
  }

  @override
  void onError(dynamic error) {
    // 对应原项目: if (!block.isCompleted) block.resumeWithException(error)
    if (!completer.isCompleted) {
      completer.completeError(error);
      onDestroy();
    }
  }
}

/// 简单回调实现 - 用于 buildWidget()
class _SimpleCallback implements BackstageWebViewCallback {
  final void Function(StrResponse) _onSuccess;
  final void Function(dynamic) _onError;
  final void Function() onDestroy;

  _SimpleCallback({
    required this._onSuccess,
    required this._onError,
    required this.onDestroy,
  });

  @override
  void onResult(StrResponse response) {
    _onSuccess(response);
    onDestroy();
  }

  @override
  void onError(dynamic error) {
    _onError(error);
    onDestroy();
  }
}

/// 无 Widget 树后台执行器。
///
/// 对应 `OffscreenWebViewSession`：控制器由会话持有，不挂 Overlay。
/// 逻辑与 [_BackstageWebViewWidgetState] 保持一致，但资源管理显式交给
/// [close]，避免隐藏 WebView 在超时/异常时泄漏。
class BackstageWebViewRunner {
  BackstageWebViewRunner({
    required this.webView,
    required this.controller,
    required this.close,
  });

  final BackstageWebView webView;
  final WebViewController controller;
  final Future<void> Function() close;

  Completer<StrResponse>? _completer;
  Timer? _timeoutTimer;
  Timer? _jsEvalTimer;
  bool _completed = false;
  bool _requestDelegateInstalled = false;

  Future<StrResponse> run() {
    final completer = Completer<StrResponse>();
    _completer = completer;
    webView._callback = _RunnerCallback(
      success: _completeSuccess,
      failure: _completeError,
    );

    _timeoutTimer = Timer(
      const Duration(milliseconds: BackstageWebView.timeout),
      () => _completeError(Exception('WebView执行超时')),
    );
    unawaited(_init());
    return completer.future;
  }

  Future<void> _init() async {
    try {
      // 与 Widget 路径一致：页面加载前暴露控制器给 RPC 桥注册 Channel
      webView.onControllerReady?.call(controller);
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: _onPageFinished,
          onNavigationRequest: _onNavigationRequest,
          onWebResourceError: (error) {
            if (error.isForMainFrame ?? false) {
              _completeError(Exception('页面加载失败: ${error.description}'));
            }
          },
          onSslAuthError: (request) => request.proceed(),
        ),
      );

      // webview_all 1.5 的 request delegate 能在资源请求发出时拿到 URL，
      // 比页面结束后的 performance entries 更早、也更完整。
      if (webView.sourceRegex != null && webView.sourceRegex!.isNotEmpty) {
        final caps = await controller.getNetworkCapabilities();
        if (caps.httpInterception) {
          _requestDelegateInstalled = await controller.setRequestDelegate(
            WebViewRequestDelegate(
              urlPatterns: const <String>['*'],
              onRequest: _onNetworkRequest,
            ),
          );
        }
      }

      await webView._load(controller);
    } catch (e) {
      _completeError(e);
    }
  }

  WebViewRequestDecision _onNetworkRequest(WebViewResourceRequest request) {
    if (_completed) return const WebViewRequestDecision.allow();
    // 上游 onLoadResource 只看子资源；主文档不应被当作嗅探结果。
    if (request.isForMainFrame == true) {
      return const WebViewRequestDecision.allow();
    }
    final url = request.uri.toString();
    final regex = webView.sourceRegex;
    if (regex == null || regex.isEmpty || !_matchesRegex(url, regex)) {
      return const WebViewRequestDecision.allow();
    }
    _completeSuccess(
      StrResponse(
        url: webView.url ?? url,
        code: 200,
        message: 'OK',
        body: url,
      ),
    );
    // 已经拿到资源 URL，无需再真正下载该资源。
    return const WebViewRequestDecision.block();
  }

  Future<void> _onPageFinished(String url) async {
    if (_completed) return;
    if (webView.tag != null && url.isNotEmpty) {
      await webView._saveCookie(url);
    }

    if (webView._useSnifferMode) {
      // request delegate 未生效时保留 performance entries 兜底
      if (!_requestDelegateInstalled) {
        final captured = await _sniffResources(url);
        if (captured) return;
      }
      final js = webView.javaScript;
      if (js != null && js.isNotEmpty) {
        _jsEvalTimer?.cancel();
        _jsEvalTimer = Timer(
          Duration(milliseconds: 1000 + webView.delayTime),
          () {
            if (!_completed) unawaited(controller.runJavaScript(js));
          },
        );
      }
      return;
    }
    _executeJs(url);
  }

  Future<bool> _sniffResources(String pageUrl) async {
    final regex = webView.sourceRegex;
    if (regex == null || regex.isEmpty) return false;
    try {
      final raw = await controller.runJavaScriptReturningResult(
        'JSON.stringify(performance.getEntriesByType("resource")'
        '.map(function(e){ return e.name; }))',
      );
      for (final resUrl in _decodeJsStringList(raw)) {
        if (resUrl.isEmpty || !_matchesRegex(resUrl, regex)) continue;
        _completeSuccess(
          StrResponse(
            url: webView.url ?? resUrl,
            code: 200,
            message: 'OK',
            body: resUrl,
          ),
        );
        return true;
      }
    } catch (_) {
      // 取资源列表失败时按未命中处理
    }
    return false;
  }

  void _executeJs(String url) {
    _jsEvalTimer?.cancel();
    _jsEvalTimer = Timer(
      Duration(milliseconds: 1000 + webView.delayTime),
      () async {
        var retryCount = 0;
        Future<void> tryExecute() async {
          if (_completed) return;
          try {
            final result = await controller.runJavaScriptReturningResult(
              webView._getJs(),
            );
            if (result.toString().isNotEmpty && result.toString() != 'null') {
              final content = _unescapeJson(result.toString())
                  .replaceAll(BackstageWebView.quoteRegex, '');
              _completeSuccess(webView._buildStrResponse(content, url));
              return;
            }
            if (retryCount > 30) {
              _completeError(Exception('JS执行超时'));
              return;
            }
            retryCount++;
            _jsEvalTimer?.cancel();
            _jsEvalTimer = Timer(
              const Duration(milliseconds: 1000),
              tryExecute,
            );
          } catch (e) {
            _completeError(e);
          }
        }
        await tryExecute();
      },
    );
  }

  Future<NavigationDecision> _onNavigationRequest(
    NavigationRequest request,
  ) async {
    if (_completed || !webView._useSnifferMode) {
      return NavigationDecision.navigate;
    }
    if (!wv.shouldHandleNavigationRequest(request)) {
      return NavigationDecision.navigate;
    }
    final requestUrl = request.url;
    final overrideUrlRegex = webView.overrideUrlRegex;
    if (overrideUrlRegex == null ||
        !_matchesRegex(requestUrl, overrideUrlRegex)) {
      return NavigationDecision.navigate;
    }
    _completeSuccess(
      StrResponse(
        url: webView.url ?? requestUrl,
        code: 200,
        message: 'OK',
        body: requestUrl,
      ),
    );
    return NavigationDecision.prevent;
  }

  void _completeSuccess(StrResponse response) {
    if (_completed) return;
    _completed = true;
    _cleanup();
    final completer = _completer;
    if (completer != null && !completer.isCompleted) {
      completer.complete(response);
    }
  }

  void _completeError(dynamic error) {
    if (_completed) return;
    _completed = true;
    _cleanup();
    final completer = _completer;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(error);
    }
  }

  void _cleanup() {
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
    _jsEvalTimer?.cancel();
    _jsEvalTimer = null;
    webView._destroy();
    unawaited(close().catchError((Object _) {}));
  }

  List<String> _decodeJsStringList(Object? raw) {
    var text = raw?.toString() ?? '';
    if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) {
      text = _unescapeJson(text.substring(1, text.length - 1));
    }
    if (text.isEmpty) return const <String>[];
    try {
      final decoded = jsonDecode(text);
      if (decoded is List) return decoded.map((e) => e.toString()).toList();
    } catch (_) {}
    return const <String>[];
  }

  bool _matchesRegex(String text, String pattern) =>
      JavaRegex.tryMatches(text, pattern);

  String _unescapeJson(String text) {
    try {
      return json.decode('"$text"') as String;
    } catch (_) {
      return text
          .replaceAll(r'\"', '"')
          .replaceAll(r'\\', '\\')
          .replaceAll(r'\/', '/')
          .replaceAll(r'\b', '\b')
          .replaceAll(r'\f', '\f')
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\r', '\r')
          .replaceAll(r'\t', '\t');
    }
  }
}

class _RunnerCallback implements BackstageWebViewCallback {
  _RunnerCallback({required this.success, required this.failure});

  final void Function(StrResponse) success;
  final void Function(dynamic) failure;

  @override
  void onResult(StrResponse response) => success(response);

  @override
  void onError(dynamic error) => failure(error);
}

/// 内部 Widget 实现
class _BackstageWebViewWidget extends StatefulWidget {
  final BackstageWebView webView;

  const _BackstageWebViewWidget({required this.webView});

  @override
  State<_BackstageWebViewWidget> createState() =>
      _BackstageWebViewWidgetState();
}

class _BackstageWebViewWidgetState extends State<_BackstageWebViewWidget> {
  Timer? _timeoutTimer;
  Timer? _jsEvalTimer;
  bool _isCompleted = false;

  /// webview_all 的控制器（页面加载前创建并配置）
  WebViewController? _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _setupTimeout();
    unawaited(_initController());
  }

  /// 创建并配置控制器，然后开始加载
  Future<void> _initController() async {
    final webView = widget.webView;
    try {
      final controller = await wv.createWebViewController(
        javaScriptEnabled: true,
        // 源没显式配 UA 时回退到全局 UA，与普通请求保持一致（防风控）
        userAgent:
            webView.headerMap?['User-Agent'] ?? HttpHelper.currentUserAgent,
      );
      if (!mounted) return;
      _controller = controller;
      // 必须在加载页面之前注册 JS Channel，否则页面内联 JS 的首次调用丢失
      webView.onControllerReady?.call(controller);

      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: _onPageFinished,
          onNavigationRequest: _onNavigationRequest,
          onWebResourceError: (error) {
            // 子资源失败不终止（与原实现一致，仅主文档失败才报错）
            if (error.isForMainFrame ?? false) {
              webView._callback?.onError(
                Exception('页面加载失败: ${error.description}'),
              );
              webView._destroy();
            }
          },
          // 对应原实现 onReceivedSslError → handler.proceed()
          onSslAuthError: (request) => request.proceed(),
        ),
      );

      if (!mounted) return;
      setState(() => _ready = true);
      await webView._load(controller);
    } catch (e) {
      webView._callback?.onError(e);
      webView._destroy();
    }
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _jsEvalTimer?.cancel();
    widget.webView._destroy();
    super.dispose();
  }

  /// 设置超时定时器
  ///
  /// 对应原项目: withTimeout(60000L)
  void _setupTimeout() {
    _timeoutTimer = Timer(
      const Duration(milliseconds: BackstageWebView.timeout),
      () {
        if (!_isCompleted) {
          _isCompleted = true;
          widget.webView._destroy();
          widget.webView._callback?.onError(Exception('WebView执行超时'));
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (!_ready || controller == null) {
      // 控制器就绪前占位（保持 Widget 在树上，等待首帧后加载）
      return const SizedBox.shrink();
    }
    return WebViewWidget(controller: controller);
  }

  /// 页面加载完成（对应原项目 HtmlWebViewClient / SnifferWebClient 的 onPageFinished）
  Future<void> _onPageFinished(String url) async {
    final webView = widget.webView;

    // 保存Cookie - 对应原项目: setCookie(url)
    if (webView.tag != null && url.isNotEmpty) {
      await webView._saveCookie(url);
    }

    final controller = _controller;
    if (controller == null) return;

    if (webView._useSnifferMode) {
      // 新插件没有 onLoadResource：改用 performance entries 找资源
      final captured = await _sniffResources(controller, url);
      if (captured) return;

      // 嗅探模式仍会执行源指定的 javaScript（对应原实现 postDelayed 执行）
      final js = webView.javaScript;
      if (js != null && js.isNotEmpty) {
        _jsEvalTimer?.cancel();
        _jsEvalTimer = Timer(
          Duration(milliseconds: 1000 + webView.delayTime),
          () {
            if (!mounted) return;
            unawaited(controller.runJavaScript(js));
          },
        );
      }
      return;
    }

    _executeJs(controller, url);
  }

  /// 嗅探资源（替代 `onLoadResource`）
  ///
  /// 页面资源列表由 `performance.getEntriesByType('resource')` 提供，
  /// 按 `sourceRegex` 整串匹配，命中即回调（与原实现语义一致）。
  Future<bool> _sniffResources(
    WebViewController controller,
    String pageUrl,
  ) async {
    final webView = widget.webView;
    final regex = webView.sourceRegex;
    if (regex == null || regex.isEmpty) return false;

    try {
      final raw = await controller.runJavaScriptReturningResult(
        'JSON.stringify(performance.getEntriesByType("resource")'
        '.map(function(e){ return e.name; }))',
      );
      for (final resUrl in _decodeJsStringList(raw)) {
        if (resUrl.isEmpty) continue;
        if (!_matchesRegex(resUrl, regex)) continue;

        final response = StrResponse(
          url: webView.url ?? resUrl,
          code: 200,
          message: 'OK',
          body: resUrl,
        );
        webView._callback?.onResult(response);
        webView._destroy();
        return true;
      }
    } catch (_) {
      // 取资源列表失败时按未命中处理
    }
    return false;
  }

  /// 解析 `runJavaScriptReturningResult` 的返回值并转成字符串列表
  ///
  /// Android 返回 JSON 编码后的字符串（带引号），iOS/桌面返回原字符串。
  List<String> _decodeJsStringList(Object? raw) {
    var text = raw?.toString() ?? '';
    if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) {
      text = _unescapeJson(text.substring(1, text.length - 1));
    }
    if (text.isEmpty) return const <String>[];
    try {
      final decoded = jsonDecode(text);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toList();
      }
    } catch (_) {
      // 非 JSON 时忽略
    }
    return const <String>[];
  }

  /// 执行JavaScript
  ///
  /// 对应原项目: private inner class EvalJsRunnable(...) : Runnable { ... }
  void _executeJs(WebViewController controller, String url) {
    // 对应原项目: mHandler.removeCallbacks(runnable!!)
    //           mHandler.postDelayed(runnable!!, 1000 + delayTime)
    _jsEvalTimer?.cancel();
    _jsEvalTimer = Timer(
      Duration(milliseconds: 1000 + widget.webView.delayTime),
      () async {
        if (!mounted) return;
        int retryCount = 0;

        Future<void> tryExecute() async {
          if (!mounted) return;
          try {
            // 对应原项目: mWebView.get()?.evaluateJavascript(mJavaScript) { handleResult(it) }
            final result = await controller.runJavaScriptReturningResult(
              widget.webView._getJs(),
            );

            if (result.toString().isNotEmpty && result.toString() != 'null') {
              // 处理结果
              // 对应原项目: val content = StringEscapeUtils.unescapeJson(result).replace(quoteRegex, "")
              final content = _unescapeJson(result.toString())
                  .replaceAll(BackstageWebView.quoteRegex, '');

              try {
                // 对应原项目: val response = buildStrResponse(content)
                final response = widget.webView._buildStrResponse(content, url);
                widget.webView._callback?.onResult(response);
              } catch (e) {
                widget.webView._callback?.onError(e);
              }

              // 对应原项目: mHandler.post { destroy() }
              widget.webView._destroy();
              return;
            }

            // 重试逻辑 - 对应原项目: if (retry > 30) { callback?.onError(...) }
            if (retryCount > 30) {
              widget.webView._callback?.onError(Exception('JS执行超时'));
              widget.webView._destroy();
              return;
            }

            retryCount++;
            // 对应原项目: mHandler.postDelayed(this@EvalJsRunnable, 1000)
            _jsEvalTimer?.cancel();
            _jsEvalTimer = Timer(
              const Duration(milliseconds: 1000),
              tryExecute,
            );
          } catch (e) {
            widget.webView._callback?.onError(e);
            widget.webView._destroy();
          }
        }

        await tryExecute();
      },
    );
  }

  /// URL 拦截
  ///
  /// 对应原项目: SnifferWebClient.shouldOverrideUrlLoading()
  /// webview_all 用 `NavigationDecision.prevent` 等价于原来的 CANCEL。
  Future<NavigationDecision> _onNavigationRequest(
    NavigationRequest request,
  ) async {
    final webView = widget.webView;
    if (!webView._useSnifferMode) return NavigationDecision.navigate;
    // 只处理主框架：iOS 会对 iframe/广告子框架也回调，子框架命中
    // overrideUrlRegex 会误判为嗅探结果并提前销毁 WebView。
    if (!wv.shouldHandleNavigationRequest(request)) {
      return NavigationDecision.navigate;
    }

    final requestUrl = request.url;
    final overrideUrlRegex = webView.overrideUrlRegex;
    if (overrideUrlRegex == null ||
        !_matchesRegex(requestUrl, overrideUrlRegex)) {
      return NavigationDecision.navigate;
    }

    try {
      // 对应原项目: val response = StrResponse(url!!, requestUrl)
      final response = StrResponse(
        url: webView.url ?? requestUrl,
        code: 200,
        message: 'OK',
        body: requestUrl,
      );
      webView._callback?.onResult(response);
      webView._destroy();
      return NavigationDecision.prevent;
    } catch (e) {
      webView._callback?.onError(e);
      webView._destroy();
      return NavigationDecision.prevent;
    }
  }

  /// 匹配正则表达式
  bool _matchesRegex(String text, String pattern) {
    // sourceRegex / overrideUrlRegex 来自书源正文规则，原项目是
    // `resUrl.matches(it.toRegex())`：整串匹配 + 支持 Java 内联标志（(?i) 等）
    return JavaRegex.tryMatches(text, pattern);
  }

  /// 反转义JSON字符串
  ///
  /// 对应原项目: StringEscapeUtils.unescapeJson(result)
  ///
  /// 使用 `json.decode` 完整支持所有 JSON 转义序列，包括 `\uXXXX` Unicode 转义。
  String _unescapeJson(String text) {
    try {
      // 将文本作为 JSON 字符串解析，自动处理所有转义包括 \uXXXX
      return json.decode('"$text"') as String;
    } catch (e) {
      // 解析失败时回退到手动处理常见转义
      return text
          .replaceAll(r'\"', '"')
          .replaceAll(r'\\', '\\')
          .replaceAll(r'\/', '/')
          .replaceAll(r'\b', '\b')
          .replaceAll(r'\f', '\f')
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\r', '\r')
          .replaceAll(r'\t', '\t');
    }
  }
}
