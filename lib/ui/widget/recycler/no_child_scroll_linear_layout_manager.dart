/// 无子项滚动线性布局管理器 - 对应原项目的 NoChildScrollLinearLayoutManager.kt (26行)
///
/// 功能：
/// - 阻止 RecyclerView 自动滚动到获得焦点的子项
/// - 用于避免键盘弹出时列表自动滚动
library;

import 'package:material_ui/material_ui.dart';

/// 无子项滚动滚动视图（对齐原项目 Line 9-25）
///
/// Flutter 中通过 NeverScrollableScrollPhysics 或自定义 ScrollController 实现
class NoChildScrollListView extends StatelessWidget {
  /// 子项列表
  final List<Widget> children;

  /// 滚动控制器
  final ScrollController? controller;

  /// 内边距
  final EdgeInsets padding;

  const NoChildScrollListView({
    super.key,
    required this.children,
    this.controller,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    // Flutter 默认不会自动滚动到获得焦点的组件
    // 如果需要完全禁止滚动，可以使用 NeverScrollableScrollPhysics
    return ListView(
      controller: controller,
      padding: padding,
      physics: const NeverScrollableScrollPhysics(), // 禁止自动滚动
      children: children,
    );
  }
}
