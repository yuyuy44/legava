/// 斜角标签视图 - 对应原项目的 BevelLabelView.kt (10.9KB)
///
/// 功能：
/// - 在角落显示斜角标签
/// - 支持自定义位置和样式
///
/// TODO: 完整实现需要使用 CustomPainter 绘制斜角三角形
library;

import 'package:flutter/material.dart';

/// 斜角标签视图（对齐原项目 Line 20-347）
class BevelLabelView extends StatelessWidget {
  /// 标签文本
  final String label;

  /// 位置（topLeft/topRight/bottomLeft/bottomRight）
  final Alignment alignment;

  /// 背景颜色
  final Color? backgroundColor;

  /// 文本颜色
  final Color? textColor;

  const BevelLabelView({
    super.key,
    required this.label,
    this.alignment = Alignment.topRight,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    // TODO: 使用 CustomPainter 绘制斜角三角形标签
    // 原项目使用 Canvas 绘制复杂的斜角效果
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor ?? Theme.of(context).colorScheme.primary,
      ),
      child: Text(
        label,
        style: TextStyle(color: textColor ?? Colors.white, fontSize: 12),
      ),
    );
  }
}
