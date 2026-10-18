/// 标签栏 - 对应原项目的 LabelsBar.kt (62行)
///
/// 功能：
/// - 显示一组强调色背景标签
/// - 子项使用 AccentBgTextView，padding(3dp,0,3dp,0)，radius=2，mr=2dp
/// - 默认 textSize=12
///
/// 说明：原项目为 LinearLayout（命令式 addLabel/clear/setLabels + 视图复用）。
/// Flutter 中通过 Widget 树自动管理复用，故移除 _unusedViews/_usedViews 等死代码。
library;

import 'package:flutter/material.dart';
import 'text/accent_bg_text_view.dart';

/// 标签栏（对齐原项目 Line 11-62）
class LabelsBar extends StatelessWidget {
  /// 标签列表
  final List<String> labels;

  /// 字体大小（对齐原项目 Line 18: textSize = 12f）
  final double textSize;

  /// 子项水平间距（对齐原项目 Line 46: lp.setMargins(0, 0, 2.dpToPx(), 0)）
  final double spacing;

  const LabelsBar({
    super.key,
    required this.labels,
    this.textSize = 12.0,
    this.spacing = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const SizedBox.shrink();
    return Wrap(
      // D13: 标签自动换行后逐行居中
      alignment: WrapAlignment.center,
      spacing: spacing,
      runSpacing: spacing,
      children: labels.map((label) => _buildLabel(label)).toList(),
    );
  }

  /// 构建单个标签（对齐原项目 Line 40-61）
  Widget _buildLabel(String label) {
    return Padding(
      // 对齐原项目 Line 43: setPadding(3.dpToPx(), 0, 3.dpToPx(), 0)
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: AccentBgTextView(
        text: label,
        radius: 2.0, // 对齐原项目 Line 44: setRadius(2)
        padding: EdgeInsets.zero, // AccentBgTextView 自身不重复 padding
        style: TextStyle(
          fontSize: textSize,
          // 对齐原项目 Line 49: maxLines = 1
        ),
      ),
    );
  }
}
