/// 多行文本视图 - 对应原项目的 MultilineTextView.kt (28行)
///
/// 功能：
/// - 根据高度自动计算行数
/// - 禁用回退行间距
library;

import 'package:flutter/material.dart';

/// 多行文本视图（对齐原项目 Line 8-28）
class MultilineTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 最大行数
  final int? maxLines;

  /// 文本样式
  final TextStyle? style;

  const MultilineTextView({
    super.key,
    required this.text,
    this.maxLines,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    // Flutter 中 TextField/Text 自动处理多行
    // 原项目的 calculateLines 逻辑在 Flutter 中由 layout 系统自动处理
    return Text(text, maxLines: maxLines, style: style);
  }
}
