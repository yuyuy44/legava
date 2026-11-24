/// 书籍简介 WebView 页 - 对应上游 `<useweb>` 简介用 WebView 渲染
///
/// 上游把 WebView 内联进详情页；Flutter 侧内联 WebView 无法自适应高度
/// 且会抢占详情页滚动手势，因此改为独立页面展示，渲染能力等价。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:webview_all/webview_all.dart';
import 'package:legava/helpers/webview/web_js_rpc_bridge.dart';
import 'package:legava/helpers/webview/webview_utils.dart';

import 'package:legava/utils/app_i18n.dart';

/// `<useweb>` 简介全屏渲染页
class BookIntroWebPage extends StatefulWidget {
  /// HTML 片段
  final String html;

  /// 标题（一般传书名）
  final String title;

  /// 相对地址基准（一般传书籍 URL）
  final String? baseUrl;

  /// 当前书源地址：供 `java.open(..., origin)` 定位目标源
  final String? sourceKey;

  const BookIntroWebPage({
    super.key,
    required this.html,
    required this.title,
    this.baseUrl,
    this.sourceKey,
  });

  @override
  State<BookIntroWebPage> createState() => _BookIntroWebPageState();
}

class _BookIntroWebPageState extends State<BookIntroWebPage> {
  bool _loading = true;

  /// 与 `@webjs:` 共用同一套 Promise RPC（open / run / ajaxAwait / ...）。
  void _registerJavaBridge(WebViewController controller) {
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

  /// 包一层基础样式：正文可读、图片不溢出
  String get _document =>
      '''
<!DOCTYPE html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<style>
  body { margin: 12px; padding: 0; font-size: 15px; line-height: 1.7;
         word-wrap: break-word; -webkit-text-size-adjust: 100%; }
  img { max-width: 100%; height: auto; }
  table { max-width: 100%; border-collapse: collapse; }
  pre { white-space: pre-wrap; word-wrap: break-word; }
</style>
<script>${WebJsRpcBridge.shimJs}</script>
</head>
<body>${widget.html}</body>
</html>
''';

  @override
  Widget build(BuildContext context) {
    final baseUrl = widget.baseUrl;
    final validBase =
        (baseUrl != null &&
            (baseUrl.startsWith('http://') || baseUrl.startsWith('https://')))
        ? baseUrl
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          SimpleHtmlWebView(
            html: _document,
            baseUrl: validBase,
            onControllerReady: _registerJavaBridge,
            onPageFinished: () {
              if (mounted && _loading) setState(() => _loading = false);
            },
          ),
          if (_loading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

/// 错误占位文案（供调用方复用）
String bookIntroWebErrorText() => AppI18n.t('load_failed');
