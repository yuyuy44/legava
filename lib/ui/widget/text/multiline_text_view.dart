/// 多行文本视图 - 对应原项目的 MultilineTextView.kt (28行)
///
/// 功能：
/// - 根据父容器给定的高度动态计算行数（calculateLines）
/// - 禁用回退行间距（isFallbackLineSpacing = false，Flutter 文本布局默认无回退行间距）
/// - ellipsize=end 默认行为
library;

import 'package:material_ui/material_ui.dart';

/// 多行文本视图（对齐原项目 Line 8-28）
class MultilineTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 文本样式
  final TextStyle? style;

  /// 文本对齐
  final TextAlign? textAlign;

  /// 软换行
  final bool softWrap;

  /// 溢出处理（对齐原项目 ellipsize=end）
  final TextOverflow overflow;

  const MultilineTextView({
    super.key,
    required this.text,
    this.style,
    this.textAlign,
    this.softWrap = true,
    this.overflow = TextOverflow.ellipsis,
  });

  @override
  Widget build(BuildContext context) {
    final defaultStyle = DefaultTextStyle.of(context).style;
    final mergedStyle = defaultStyle.merge(style);

    return LayoutBuilder(
      builder: (context, constraints) {
        // 对齐原项目 calculateLines: lines = measuredHeight / lineHeight
        final lineHeight = _measureLineHeight(
          mergedStyle,
          constraints.maxWidth,
        );
        if (lineHeight <= 0) {
          return Text(
            text,
            style: mergedStyle,
            textAlign: textAlign,
            softWrap: softWrap,
            overflow: overflow,
          );
        }
        final parentHeight = constraints.maxHeight;
        int? lines;
        if (parentHeight.isFinite) {
          final computed = (parentHeight / lineHeight).floor();
          if (computed > 0) lines = computed;
        }
        return Text(
          text,
          style: mergedStyle,
          textAlign: textAlign,
          softWrap: softWrap,
          overflow: overflow,
          maxLines: lines,
        );
      },
    );
  }

  /// 测量单行高度（对齐原项目 lineHeight = getLineHeight()）
  double _measureLineHeight(TextStyle style, double maxWidth) {
    if (maxWidth.isInfinite) maxWidth = double.maxFinite;
    final textPainter = TextPainter(
      text: TextSpan(text: '汉', style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxWidth);
    return textPainter.height;
  }
}
