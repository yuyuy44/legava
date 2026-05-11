/// 主要文本视图 - 对应原项目的 PrimaryTextView.kt (19行)
///
/// 功能：
/// - 使用主题主要文本颜色
library;

import 'package:flutter/material.dart';

/// 主要文本视图（对齐原项目 Line 12-18）
class PrimaryTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 文本样式
  final TextStyle? style;

  const PrimaryTextView({super.key, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style:
          style?.copyWith(
            color: Theme.of(context).textTheme.bodyLarge?.color,
          ) ??
          TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color),
    );
  }
}
