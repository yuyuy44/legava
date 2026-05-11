/// 可见的 WebView - 对应原项目的 VisibleWebView.kt
///
/// 注意：Flutter 中 WebView 始终可见，此组件主要用于兼容性
library;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// 可见的 WebView 组件
class VisibleWebView extends StatefulWidget {
  final String initialUrl;
  final Map<String, String>? headers;
  final Function(String)? onPageStarted;
  final Function(String)? onPageFinished;
  final Function(InAppWebViewController)? onWebViewCreated;

  const VisibleWebView({
    super.key,
    required this.initialUrl,
    this.headers,
    this.onPageStarted,
    this.onPageFinished,
    this.onWebViewCreated,
  });

  @override
  State<VisibleWebView> createState() => _VisibleWebViewState();
}

class _VisibleWebViewState extends State<VisibleWebView> {
  @override
  Widget build(BuildContext context) {
    return InAppWebView(
      initialUrlRequest: URLRequest(
        url: WebUri(widget.initialUrl),
        headers: widget.headers,
      ),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        useShouldOverrideUrlLoading: true,
      ),
      onWebViewCreated: (controller) {
        widget.onWebViewCreated?.call(controller);
      },
      onLoadStart: (controller, url) {
        if (url != null) {
          widget.onPageStarted?.call(url.toString());
        }
      },
      onLoadStop: (controller, url) {
        if (url != null) {
          widget.onPageFinished?.call(url.toString());
        }
      },
    );
  }
}
