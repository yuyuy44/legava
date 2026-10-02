/// 后台 WebView - 对应原项目的 help/http/BackstageWebView.kt
///
/// ⚠️ **重要说明**：
/// flutter_inappwebview 的 WebView 必须嵌入到 Widget 树中才能工作。
/// 原项目的 BackstageWebView 是纯后台运行（无UI），这在 Flutter 中无法直接实现。
///
/// **解决方案**：将 WebView 嵌入到一个隐藏的 Widget 中
library;

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'str_response.dart';
import 'cookie_store.dart';
import 'package:legava/utils/java_regex.dart'; // JavaRegex（Java 内联标志兼容层）
import 'package:legava/utils/network_utils.dart';
import 'package:legava/helpers/webview_env.dart';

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

  /// 回调 - 对应原项目: private var callback: Callback? = null
  BackstageWebViewCallback? _callback;

  /// WebView控制器 - 对应原项目: private var mWebView: WebView? = null
  InAppWebViewController? _controller;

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

  /// 获取编码格式
  ///
  /// 对应原项目: private fun getEncoding(): String { return encode ?: "utf-8" }
  String _getEncoding() {
    return encode ?? 'utf-8';
  }

  /// 加载内容
  ///
  /// 对应原项目: @Throws(AndroidRuntimeException::class) private fun load()
  Future<void> _load(InAppWebViewController controller) async {
    _controller = controller;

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
          unawaited(controller.loadData(data: html!, encoding: _getEncoding()));
        } else {
          // webView.loadDataWithBaseURL(url, html, "text/html", getEncoding(), url)
          unawaited(
            controller.loadData(
              data: html!,
              encoding: _getEncoding(),
              baseUrl: WebUri(url!),
              historyUrl: WebUri(url!),
            ),
          );
        }
      } else if (url != null && url!.isNotEmpty) {
        if (headerMap == null) {
          // webView.loadUrl(url!!)
          unawaited(
            controller.loadUrl(urlRequest: URLRequest(url: WebUri(url!))),
          );
        } else {
          // webView.loadUrl(url!!, headerMap)
          unawaited(
            controller.loadUrl(
              urlRequest: URLRequest(url: WebUri(url!), headers: headerMap),
            ),
          );
        }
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
      final cookieManager = CookieManager();
      final cookies = await cookieManager.getCookies(url: WebUri(url));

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

    _controller?.dispose();
    _controller = null;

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

  @override
  void initState() {
    super.initState();
    _setupTimeout();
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
    // 根据是否有 sourceRegex 或 overrideUrlRegex 选择不同的 WebViewClient
    // 对应原项目:
    // if (sourceRegex.isNullOrBlank() && overrideUrlRegex.isNullOrBlank()) {
    //   webView.webViewClient = HtmlWebViewClient()
    // } else {
    //   webView.webViewClient = SnifferWebClient()
    // }
    final useSnifferMode =
        widget.webView.sourceRegex != null ||
        widget.webView.overrideUrlRegex != null;

    return InAppWebView(
      webViewEnvironment: WebViewEnv.instance,
      initialUrlRequest:
          widget.webView.url != null && widget.webView.url!.isNotEmpty
          ? URLRequest(
              url: WebUri(widget.webView.url!),
              headers: widget.webView.headerMap ?? {},
            )
          : null,
      initialData:
          widget.webView.html != null && widget.webView.html!.isNotEmpty
          ? InAppWebViewInitialData(
              data: widget.webView.html!,
              encoding: widget.webView._getEncoding(),
              baseUrl: widget.webView.url != null
                  ? WebUri(widget.webView.url!)
                  : null,
            )
          : null,
      initialSettings: InAppWebViewSettings(
        // 对应原项目: settings.domStorageEnabled = true
        domStorageEnabled: true,
        // 对应原项目: settings.blockNetworkImage = true
        blockNetworkImage: true,
        // 对应原项目: settings.userAgentString = headerMap?.get(AppConst.UA_NAME) ?: AppConfig.userAgent
        userAgent: widget.webView.headerMap?['User-Agent'],
        // 对应原项目: settings.mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
        mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
        // 启用 shouldOverrideUrlLoading
        useShouldOverrideUrlLoading: useSnifferMode,
      ),
      onWebViewCreated: (controller) {
        // 加载内容 - 对应原项目: load()
        unawaited(widget.webView._load(controller));
      },
      onLoadStop: useSnifferMode
          ? _onLoadStopSnifferMode
          : _onLoadStopNormalMode,
      shouldOverrideUrlLoading: useSnifferMode
          ? _shouldOverrideUrlLoadingAsync
          : null,
      onLoadResource: useSnifferMode ? _onLoadResource : null,
      // SSL 证书处理 - 对应原项目: onReceivedSslError handler?.proceed()
      onReceivedServerTrustAuthRequest: (controller, challenge) async {
        return ServerTrustAuthResponse(
          action: ServerTrustAuthResponseAction.PROCEED,
        );
      },
    );
  }

  /// 普通模式的 onLoadStop
  ///
  /// 对应原项目: HtmlWebViewClient.onPageFinished()
  Future<void> _onLoadStopNormalMode(
    InAppWebViewController controller,
    WebUri? uri,
  ) async {
    // 调试日志已移除：页面加载完成信息在换源并行场景下产生大量控制台输出

    // 保存Cookie - 对应原项目: setCookie(url)
    if (widget.webView.tag != null && uri != null) {
      await widget.webView._saveCookie(uri.toString());
    }

    // 创建 EvalJsRunnable - 对应原项目: runnable = EvalJsRunnable(view, url, getJs())
    _executeJs(controller, uri?.toString() ?? '');
  }

  /// 嗅探模式的 onLoadStop
  ///
  /// 对应原项目: SnifferWebClient.onPageFinished()
  Future<void> _onLoadStopSnifferMode(
    InAppWebViewController controller,
    WebUri? uri,
  ) async {
    // 调试日志已移除：页面加载完成信息在换源并行场景下产生大量控制台输出

    // 保存Cookie - 对应原项目: setCookie(url)
    if (widget.webView.tag != null && uri != null) {
      await widget.webView._saveCookie(uri.toString());
    }

    // 如果指定了JavaScript，执行它
    // 对应原项目: if (!javaScript.isNullOrEmpty()) { ... mHandler.postDelayed(runnable, 1000L + delayTime) }
    if (widget.webView.javaScript != null &&
        widget.webView.javaScript!.isNotEmpty) {
      _jsEvalTimer?.cancel();
      _jsEvalTimer = Timer(
        Duration(milliseconds: 1000 + widget.webView.delayTime),
        () {
          if (!mounted) return;
          unawaited(
            controller.evaluateJavascript(
              source: 'javascript:${widget.webView.javaScript}',
            ),
          );
        },
      );
    }
  }

  /// 执行JavaScript
  ///
  /// 对应原项目: private inner class EvalJsRunnable(...) : Runnable { ... }
  void _executeJs(InAppWebViewController controller, String url) {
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
            final result = await controller.evaluateJavascript(
              source: widget.webView._getJs(),
            );

            if (result != null &&
                result.toString().isNotEmpty &&
                result.toString() != 'null') {
              // 处理结果
              // 对应原项目: val content = StringEscapeUtils.unescapeJson(result).replace(quoteRegex, "")
              final content = _unescapeJson(
                result.toString(),
              ).replaceAll(BackstageWebView.quoteRegex, '');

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

  /// URL拦截（异步版本）
  ///
  /// 对应原项目: SnifferWebClient.shouldOverrideUrlLoading()
  Future<NavigationActionPolicy?> _shouldOverrideUrlLoadingAsync(
    InAppWebViewController controller,
    NavigationAction navigationAction,
  ) async {
    final requestUrl = navigationAction.request.url?.toString() ?? '';

    // 检查是否为重定向 - 对应原项目: isRedirect = isRedirect || request.isRedirect
    if (navigationAction.isForMainFrame == true &&
        navigationAction.isRedirect == true) {
      widget.webView._isRedirect = true;
    }

    // 检查是否匹配覆盖URL正则
    // 对应原项目: if (requestUrl.matches(it.toRegex())) { ... }
    final overrideUrlRegex = widget.webView.overrideUrlRegex;
    if (overrideUrlRegex != null &&
        _matchesRegex(requestUrl, overrideUrlRegex)) {
      // 调试日志已移除：URL 拦截信息在换源并行场景下产生大量控制台输出
      try {
        // 对应原项目: val response = StrResponse(url!!, requestUrl)
        final response = StrResponse(
          url: widget.webView.url ?? requestUrl,
          code: 200,
          message: 'OK',
          body: requestUrl,
        );
        widget.webView._callback?.onResult(response);
        widget.webView._destroy();
        return NavigationActionPolicy.CANCEL;
      } catch (e) {
        widget.webView._callback?.onError(e);
        widget.webView._destroy();
        return NavigationActionPolicy.CANCEL;
      }
    }

    return NavigationActionPolicy.ALLOW;
  }

  /// 资源加载回调
  ///
  /// 对应原项目: SnifferWebClient.onLoadResource()
  void _onLoadResource(
    InAppWebViewController controller,
    LoadedResource resource,
  ) {
    final resourceUrl = resource.url?.toString() ?? '';

    // 检查是否匹配资源正则
    // 对应原项目: if (resUrl.matches(it.toRegex())) { ... }
    if (widget.webView.sourceRegex != null &&
        _matchesRegex(resourceUrl, widget.webView.sourceRegex!)) {
      // 调试日志已移除：资源捕获信息在换源并行场景下产生大量控制台输出
      try {
        // 对应原项目: val response = StrResponse(url!!, resUrl)
        final response = StrResponse(
          url: widget.webView.url ?? resourceUrl,
          code: 200,
          message: 'OK',
          body: resourceUrl,
        );
        widget.webView._callback?.onResult(response);
        widget.webView._destroy();
      } catch (e) {
        widget.webView._callback?.onError(e);
        widget.webView._destroy();
      }
    }
  }

  /// SSL证书处理
  ///
  /// 对应原项目: @SuppressLint("WebViewClientOnReceivedSslError")
  ///           override fun onReceivedSslError(...) { handler?.proceed() }
  ///
  /// Flutter优化：flutter_inappwebview 默认允许所有证书（开发模式）
  /// 如需更严格的SSL验证，可在 InAppWebViewSettings 中设置：
  /// - disableDefaultErrorPage: true
  /// - useShouldOverrideUrlLoading: true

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
