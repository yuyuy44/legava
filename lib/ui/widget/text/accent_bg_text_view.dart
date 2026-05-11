/// 强调色背景文本视图 - 对应原项目的 AccentBgTextView.kt (53行)
///
/// 功能：
/// - 使用主题强调色作为背景
/// - 自动调整文本颜色（黑/白）以确保可读性
/// - 支持自定义圆角
library;

import 'package:flutter/material.dart';

/// 强调色背景文本视图（对齐原项目 Line 14-52）
class AccentBgTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 圆角半径
  final double radius;

  /// 文本样式
  final TextStyle? style;

  const AccentBgTextView({
    super.key,
    required this.text,
    this.radius = 0.0,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    final accentColor = Theme.of(context).colorScheme.primary;
    final isLight = _isColorLight(accentColor);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: accentColor,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        text,
        style:
            style?.copyWith(
              color: style?.color ?? (isLight ? Colors.black : Colors.white),
            ) ??
            TextStyle(color: isLight ? Colors.black : Colors.white),
      ),
    );
  }

  /// 判断颜色是否为浅色
  bool _isColorLight(Color color) {
    return color.computeLuminance() > 0.5;
  }
}
