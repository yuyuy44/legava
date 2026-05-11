/// 强调色描边文本视图 - 对应原项目的 AccentStrokeTextView.kt (61行)
///
/// 功能：
/// - 使用主题强调色作为描边
/// - 支持禁用状态
/// - 支持底部背景模式
library;

import 'package:flutter/material.dart';

/// 强调色描边文本视图（对齐原项目 Line 14-60）
class AccentStrokeTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 圆角半径
  final double radius;

  /// 是否处于底部背景模式
  final bool isBottomBackground;

  /// 是否禁用
  final bool enabled;

  /// 文本样式
  final TextStyle? style;

  const AccentStrokeTextView({
    super.key,
    required this.text,
    this.radius = 3.0,
    this.isBottomBackground = false,
    this.enabled = true,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    final accentColor = Theme.of(context).colorScheme.primary;
    final disabledColor = isBottomBackground
        ? (Theme.of(context).brightness == Brightness.light
              ? Colors.grey.withValues(alpha: 0.38)
              : Colors.white.withValues(alpha: 0.38))
        : Colors.grey.withValues(alpha: 0.38);

    final borderColor = enabled ? accentColor : disabledColor;
    final textColor = enabled ? accentColor : disabledColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: borderColor, width: 1),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        text,
        style:
            style?.copyWith(color: style?.color ?? textColor) ??
            TextStyle(color: textColor),
      ),
    );
  }
}
