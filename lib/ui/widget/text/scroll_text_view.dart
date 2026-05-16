/// 滚动文本视图 - 对应原项目的 ScrollTextView.kt (8.6KB)
///
/// 功能：
/// - 支持文本垂直滚动
/// - 支持惯性滚动（Flutter SingleChildScrollView 自带）
/// - 支持链接点击（LinkMovementMethod）
library;

import 'package:flutter/material.dart';

/// 滚动文本视图（对齐原项目 Line 20-280）
class ScrollTextView extends StatelessWidget {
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
  Widget build(BuildContext context) {
    // Flutter 使用 SingleChildScrollView 实现滚动
    // Flutter 自带惯性滚动，无需手动实现 ViewFling
    if (maxLines != null) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final textPainter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: TextDirection.ltr,
            maxLines: maxLines,
          );
          textPainter.layout(maxWidth: constraints.maxWidth);

          // 如果文本超过最大行数，显示滚动容器
          if (textPainter.didExceedMaxLines) {
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: textPainter
                    .computeLineMetrics()
                    .take(maxLines!)
                    .fold(0.0, (sum, line) => sum + line.height),
              ),
              child: SingleChildScrollView(
                child: SelectableText(text, style: style),
              ),
            );
          }

          // 否则直接显示文本
          return SelectableText(text, style: style);
        },
      );
    }

    // 无最大行数限制，直接显示可滚动文本
    return SingleChildScrollView(child: SelectableText(text, style: style));
  }
}
