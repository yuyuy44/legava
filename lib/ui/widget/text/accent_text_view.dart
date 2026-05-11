/// 强调色文本视图 - 对应原项目的 AccentTextView.kt (22行)
///
/// 功能：
/// - 使用主题强调色显示文本
library;

import 'package:flutter/material.dart';

/// 强调色文本视图（对齐原项目 Line 10-21）
class AccentTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 文本样式
  final TextStyle? style;

  const AccentTextView({super.key, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style:
          style?.copyWith(color: Theme.of(context).colorScheme.primary) ??
          TextStyle(color: Theme.of(context).colorScheme.primary),
    );
  }
}
