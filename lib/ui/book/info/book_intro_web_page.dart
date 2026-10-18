/// 书籍简介 WebView 页 - 对应上游 `<useweb>` 简介用 WebView 渲染
///
/// 上游把 WebView 内联进详情页；Flutter 侧内联 WebView 无法自适应高度
/// 且会抢占详情页滚动手势，因此改为独立页面展示，渲染能力等价。
library;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'package:legava/utils/app_i18n.dart';

/// `<useweb>` 简介全屏渲染页
class BookIntroWebPage extends StatefulWidget {
  /// HTML 片段
  final String html;

  /// 标题（一般传书名）
  final String title;

  /// 相对地址基准（一般传书籍 URL）
  final String? baseUrl;

  const BookIntroWebPage({
    super.key,
    required this.html,
    required this.title,
    this.baseUrl,
  });

  @override
  State<BookIntroWebPage> createState() => _BookIntroWebPageState();
}

class _BookIntroWebPageState extends State<BookIntroWebPage> {
  bool _loading = true;

  /// 包一层基础样式：正文可读、图片不溢出
  String get _document => '''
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
</head>
<body>${widget.html}</body>
</html>
''';

  @override
  Widget build(BuildContext context) {
    final baseUrl = widget.baseUrl;
    final WebUri? baseUri = (baseUrl != null &&
            (baseUrl.startsWith('http://') || baseUrl.startsWith('https://')))
        ? WebUri(baseUrl)
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          InAppWebView(
            initialData: InAppWebViewInitialData(
              data: _document,
              mimeType: 'text/html',
              encoding: 'utf-8',
              baseUrl: baseUri,
            ),
            onLoadStop: (_, _) {
              if (mounted && _loading) setState(() => _loading = false);
            },
            onReceivedError: (_, _, _) {
              if (mounted && _loading) setState(() => _loading = false);
            },
          ),
          if (_loading)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

/// 错误占位文案（供调用方复用）
String bookIntroWebErrorText() => AppI18n.t('load_failed');
