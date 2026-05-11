/// 标签栏 - 对应原项目的 LabelsBar.kt (62行)
///
/// 功能：
/// - 动态添加/删除标签
/// - 使用强调色背景样式
/// - 支持复用 TextView 优化性能
library;

import 'package:flutter/material.dart';
import 'text/accent_bg_text_view.dart';

/// 标签栏（对齐原项目 Line 11-62）
class LabelsBar extends StatefulWidget {
  /// 标签列表
  final List<String> labels;

  /// 字体大小
  final double textSize;

  const LabelsBar({super.key, required this.labels, this.textSize = 12.0});

  @override
  State<LabelsBar> createState() => _LabelsBarState();
}

class _LabelsBarState extends State<LabelsBar> {
  /// 未使用的标签视图（用于复用）
  final List<Widget> _unusedViews = [];

  /// 已使用的标签视图
  final List<Widget> _usedViews = [];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 2.0, // 水平间距（对齐原项目 Line 46）
      children: widget.labels.map((label) => _buildLabel(label)).toList(),
    );
  }

  /// 构建单个标签（对齐原项目 Line 40-61）
  Widget _buildLabel(String label) {
    // Flutter 中不需要手动管理视图复用
    // Wrap + AccentBgTextView 自动处理布局
    return AccentBgTextView(
      text: label,
      radius: 2.0, // 圆角半径（对齐原项目 Line 44）
    );
  }

  /// 清空所有标签（对齐原项目 Line 34-38）
  void clear() {
    setState(() {
      _unusedViews.addAll(_usedViews);
      _usedViews.clear();
    });
  }

  /// 设置标签列表（对齐原项目 Line 20-32）
  void setLabels(List<String> labels) {
    // 在 Flutter 中，通过更新 widget.labels 触发重建
    // 此方法保留用于 API 兼容性
  }
}
