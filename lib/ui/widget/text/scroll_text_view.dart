/// 滚动文本视图 - 对应原项目的 ScrollTextView.kt (8.6KB)
///
/// 功能：
/// - 支持文本水平滚动（跑马灯效果）
///
/// TODO: 完整实现需要使用 AnimationController 实现自动滚动
library;

import 'package:flutter/material.dart';

/// 滚动文本视图（对齐原项目 Line 20-280）
class ScrollTextView extends StatelessWidget {
  /// 文本内容
  final String text;

  /// 文本样式
  final TextStyle? style;

  const ScrollTextView({super.key, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    // TODO: 使用 AnimationController + Transform.translate 实现跑马灯效果
    // 原项目使用 ObjectAnimator 实现自动滚动
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Text(text, style: style),
    );
  }
}
