/// 书籍简介 WebView 页 - 对应上游 `<useweb>` 简介用 WebView 渲染
///
/// 上游把 WebView 内联进详情页；Flutter 侧内联 WebView 无法自适应高度
/// 且会抢占详情页滚动手势，因此改为独立页面展示，渲染能力等价。
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/webview/java_bridge_web_view.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          JavaBridgeWebView(
            html: widget.html,
            baseUrl: widget.baseUrl,
            sourceKey: widget.sourceKey,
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
