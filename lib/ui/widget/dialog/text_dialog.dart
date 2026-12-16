/// 文本对话框 - 的 TextDialog.kt (126行)
///
/// 功能：
/// - 显示纯文本、HTML 或 Markdown 内容
/// - 支持自动关闭计时器
/// - 支持 BadgeView 倒计时显示
library;

import 'dart:async';

import '../../../constants/app_schemes.dart';

import 'package:material_ui/material_ui.dart';
import 'package:legava/utils/markdown_theme_bridge.dart';
import 'package:webview_all/webview_all.dart';
import 'package:legava/helpers/webview/webview_utils.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/utils/text_search.dart';

import '../../association/on_line_import_activity.dart';
import 'keyboard_safe_dialog.dart';

import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/utils/app_i18n.dart';

/// 文本模式枚举（Line 30-32）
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

  // ==================== 页内查找（对应TextDialog 的搜索栏）====================
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _searchVisible = false;
  String _searchQuery = '';
  List<({int start, int end})> _searchRanges = const [];
  int _searchIndex = -1;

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
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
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
    final contentHeight = (MediaQuery.sizeOf(context).height * 0.62).clamp(
      180.0,
      400.0,
    );

    return KeyboardSafeDialog(
      child: AlertDialog(
        title: Row(
          children: [
            Expanded(child: Text(widget.title)),
            if (_supportsSearch)
              IconButton(
                icon: Icon(_searchVisible ? Icons.search_off : Icons.search),
                tooltip: 'search'.getString(context),
                onPressed: _toggleSearch,
              ),
            ValueListenableBuilder<int>(
              valueListenable: _remainingTimeNotifier,
              builder: (context, remainingTime, _) {
                if (remainingTime <= 0) return const SizedBox.shrink();
                final accentColor = Color(ThemeConfig.getAccentColor());
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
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
          height: contentHeight,
          child: Column(
            children: [
              if (_searchVisible) _buildSearchBar(),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  child: _buildContent(),
                ),
              ),
            ],
          ),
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
      ),
    );
  }

  /// 当前内容是否支持页内查找。
  ///
  /// 含 HTML 标签的 WebView 渲染无法注入高亮，因此不显示查找入口
  /// （不弹「不支持」提示）；Markdown 在查找态改用原文 + 高亮显示，
  /// 清空搜索后恢复 Markdown 渲染。
  bool get _supportsSearch =>
      !(widget.mode == TextDialogMode.html &&
          _containsHtmlTags(widget.content ?? ''));

  /// 查找所针对的文本：纯文本模式与实际展示一致（含 32KB 截断）
  String get _searchableText {
    final content = widget.content ?? '';
    if (widget.mode == TextDialogMode.text && content.length >= 32 * 1024) {
      return content.substring(0, 32 * 1024);
    }
    return content;
  }

  void _toggleSearch() {
    setState(() {
      _searchVisible = !_searchVisible;
      if (!_searchVisible) {
        _searchController.clear();
        _searchQuery = '';
        _searchRanges = const [];
        _searchIndex = -1;
      }
    });
    if (_searchVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocusNode.requestFocus();
      });
    }
  }

  void _onSearchChanged(String query) {
    final ranges = findTextRanges(_searchableText, query);
    setState(() {
      _searchQuery = query;
      _searchRanges = ranges;
      _searchIndex = ranges.isEmpty ? -1 : 0;
    });
  }

  void _moveSearch(int direction) {
    if (_searchRanges.isEmpty) return;
    setState(() {
      _searchIndex = cycleTextMatchIndex(
        _searchIndex,
        direction,
        _searchRanges.length,
      );
    });
  }

  Widget _buildSearchBar() {
    final count = _searchRanges.isEmpty
        ? '0/0'
        : '${_searchIndex + 1}/${_searchRanges.length}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'search'.getString(context),
                prefixIcon: const Icon(Icons.search, size: 18),
              ),
              textInputAction: TextInputAction.search,
              onChanged: _onSearchChanged,
              onSubmitted: (_) => _moveSearch(1),
            ),
          ),
          const SizedBox(width: 4),
          Text(count, style: Theme.of(context).textTheme.bodySmall),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_up),
            tooltip: 'help_search_prev'.getString(context),
            onPressed: _searchRanges.isEmpty ? null : () => _moveSearch(-1),
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down),
            tooltip: 'help_search_next'.getString(context),
            onPressed: _searchRanges.isEmpty ? null : () => _moveSearch(1),
          ),
        ],
      ),
    );
  }

  /// 按命中区间渲染带高亮的文本（当前命中加深）
  Widget _buildHighlightedText(String text) {
    final accent = Color(ThemeConfig.getAccentColor());
    final spans = <TextSpan>[];
    var cursor = 0;
    for (var i = 0; i < _searchRanges.length; i++) {
      final range = _searchRanges[i];
      if (range.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, range.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(range.start, range.end),
          style: TextStyle(
            backgroundColor: accent.withValues(
              alpha: i == _searchIndex ? 0.55 : 0.22,
            ),
            fontWeight: i == _searchIndex ? FontWeight.bold : null,
          ),
        ),
      );
      cursor = range.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return SelectableText.rich(
      TextSpan(
        children: spans,
        style: const TextStyle(fontFamily: 'monospace'),
      ),
    );
  }

  Widget _buildContent() {
    // 查找激活且有输入时，统一显示「原文 + 高亮」：MarkdownBody 无法
    // 注入 TextSpan，只能临时降级为原文，清空搜索后恢复渲染。
    if (_searchVisible && _searchQuery.isNotEmpty) {
      return _buildHighlightedText(_searchableText);
    }

    final content = widget.content ?? '';

    switch (widget.mode) {
      case TextDialogMode.md:
        // Markdown 模式（Line 74-88）
        // 使用 Markwon + GlideImagesPlugin + HtmlPlugin + TablePlugin
        // Flutter 使用 flutter_markdown_plus，内置支持图片、HTML、表格
        return MarkdownBody(
          data: content,
          selectable: true,
          styleSheet: monospaceMarkdownStyleSheet(Theme.of(context)),
        );

      case TextDialogMode.html:
        // HTML 模式（Line 90）
        // 使用 binding.textView.setHtml(content)
        // Flutter 解析 HTML 并转换为 RichText
        return _buildHtmlContent(content);

      case TextDialogMode.text:
        // 纯文本模式（Line 92-98）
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

  /// 构建 HTML 内容 - setHtml
  ///
  /// 使用 binding.textView.setHtml(content) 渲染 HTML。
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

    // 包含 HTML 标签，使用 WebView 渲染
    return SimpleHtmlWebView(
      html: _wrapHtml(htmlContent),
      onNavigationRequest: _handleNavigationRequest,
    );
  }

  /// 导航拦截：legado/yuedu 跳导入页，其它 scheme 交系统
  Future<NavigationDecision> _handleNavigationRequest(
    NavigationRequest request,
  ) async {
    // 子框架（iframe/广告）交给 WebView 自己处理：iOS 的 WKWebView 会对
    // 每个子框架都回调，若在这里拦截或弹提示，会拖慢页面加载。
    if (!shouldHandleNavigationRequest(request)) {
      return NavigationDecision.navigate;
    }
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.navigate;
    final scheme = uri.scheme.toLowerCase();
    if (isInternalScheme(scheme)) {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => OnLineImportActivity(url: request.url),
          ),
        );
      }
      return NavigationDecision.prevent;
    }
    if (scheme == 'http' || scheme == 'https') {
      return NavigationDecision.navigate;
    }
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
    return NavigationDecision.prevent;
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
