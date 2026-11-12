import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/helpers/webview/webview_utils.dart' as wv;
import 'package:webview_all/webview_all.dart';

/// 底部半屏 WebView - 对应上游 `ui/widget/dialog/BottomWebViewDialog.kt`
///
/// 上游用它承载书源登录、验证码、书源 JS 里 `java.open` 打开的网页，
/// 以及「自定义按钮」回调页。与全屏浏览页的区别只是形态：高度约 3/4、
/// 可下滑关闭，其余（UA、Cookie、外链跳转）与浏览页一致。
Future<void> showBottomWebViewSheet(
  BuildContext context, {
  String? url,
  String? html,
  String? title,
  String? userAgent,
  Map<String, String>? headers,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.75,
      child: BottomWebViewSheet(
        url: url,
        html: html,
        title: title,
        userAgent: userAgent,
        headers: headers,
      ),
    ),
  );
}

class BottomWebViewSheet extends StatefulWidget {
  const BottomWebViewSheet({
    super.key,
    this.url,
    this.html,
    this.title,
    this.userAgent,
    this.headers,
  });

  final String? url;
  final String? html;
  final String? title;
  final String? userAgent;
  final Map<String, String>? headers;

  @override
  State<BottomWebViewSheet> createState() => _BottomWebViewSheetState();
}

class _BottomWebViewSheetState extends State<BottomWebViewSheet> {
  WebViewController? _controller;
  bool _ready = false;
  String? _error;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    try {
      final controller = await wv.createWebViewController(
        userAgent: widget.userAgent,
      );
      if (!mounted) return;
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            if (!mounted) return;
            setState(() {
              _progress = 0;
              _error = null;
            });
          },
          onPageFinished: (url) {
            if (!mounted) return;
            setState(() => _progress = 1);
          },
          onProgress: (progress) {
            if (!mounted) return;
            setState(() => _progress = progress / 100.0);
          },
          onWebResourceError: (error) {
            if (!mounted) return;
            // 主框架失败才提示；子框架（广告/iframe）失败忽略
            if (error.isForMainFrame == false) return;
            setState(() => _error = error.description);
          },
        ),
      );
      if (!mounted) return;
      setState(() {
        _controller = controller;
        _ready = true;
      });

      final html = widget.html;
      if (html != null && html.isNotEmpty) {
        await controller.loadHtmlString(html);
        return;
      }
      final url = widget.url;
      if (url != null && url.isNotEmpty) {
        await wv.loadUrl(controller, url, headers: widget.headers);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    }
  }

  Future<void> _copyUrl() async {
    // webview_all 没有暴露 getUrl，退回复制打开时的地址
    final url = widget.url;
    if (url == null || url.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('copied_to_clipboard'.getString(context))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        // 拖动条
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: theme.dividerColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Row(
          children: [
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.title ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
            ),
            IconButton(
              onPressed: () => unawaited(_copyUrl()),
              icon: const Icon(Icons.link),
              tooltip: 'copy_url_label'.getString(context),
            ),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
              tooltip: 'close'.getString(context),
            ),
          ],
        ),
        if (_progress > 0 && _progress < 1)
          LinearProgressIndicator(value: _progress, minHeight: 2),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  setState(() {
                    _error = null;
                    _ready = false;
                  });
                  unawaited(_init());
                },
                child: Text('retry'.getString(context)),
              ),
            ],
          ),
        ),
      );
    }
    if (!_ready || _controller == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return WebViewWidget(controller: _controller!);
  }
}
