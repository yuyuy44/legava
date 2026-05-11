/// 次要文本视图 - 对应原项目的 SecondaryTextView.kt (19行)
///
/// 功能：
/// - 使用主题次要文本颜色
library;

import 'package:flutter/material.dart';

/// 次要文本视图（对齐原项目 Line 12-18）
class SecondaryTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 文本样式
  final TextStyle? style;

  const SecondaryTextView({super.key, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style:
          style?.copyWith(
            color: Theme.of(
              context,
            ).textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
          ) ??
          TextStyle(
            color: Theme.of(
              context,
            ).textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
          ),
    );
  }
}
