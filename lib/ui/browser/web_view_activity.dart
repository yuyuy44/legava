/// WebView 验证页面
///
/// 用于显示网页并处理验证
///
/// 对应原项目: io.legado.app.ui.browser.WebViewActivity
library;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:legado_flutter/helpers/source/source_verification_help.dart';

/// WebView 验证页面
class WebViewVerificationPage extends StatefulWidget {
  /// URL
  final String url;

  /// 标题
  final String title;

  /// 源的键
  final String sourceKey;

  /// 源名称
  final String sourceName;

  /// 是否保存结果
  final bool? saveResult;

  /// 成功后是否重新获取
  final bool? refetchAfterSuccess;

  const WebViewVerificationPage({
    super.key,
    required this.url,
    required this.title,
    required this.sourceKey,
    required this.sourceName,
    this.saveResult = false,
    this.refetchAfterSuccess = true,
  });

  @override
  State<WebViewVerificationPage> createState() =>
      _WebViewVerificationPageState();
}

class _WebViewVerificationPageState extends State<WebViewVerificationPage> {
  InAppWebViewController? _controller;
  double _progress = 0;
  String _currentUrl = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          // 刷新按钮
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => _controller?.reload(),
          ),
          // 完成按钮（手动提交验证结果）
          IconButton(icon: const Icon(Icons.check), onPressed: _manualSubmit),
        ],
      ),
      body: Column(
        children: [
          // 进度条
          if (_progress < 1.0) LinearProgressIndicator(value: _progress),

          // WebView
          Expanded(
            child: InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(widget.url)),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                useShouldOverrideUrlLoading: true,
                mediaPlaybackRequiresUserGesture: false,
              ),
              onWebViewCreated: (controller) {
                _controller = controller;
              },
              onLoadStart: (controller, url) {
                setState(() {
                  _currentUrl = url?.toString() ?? '';
                  _progress = 0;
                });
              },
              onLoadStop: (controller, url) {
                setState(() {
                  _progress = 1.0;
                });

                // TODO: 自动检测验证成功
                // 可以注入 JavaScript 来检测页面是否包含特定元素
                // 例如：登录成功、验证码通过等
              },
              onProgressChanged: (controller, progress) {
                setState(() {
                  _progress = progress / 100;
                });
              },
              shouldOverrideUrlLoading: (controller, navigationAction) async {
                final url = navigationAction.request.url;
                if (url != null) {
                  setState(() {
                    _currentUrl = url.toString();
                  });
                }
                return NavigationActionPolicy.ALLOW;
              },
            ),
          ),
        ],
      ),
    );
  }

  /// 手动提交验证结果
  void _manualSubmit() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('提交验证结果'),
        content: TextField(
          decoration: const InputDecoration(
            labelText: '验证结果',
            hintText: '输入验证成功的标志或留空',
          ),
          onSubmitted: (value) {
            Navigator.of(context).pop();
            _submitResult(value);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _submitResult('');
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 提交验证结果
  void _submitResult(String result) {
    // 设置验证结果
    SourceVerificationHelp.setResult(widget.sourceKey, result);

    // 检查并唤醒等待
    SourceVerificationHelp.checkResult(widget.sourceKey);

    // 关闭页面
    Navigator.of(context).pop();
  }
}

/// 导航到 WebView 验证页面
///
/// [context] BuildContext
/// [url] URL
/// [title] 标题
/// [sourceKey] 源的键
/// [sourceName] 源名称
/// [saveResult] 是否保存结果
/// [refetchAfterSuccess] 成功后是否重新获取
Future<void> navigateToWebViewVerification({
  required BuildContext context,
  required String url,
  required String title,
  required String sourceKey,
  required String sourceName,
  bool? saveResult = false,
  bool? refetchAfterSuccess = true,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (context) => WebViewVerificationPage(
        url: url,
        title: title,
        sourceKey: sourceKey,
        sourceName: sourceName,
        saveResult: saveResult,
        refetchAfterSuccess: refetchAfterSuccess,
      ),
    ),
  );
}
