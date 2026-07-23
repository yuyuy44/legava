/// 文本对话框 - 对应原项目的 TextDialog.kt (126行)
///
/// 功能：
/// - 显示纯文本、HTML 或 Markdown 内容
/// - 支持自动关闭计时器
/// - 支持 BadgeView 倒计时显示
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart';
import 'package:legava_flutter/helpers/webview_env.dart';
import 'package:legava_flutter/utils/color_utils.dart';
import '../../association/on_line_import_activity.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava_flutter/utils/app_i18n.dart';

/// 文本模式枚举（对齐原项目 Line 30-32）
enum TextDialogMode {
  /// Markdown 模式
  md,

  /// HTML 模式
  html,

  /// 纯文本模式
  text,
}

/// 文本对话框回调接口
abstract class TextDialogCallback {
  /// 关闭回调
  void onClose();
}

/// 文本对话框
class TextDialog extends StatefulWidget {
  /// 标题
  final String title;

  /// 文本内容
  final String? content;

  /// 显示模式
  final TextDialogMode mode;

  /// 自动关闭时间（毫秒）
  final int time;

  /// 是否自动关闭
  final bool autoClose;

  /// 回调接口
  final TextDialogCallback? callback;

  const TextDialog({
    super.key,
    required this.title,
    this.content,
    this.mode = TextDialogMode.text,
    this.time = 0,
    this.autoClose = false,
    this.callback,
  });

  @override
  State<TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<TextDialog> {
  // 改用 ValueNotifier 局部重建倒计时 Badge，避免每秒 setState 重建整个 Dialog
  // （含 InAppWebView/MarkdownBody 等重内容）
  final ValueNotifier<int> _remainingTimeNotifier = ValueNotifier<int>(0);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _remainingTimeNotifier.value = widget.time;

    if (_remainingTimeNotifier.value > 0) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _remainingTimeNotifier.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      _remainingTimeNotifier.value -= 1000;
      if (_remainingTimeNotifier.value <= 0) {
        timer.cancel();
        // 倒计时结束
        if (widget.autoClose) {
          Navigator.of(context).pop();
        } else {
          // 允许关闭对话框（Flutter Dialog 默认就是可关闭的）
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(widget.title)),
          // 倒计时 Badge（对齐原项目 Line 104, 109）
          // ValueListenableBuilder 仅重建 Badge，避免每秒重建 Dialog 内容
          ValueListenableBuilder<int>(
            valueListenable: _remainingTimeNotifier,
            builder: (context, remainingTime, _) {
              if (remainingTime <= 0) return const SizedBox.shrink();
              final accentColor = Color(ThemeConfig.getAccentColor());
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${remainingTime ~/ 1000}',
                  style: TextStyle(
                    color: ColorUtils.getPrimaryTextColor(
                      ColorUtils.isColorLight(accentColor),
                    ),
                    fontSize: 12,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: SingleChildScrollView(child: _buildContent()),
      ),
      actions: [
        TextButton(
          onPressed: () {
            widget.callback?.onClose();
            Navigator.of(context).pop();
          },
          child: Text('close'.getString(context)),
        ),
      ],
    );
  }

  Widget _buildContent() {
    final content = widget.content ?? '';

    switch (widget.mode) {
      case TextDialogMode.md:
        // Markdown 模式（对应原项目 Line 74-88）
        // 原项目使用 Markwon + GlideImagesPlugin + HtmlPlugin + TablePlugin
        // Flutter 使用 flutter_markdown_plus，内置支持图片、HTML、表格
        return MarkdownBody(
          data: content,
          selectable: true,
          styleSheet: MarkdownStyleSheet.fromTheme(
            Theme.of(context),
          ).copyWith(p: const TextStyle(fontFamily: 'monospace')),
        );

      case TextDialogMode.html:
        // HTML 模式（对应原项目 Line 90）
        // 原项目使用 binding.textView.setHtml(content)
        // Flutter 解析 HTML 并转换为 RichText
        return _buildHtmlContent(content);

      case TextDialogMode.text:
        // 纯文本模式（对应原项目 Line 92-98）
        if (content.length >= 32 * 1024) {
          final truncatedContent =
              '${content.substring(0, 32 * 1024)}\n\n${AppI18n.t('data_too_large_to_show')}';
          return SelectableText(
            truncatedContent,
            style: const TextStyle(fontFamily: 'monospace'),
          );
        } else {
          return SelectableText(
            content,
            style: const TextStyle(fontFamily: 'monospace'),
          );
        }
    }
  }

  /// 构建 HTML 内容 - 对应原项目 setHtml
  ///
  /// 原项目使用 binding.textView.setHtml(content) 渲染 HTML。
  /// Flutter 使用 InAppWebView 渲染 HTML，保留 HTML 格式。
  Widget _buildHtmlContent(String htmlContent) {
    // 检查内容是否包含 HTML 标签
    final hasHtmlTags = _containsHtmlTags(htmlContent);

    if (!hasHtmlTags) {
      // 无 HTML 标签，直接显示纯文本
      return SelectableText(
        htmlContent,
        style: const TextStyle(fontFamily: 'monospace'),
      );
    }

    // 包含 HTML 标签，使用 InAppWebView 渲染
    return InAppWebView(
      webViewEnvironment: WebViewEnv.instance,
      initialData: InAppWebViewInitialData(data: _wrapHtml(htmlContent)),
      initialSettings: InAppWebViewSettings(
        transparentBackground: true,
        useHybridComposition: true,
        supportZoom: false,
        disableHorizontalScroll: true,
        disableVerticalScroll: false,
        useShouldOverrideUrlLoading: true,
      ),
      shouldOverrideUrlLoading: (controller, navigationAction) async {
        final url = navigationAction.request.url;
        if (url != null) {
          final scheme = url.scheme.toLowerCase();
          // 拦截 legado:// 和 yuedu:// scheme，导航到在线导入页面
          // 对应原项目 WebViewActivity.shouldOverrideUrlLoading
          if (scheme == 'legado' || scheme == 'yuedu') {
            if (mounted) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) =>
                      OnLineImportActivity(url: url.toString()),
                ),
              );
            }
            return NavigationActionPolicy.CANCEL;
          }
          // 非 http/https 协议，尝试用外部浏览器打开
          if (scheme != 'http' && scheme != 'https') {
            try {
              final uri = Uri.parse(url.toString());
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            } catch (_) {}
            return NavigationActionPolicy.CANCEL;
          }
        }
        return NavigationActionPolicy.ALLOW;
      },
      // 对应原项目 onReceivedSslError handler?.proceed()
      onReceivedServerTrustAuthRequest: (controller, challenge) async {
        return ServerTrustAuthResponse(
          action: ServerTrustAuthResponseAction.PROCEED,
        );
      },
    );
  }

  /// 检查内容是否包含 HTML 标签
  bool _containsHtmlTags(String content) {
    final htmlTagRegex = RegExp(r'<[a-zA-Z][^>]*>');
    return htmlTagRegex.hasMatch(content);
  }

  /// 包装 HTML 内容为完整 HTML 文档
  String _wrapHtml(String htmlContent) {
    // 获取当前主题的文本颜色和背景色
    final brightness = Theme.of(context).brightness;
    final textColor = brightness == Brightness.dark ? '#ffffff' : '#000000';
    final bgColor = brightness == Brightness.dark ? '#1e1e1e' : '#ffffff';

    return '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<style>
body {
  color: $textColor;
  background-color: $bgColor;
  font-family: sans-serif;
  padding: 8px;
  margin: 0;
  word-wrap: break-word;
  overflow-wrap: break-word;
}
img {
  max-width: 100%;
  height: auto;
}
a {
  color: #1a73e8;
}
pre {
  white-space: pre-wrap;
  word-wrap: break-word;
}
table {
  border-collapse: collapse;
  width: 100%;
}
td, th {
  border: 1px solid #ddd;
  padding: 4px 8px;
}
</style>
</head>
<body>
$htmlContent
</body>
</html>
''';
  }
}
