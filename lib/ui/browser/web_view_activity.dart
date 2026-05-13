/// WebView 验证页面
///
/// 用于显示网页并处理验证
///
/// 对应原项目: io.legado.app.ui.browser.WebViewActivity
library;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:legado_flutter/helpers/source/source_verification_help.dart';
import 'package:legado_flutter/models/analyze_rule/analyze_url.dart';
import 'package:legado_flutter/data/app_database.dart';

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
  bool _isCloudflareChallenge = false; // 标记是否是 Cloudflare 挑战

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
              onLoadStop: (controller, url) async {
                setState(() {
                  _progress = 1.0;
                });

                // 自动检测验证成功（对应原项目 onPageFinished Line 288-310）
                // 1. 注入 JavaScript 检测 Cloudflare 挑战
                try {
                  final result = await controller.evaluateJavascript(
                    source: '!!window._cf_chl_opt',
                  );

                  if (result == true || result == 'true') {
                    // 检测到 Cloudflare 挑战
                    _isCloudflareChallenge = true;
                    print('WebView: 检测到 Cloudflare 挑战');
                  } else if (_isCloudflareChallenge &&
                      widget.saveResult == true) {
                    // Cloudflare 挑战已完成，自动保存验证结果
                    print('WebView: Cloudflare 挑战完成，自动保存验证结果');
                    await _autoSaveVerificationResult(controller);
                  }
                } catch (e) {
                  print('WebView: 检测 Cloudflare 挑战失败: $e');
                }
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

  /// 自动保存验证结果（对应原项目 saveVerificationResult Line 96-124）
  Future<void> _autoSaveVerificationResult(
    InAppWebViewController controller,
  ) async {
    if (widget.saveResult != true) {
      // 不需要保存结果，直接关闭
      if (mounted) {
        Navigator.of(context).pop();
      }
      return;
    }

    try {
      String htmlContent;

      if (widget.refetchAfterSuccess == true) {
        // 重新获取页面内容（对应原项目 Line 100-113）
        print('WebView: 重新获取页面内容');

        try {
          // 1. 从数据库获取书源
          final bookSource = await appDb.bookSourceDao.getBookSource(
            widget.sourceKey,
          );

          if (bookSource != null) {
            // 2. 使用 AnalyzeUrl 重新获取页面内容
            final analyzeUrl = AnalyzeUrl(
              mUrl: widget.url,
              source: bookSource,
              headerMapF: {}, // 空 headerMap，AnalyzeUrl 会从书源中获取
            );

            // 3. 发送 HTTP 请求获取页面内容
            final response = await analyzeUrl.getStrResponseAwait(
              useWebViewParam: false, // 不使用 WebView，直接 HTTP 请求
            );

            htmlContent = response.body ?? '';
            print('WebView: 通过 AnalyzeUrl 重新获取成功 (${htmlContent.length} 字符)');
          } else {
            // 书源不存在，降级为 JavaScript 获取
            print('WebView: 书源不存在，降级为 JavaScript 获取');
            final result = await controller.evaluateJavascript(
              source: 'document.documentElement.outerHTML',
            );
            htmlContent = result?.toString() ?? '';
          }
        } catch (e) {
          print('WebView: AnalyzeUrl 重新获取失败: $e，降级为 JavaScript 获取');
          // 降级为 JavaScript 获取
          final result = await controller.evaluateJavascript(
            source: 'document.documentElement.outerHTML',
          );
          htmlContent = result?.toString() ?? '';
        }
      } else {
        // 通过 JavaScript 获取当前页面 HTML（对应原项目 Line 115-122）
        final result = await controller.evaluateJavascript(
          source: 'document.documentElement.outerHTML',
        );
        htmlContent = result?.toString() ?? '';
      }

      // 清理 HTML 字符串（去除转义字符）
      htmlContent = htmlContent.replaceAll('\\"', '"').replaceAll('\\n', '\n');

      // 保存验证结果
      SourceVerificationHelp.setResult(widget.sourceKey, htmlContent);

      print('WebView: 验证结果已保存 (${htmlContent.length} 字符)');

      // 关闭页面
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      print('WebView: 自动保存验证结果失败: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('自动保存失败: $e')));
      }
    }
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
