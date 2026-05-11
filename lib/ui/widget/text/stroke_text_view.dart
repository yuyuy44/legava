/// 描边文本视图 - 对应原项目的 StrokeTextView.kt (3.9KB)
///
/// 功能：
/// - 显示带描边的文本
/// - 支持自定义描边宽度和颜色
///
/// TODO: 完整实现需要使用 CustomPainter 绘制描边效果
library;

import 'package:flutter/material.dart';

/// 描边文本视图（对齐原项目 Line 14-120）
class StrokeTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 描边宽度
  final double strokeWidth;

  /// 描边颜色
  final Color? strokeColor;

  /// 文本颜色
  final Color? textColor;

  /// 文本样式
  final TextStyle? style;

  const StrokeTextView({
    super.key,
    required this.text,
    this.strokeWidth = 1.0,
    this.strokeColor,
    this.textColor,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    // TODO: 使用 CustomPainter 或 Stack + Text 实现描边效果
    // 原项目使用 Canvas.drawText 绘制描边
    return Text(
      text,
      style:
          style?.copyWith(
            color: textColor ?? Theme.of(context).textTheme.bodyLarge?.color,
          ) ??
          TextStyle(
            color: textColor ?? Theme.of(context).textTheme.bodyLarge?.color,
          ),
    );
  }
}
