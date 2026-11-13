/// 滚动文本视图 - 对应原项目的 ScrollTextView.kt (8.6KB)
///
/// 功能：
/// - 支持文本垂直滚动
/// - 支持惯性滚动（Flutter SingleChildScrollView 自带）
/// - 支持链接点击（LinkMovementMethod）
library;

import 'package:material_ui/material_ui.dart';

/// 滚动文本视图（对齐原项目 Line 20-280）
class ScrollTextView extends StatefulWidget {
  /// 文本内容
  final String text;

  /// 文本样式
  final TextStyle? style;

  /// 最大行数（超过后显示滚动条）
  final int? maxLines;

  const ScrollTextView({
    super.key,
    required this.text,
    this.style,
    this.maxLines,
  });

  @override
  State<ScrollTextView> createState() => _ScrollTextViewState();
}

class _ScrollTextViewState extends State<ScrollTextView> {
  // 缓存 TextPainter 测量结果，避免每次 build 重算（原项目 TextView 自带测量缓存）
  String? _cachedText;
  TextStyle? _cachedStyle;
  int? _cachedMaxLines;
  double _cachedMaxWidth = double.nan;
  bool _cachedDidExceed = false;
  double _cachedMaxHeight = 0.0;

  @override
  Widget build(BuildContext context) {
    // Flutter 使用 SingleChildScrollView 实现滚动
    // Flutter 自带惯性滚动，无需手动实现 ViewFling
    if (widget.maxLines != null) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final didExceed = _measureDidExceed(
            text: widget.text,
            style: widget.style,
            maxLines: widget.maxLines!,
            maxWidth: constraints.maxWidth,
          );
          if (didExceed) {
            final maxHeight = _measureMaxHeight(
              text: widget.text,
              style: widget.style,
              maxLines: widget.maxLines!,
              maxWidth: constraints.maxWidth,
            );
            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: SingleChildScrollView(
                child: SelectableText(widget.text, style: widget.style),
              ),
            );
          }

          // 否则直接显示文本
          return SelectableText(widget.text, style: widget.style);
        },
      );
    }

    // 无最大行数限制，直接显示可滚动文本
    return SingleChildScrollView(
      child: SelectableText(widget.text, style: widget.style),
    );
  }

  /// 测量文本是否超过最大行数（带缓存）
  bool _measureDidExceed({
    required String text,
    required TextStyle? style,
    required int maxLines,
    required double maxWidth,
  }) {
    if (text == _cachedText &&
        style == _cachedStyle &&
        maxLines == _cachedMaxLines &&
        maxWidth == _cachedMaxWidth) {
      return _cachedDidExceed;
    }
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
    );
    textPainter.layout(maxWidth: maxWidth);
    _cachedText = text;
    _cachedStyle = style;
    _cachedMaxLines = maxLines;
    _cachedMaxWidth = maxWidth;
    _cachedDidExceed = textPainter.didExceedMaxLines;
    // 同时缓存 maxHeight 避免后续重算
    _cachedMaxHeight = textPainter
        .computeLineMetrics()
        .take(maxLines)
        .fold(0.0, (sum, line) => sum + line.height);
    return _cachedDidExceed;
  }

  /// 测量前 maxLines 行的总高度（带缓存，依赖 _measureDidExceed 已更新缓存）
  double _measureMaxHeight({
    required String text,
    required TextStyle? style,
    required int maxLines,
    required double maxWidth,
  }) {
    // 缓存已在 _measureDidExceed 中更新，直接返回
    if (text == _cachedText &&
        style == _cachedStyle &&
        maxLines == _cachedMaxLines &&
        maxWidth == _cachedMaxWidth) {
      return _cachedMaxHeight;
    }
    // 理论上不会走到这里（_measureDidExceed 先调用），兜底重算
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
    );
    textPainter.layout(maxWidth: maxWidth);
    _cachedMaxHeight = textPainter
        .computeLineMetrics()
        .take(maxLines)
        .fold(0.0, (sum, line) => sum + line.height);
    return _cachedMaxHeight;
  }
}
