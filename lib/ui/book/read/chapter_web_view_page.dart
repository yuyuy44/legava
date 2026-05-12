/// 章节 WebView 页面
///
/// 用于在应用内打开章节的原始网页
///
/// 对应原项目: io.legado.app.ui.browser.WebViewActivity
library;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart'; // url_launcher

/// 章节 WebView 页面
class ChapterWebViewPage extends StatefulWidget {
  /// URL
  final String url;

  /// 标题
  final String? title;

  const ChapterWebViewPage({super.key, required this.url, this.title});

  @override
  State<ChapterWebViewPage> createState() => _ChapterWebViewPageState();
}

class _ChapterWebViewPageState extends State<ChapterWebViewPage> {
  InAppWebViewController? _controller;
  double _progress = 0;
  String _currentUrl = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? '章节内容'),
        actions: [
          // 刷新按钮
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _controller?.reload();
            },
          ),
          // 在浏览器中打开
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            onPressed: () async {
              if (_currentUrl.isEmpty) return;
              final uri = Uri.parse(_currentUrl);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              } else {
                debugPrint('ChapterWebViewPage - 无法打开URL: $_currentUrl');
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          InAppWebView(
            initialUrlRequest: URLRequest(url: WebUri(widget.url)),
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              useShouldOverrideUrlLoading: true,
              mediaPlaybackRequiresUserGesture: false,
              allowsInlineMediaPlayback: true,
              iframeAllow: "camera; microphone",
              iframeAllowFullscreen: true,
            ),
            onWebViewCreated: (controller) {
              _controller = controller;
            },
            onLoadStart: (controller, url) {
              setState(() {
                _currentUrl = url?.toString() ?? '';
              });
            },
            onLoadStop: (controller, url) async {
              setState(() {
                _progress = 100;
              });
            },
            onProgressChanged: (controller, progress) {
              setState(() {
                _progress = progress / 100;
              });
            },
            onReceivedError: (controller, request, error) {
              debugPrint('ChapterWebViewPage - 加载错误: ${error.description}');
            },
          ),
          // 进度条
          if (_progress < 1.0)
            LinearProgressIndicator(
              value: _progress,
              backgroundColor: Colors.transparent,
            ),
        ],
      ),
    );
  }
}
