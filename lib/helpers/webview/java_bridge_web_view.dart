// ignore_for_file: deprecated_member_use
/// 统一简介页 WebView：
/// - iOS / Android：DSBridge，支持 `java.*` 同步返回 Dart 结果；
/// - Windows / 其它平台：webview_all + WebJsRpcBridge Promise 回退。
///
/// DSBridge 的 GitHub Actions 集成测试已验证 `dsBridge.call()` 在 iOS
/// Simulator 上能同步拿到 Dart 返回值；本封装只用于需要 Java 桥的页面。
library;

import 'dart:async';
import 'dart:io';

import 'package:dsbridge_flutter/dsbridge_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart' as wf;
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart'
    as wkw;
import 'package:webview_all/webview_all.dart' as wva;

import '../webview/web_js_rpc_bridge.dart';
import '../webview/webview_utils.dart' as wv;
import '../../models/analyze_rule/rss_js_actions.dart';

/// `<useweb>` 简介桥接 shim。
///
/// 书源脚本保持写 `java.open(name, url, title, origin)`；DSBridge 下直接转成
/// 同步 `dsBridge.call`，Promise 平台继续使用 [WebJsRpcBridge.shimJs]。
const String dsbridgeJavaShim = r'''
(function () {
  var g = window;
  if (g.java && g.java.__legadoDsBridge) return;
  function call(name, args) {
    return dsBridge.call('java.' + name, args);
  }
  g.java = {
    __legadoDsBridge: true,
    open: function (name, url, title, origin) {
      return call('open', {
        name: name == null ? '' : String(name),
        url: url == null ? null : String(url),
        title: title == null ? null : String(title),
        origin: origin == null ? null : String(origin)
      });
    },
    log: function (msg) { return call('log', String(msg == null ? '' : msg)); }
  };
})();
''';

class JavaBridgeWebView extends StatefulWidget {
  const JavaBridgeWebView({
    super.key,
    required this.html,
    this.baseUrl,
    this.sourceKey,
    this.onPageFinished,
  });

  final String html;
  final String? baseUrl;
  final String? sourceKey;
  final VoidCallback? onPageFinished;

  @override
  State<JavaBridgeWebView> createState() => _JavaBridgeWebViewState();
}

class _JavaBridgeWebViewState extends State<JavaBridgeWebView> {
  @override
  Widget build(BuildContext context) {
    if (Platform.isIOS || Platform.isAndroid) {
      return DsbridgeJavaBridgeWebView(
        html: widget.html,
        baseUrl: widget.baseUrl,
        sourceKey: widget.sourceKey,
        onPageFinished: widget.onPageFinished,
      );
    }
    return PromiseJavaBridgeWebView(
      html: widget.html,
      baseUrl: widget.baseUrl,
      sourceKey: widget.sourceKey,
      onPageFinished: widget.onPageFinished,
    );
  }
}

class DsbridgeJavaBridgeWebView extends StatefulWidget {
  const DsbridgeJavaBridgeWebView({
    super.key,
    required this.html,
    this.baseUrl,
    this.sourceKey,
    this.onPageFinished,
  });

  final String html;
  final String? baseUrl;
  final String? sourceKey;
  final VoidCallback? onPageFinished;

  @override
  State<DsbridgeJavaBridgeWebView> createState() =>
      _DsbridgeJavaBridgeWebViewState();
}

class _JavaApi extends JavaScriptNamespaceInterface {
  _JavaApi({required this.sourceKey});

  final String? sourceKey;

  @override
  void register() {
    registerFunction(open, functionName: 'open');
    registerFunction(log, functionName: 'log');
  }

  @pragma('vm:entry-point')
  Map<String, dynamic> open(dynamic msg) {
    final args = msg is Map ? msg : const <dynamic, dynamic>{};
    RssJsActions.instance?.openJava(
      args['name']?.toString() ?? '',
      url: args['url']?.toString(),
      title: args['title']?.toString(),
      origin: args['origin']?.toString(),
      currentSourceKey: sourceKey,
      currentSourceType: 'bookSource',
    );
    return <String, dynamic>{'ok': true};
  }

  @pragma('vm:entry-point')
  bool log(dynamic msg) {
    debugPrint('[useweb] $msg');
    return true;
  }
}

class _DsbridgeJavaBridgeWebViewState extends State<DsbridgeJavaBridgeWebView> {
  late final DWebViewController _controller;

  @override
  void initState() {
    super.initState();
    late final wf.PlatformWebViewControllerCreationParams params;
    if (wf.WebViewPlatform.instance is wkw.WebKitWebViewPlatform) {
      params = wkw.WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <wkw.PlaybackMediaTypes>{},
      );
    } else {
      params = const wf.PlatformWebViewControllerCreationParams();
    }

    _controller = DWebViewController.fromPlatformCreationParams(params);
    _controller.addJavaScriptObject(
      _JavaApi(sourceKey: widget.sourceKey),
      namespace: 'java',
    );
    unawaited(_init());
  }

  Future<void> _init() async {
    // 必须等平台配置完成后再加载 HTML，否则 onPageFinished 会丢失。
    await _controller.setJavaScriptMode(wf.JavaScriptMode.unrestricted);
    await _controller.setNavigationDelegate(
      wf.NavigationDelegate(
        onPageFinished: (_) => widget.onPageFinished?.call(),
      ),
    );
    await _load();
  }

  Future<void> _load() async {
    try {
      final dsbridgeJs = await rootBundle.loadString('assets/js/dsbridge.js');
      final baseUrl = widget.baseUrl;
      final validBase =
          (baseUrl != null &&
              (baseUrl.startsWith('http://') || baseUrl.startsWith('https://')))
          ? baseUrl
          : null;
      await _controller.loadHtmlString(
        '<!DOCTYPE html><html><head>'
        '<meta name="viewport" content="width=device-width, initial-scale=1.0">'
        '<style>body{margin:12px;padding:0;font-size:15px;line-height:1.7;'
        'word-wrap:break-word;-webkit-text-size-adjust:100%}'
        'img{max-width:100%;height:auto}table{max-width:100%;border-collapse:collapse}'
        'pre{white-space:pre-wrap;word-wrap:break-word}</style>'
        '<script>$dsbridgeJs</script>'
        '<script>$dsbridgeJavaShim</script>'
        '</head><body>${widget.html}</body></html>',
        baseUrl: validBase,
      );
      // loadHtmlString 完成即视为可展示；iOS 上 onPageFinished 偶发不回调，
      // 只依赖它会让简介页一直显示 loading 遮罩。
      widget.onPageFinished?.call();
    } catch (e) {
      debugPrint('[useweb] DSBridge load failed: $e');
      // 加载失败也要撤掉遮罩，否则用户只看到永久转圈。
      widget.onPageFinished?.call();
    }
  }

  @override
  void dispose() {
    // DWebViewWidget/Flutter 会在路由销毁时释放 platform view；这里再调
    // DWebViewController.dispose() 会对已断开的 WKWebViewConfiguration channel
    // 执行 removeJavaScriptChannel（实机报 channel-error）。暂不重复释放。
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DWebViewWidget(controller: _controller);
}

class PromiseJavaBridgeWebView extends StatefulWidget {
  const PromiseJavaBridgeWebView({
    super.key,
    required this.html,
    this.baseUrl,
    this.sourceKey,
    this.onPageFinished,
  });

  final String html;
  final String? baseUrl;
  final String? sourceKey;
  final VoidCallback? onPageFinished;

  @override
  State<PromiseJavaBridgeWebView> createState() =>
      _PromiseJavaBridgeWebViewState();
}

class _PromiseJavaBridgeWebViewState extends State<PromiseJavaBridgeWebView> {
  void _registerJavaBridge(wva.WebViewController controller) {
    final bridge = WebJsRpcBridge(
      content: widget.html,
      previousResult: null,
      baseUrl: widget.baseUrl ?? '',
      sourceJson: '{}',
      tag: '',
      sourceKey: widget.sourceKey,
      context: context,
    );
    unawaited(bridge.registerOn(controller));
  }

  @override
  Widget build(BuildContext context) {
    final baseUrl = widget.baseUrl;
    final validBase =
        (baseUrl != null &&
            (baseUrl.startsWith('http://') || baseUrl.startsWith('https://')))
        ? baseUrl
        : null;
    return wv.SimpleHtmlWebView(
      html: '<!DOCTYPE html><html><head>'
          '<meta name="viewport" content="width=device-width, initial-scale=1.0">'
          '<style>body{margin:12px;padding:0;font-size:15px;line-height:1.7;'
          'word-wrap:break-word;-webkit-text-size-adjust:100%}'
          'img{max-width:100%;height:auto}table{max-width:100%;border-collapse:collapse}'
          'pre{white-space:pre-wrap;word-wrap:break-word}</style>'
          '<script>${WebJsRpcBridge.shimJs}</script>'
          '</head><body>${widget.html}</body></html>',
      baseUrl: validBase,
      onControllerReady: _registerJavaBridge,
      onPageFinished: widget.onPageFinished,
    );
  }
}
