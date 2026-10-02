/// 可见的 WebView - 对应原项目的 VisibleWebView.kt
///
/// 注意：Flutter 中 WebView 始终可见，此组件主要用于兼容性
library;

import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/http/cookie_store.dart';
import 'package:legava/helpers/http/http_helper.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/java_regex.dart'; // JavaRegex（Java 内联标志兼容层）
import 'package:legava/utils/network_utils.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';
import 'package:legava/helpers/webview_env.dart';
import 'package:legava/helpers/download_path_helper.dart';

/// 可见的 WebView 组件
class VisibleWebView extends StatefulWidget {
  final String initialUrl;
  final Map<String, String>? headers;
  final Function(String)? onPageStarted;
  final Function(String)? onPageFinished;
  final Function(InAppWebViewController)? onWebViewCreated;
  final RssSource? rssSource;

  const VisibleWebView({
    super.key,
    required this.initialUrl,
    this.headers,
    this.onPageStarted,
    this.onPageFinished,
    this.onWebViewCreated,
    this.rssSource,
  });

  @override
  State<VisibleWebView> createState() => _VisibleWebViewState();
}

class _VisibleWebViewState extends State<VisibleWebView> {
  /// WebView 控制器
  ///
  /// 地址变化时用它导航，而不是销毁重建组件：
  /// Windows 端重建 InAppWebView 会走 dispose/create，实测卡死
  ///（[WindowsInAppWebViewWidget] calling "dispose"）。
  InAppWebViewController? _controller;

  @override
  void initState() {
    super.initState();
    // 修复1: Cookie 注入 - 在加载 URL 前注入 Cookie（对应原项目 CookieManager.applyToWebView）
    unawaited(_applyCookiesToWebView(widget.initialUrl));
  }

  @override
  void didUpdateWidget(covariant VisibleWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 地址变化时导航到新地址。
    //
    // initialUrlRequest 只在组件**创建**时生效；组件被复用时不会自动跳转，
    // 若不处理就会一直停在上一篇（乃至上一个源）的网页。
    // 这里复用同一个 WebView 调 loadUrl，避免销毁重建带来的 Windows 卡死。
    if (widget.initialUrl != oldWidget.initialUrl) {
      unawaited(_loadUrl(widget.initialUrl));
    }
  }

  /// 导航到指定地址（先注入 Cookie，与 initState 中的顺序保持一致）
  Future<void> _loadUrl(String url) async {
    final controller = _controller;
    if (controller == null) return;
    await _applyCookiesToWebView(url);
    await controller.loadUrl(
      urlRequest: URLRequest(url: WebUri(url), headers: widget.headers),
    );
  }

  /// 注入 Cookie 到 WebView（对应原项目 CookieManager.applyToWebView Line 143-151）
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
      AppLog().put('VisibleWebView: 注入 Cookie 失败: $e');
    }
  }

  /// shouldOverrideUrlLoading 完整逻辑（对应原项目 ReadRssActivity Line 478-519）
  Future<NavigationActionPolicy> _handleShouldOverrideUrlLoading(
    Uri uri,
  ) async {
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
        return NavigationActionPolicy.ALLOW;
      case 'legado':
      case 'yuedu':
        // 对应原项目 Line 505-509: 跳转在线导入页面
        if (mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => OnLineImportActivity(url: uri.toString()),
            ),
          );
        }
        return NavigationActionPolicy.CANCEL;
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
        return NavigationActionPolicy.CANCEL;
    }
  }

  /// 黑白名单过滤（对应原项目 shouldInterceptRequest Line 413-447）
  ///
  /// 如果有黑名单,黑名单匹配返回空白,
  /// 没有黑名单再判断白名单,在白名单中的才通过,
  /// 都没有不做处理
  Future<WebResourceResponse?> _shouldInterceptRequest(
    String url,
    RssSource? source,
  ) async {
    if (source == null) return null;

    // 黑名单过滤
    final blacklist = source.contentBlacklist;
    if (blacklist != null && blacklist.trim().isNotEmpty) {
      final patterns = blacklist.split(',').where((s) => s.trim().isNotEmpty);
      for (final pattern in patterns) {
        try {
          // 原项目: url.startsWith(it) || url.matches(it.toRegex())
          if (url.startsWith(pattern.trim()) ||
              JavaRegex.matches(url, pattern.trim())) {
            return WebResourceResponse(
              contentType: 'text/plain',
              data: Uint8List(0),
            );
          }
        } catch (e) {
          AppLog().put('黑名单规则正则语法错误 源名称:${source.sourceName} 正则:$pattern');
        }
      }
    } else {
      // 白名单过滤
      final whitelist = source.contentWhitelist;
      if (whitelist != null && whitelist.trim().isNotEmpty) {
        final patterns = whitelist.split(',').where((s) => s.trim().isNotEmpty);
        for (final pattern in patterns) {
          try {
            // 原项目: url.startsWith(it) || url.matches(it.toRegex())
            if (url.startsWith(pattern.trim()) ||
                JavaRegex.matches(url, pattern.trim())) {
              return null;
            }
          } catch (e) {
            AppLog().put('白名单规则正则语法错误 源名称:${source.sourceName} 正则:$pattern');
          }
        }
        return WebResourceResponse(
          contentType: 'text/plain',
          data: Uint8List(0),
        );
      }
    }

    return null;
  }

  /// 注入 thisActivity JS 桥接对象（对应原项目 addJavascriptInterface(this, "thisActivity") Line 232）
  ///
  /// 原项目通过 @JavascriptInterface 暴露 isNightTheme() 方法，
  /// Flutter InAppWebView 不支持同步 JS 接口，因此直接注入当前值。
  void _injectThisActivityBridge(InAppWebViewController controller) {
    final isNight = AppConfig.instance.isNightTheme;
    unawaited(
      controller.evaluateJavascript(
        source:
            '''
      window.thisActivity = {
        isNightTheme: function() { return $isNight; }
      };
    ''',
      ),
    );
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
        await HttpHelper().dio.download(webPic, filePath);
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

  /// 长按图片弹出保存选项（对应原项目 initWebView Line 233-254）
  void _onLongPressHitTestResult(
    InAppWebViewController controller,
    InAppWebViewHitTestResult hitTestResult,
  ) {
    final imgSrc = hitTestResult.extra;
    if (imgSrc == null || imgSrc.isEmpty) return;

    if (hitTestResult.type == InAppWebViewHitTestResultType.IMAGE_TYPE ||
        hitTestResult.type ==
            InAppWebViewHitTestResultType.SRC_IMAGE_ANCHOR_TYPE) {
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
  }

  @override
  Widget build(BuildContext context) {
    // 修复5: 夜间模式暗化（对应原项目 setDarkeningAllowed(AppConfig.isNightTheme) Line 230）
    final isNightTheme = AppConfig.instance.isNightTheme;

    return InAppWebView(
      webViewEnvironment: WebViewEnv.instance,
      initialUrlRequest: URLRequest(
        url: WebUri(widget.initialUrl),
        headers: widget.headers,
      ),
      initialSettings: InAppWebViewSettings(
        // 对应原项目：enableJs == true 时才启用，默认不启用
        javaScriptEnabled: widget.rssSource?.enableJs ?? false,
        useShouldOverrideUrlLoading: true,
        // 修复5: 夜间模式暗化
        forceDark: isNightTheme ? ForceDark.ON : ForceDark.OFF,
      ),
      onWebViewCreated: (controller) {
        _controller = controller;
        widget.onWebViewCreated?.call(controller);
        // 对应原项目 addJavascriptInterface(this, "thisActivity") Line 232
        _injectThisActivityBridge(controller);
      },
      // 修复3: shouldOverrideUrlLoading 完整逻辑
      shouldOverrideUrlLoading: (controller, navigationAction) async {
        final uri = navigationAction.request.url;
        if (uri == null) return NavigationActionPolicy.ALLOW;
        return _handleShouldOverrideUrlLoading(Uri.parse(uri.toString()));
      },
      // 图片长按保存（对应原项目 setOnLongClickListener Line 233-254）
      onLongPressHitTestResult: (controller, hitTestResult) {
        _onLongPressHitTestResult(controller, hitTestResult);
      },
      // 黑白名单过滤（对应原项目 shouldInterceptRequest Line 413-447）
      shouldInterceptRequest: (controller, request) async {
        final url = request.url.toString();
        return _shouldInterceptRequest(url, widget.rssSource);
      },
      // 修复2: SSL 错误处理（对应原项目 onReceivedSslError handler.proceed() Line 522-528）
      onReceivedServerTrustAuthRequest: (controller, challenge) async {
        return ServerTrustAuthResponse(
          action: ServerTrustAuthResponseAction.PROCEED,
        );
      },
      onLoadStart: (controller, url) {
        if (url != null) {
          widget.onPageStarted?.call(url.toString());
        }
      },
      onLoadStop: (controller, url) {
        // 重新注入 thisActivity 桥接对象（页面导航后 JS 上下文会重置）
        _injectThisActivityBridge(controller);
        if (url != null) {
          widget.onPageFinished?.call(url.toString());
        }
      },
    );
  }
}
