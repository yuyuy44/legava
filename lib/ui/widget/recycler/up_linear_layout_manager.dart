/// 向上滚动线性布局管理器 - 对应原项目的 UpLinearLayoutManager.kt (47行)
///
/// 功能：
/// - 支持平滑滚动到指定位置
/// - 支持自定义偏移量
/// - 滚动时对齐到顶部
library;

import 'package:flutter/material.dart';

/// 向上滚动列表视图（对齐原项目 Line 8-46）
class UpScrollListView extends StatefulWidget {
  /// 子项列表
  final List<Widget> children;

  /// 滚动控制器
  final ScrollController? controller;

  const UpScrollListView({super.key, required this.children, this.controller});

  @override
  State<UpScrollListView> createState() => _UpScrollListViewState();
}

class _UpScrollListViewState extends State<UpScrollListView> {
  late ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? ScrollController();
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  /// 平滑滚动到指定位置（对齐原项目 Line 10-12）
  Future<void> smoothScrollToPosition(int index, {double offset = 0}) async {
    if (index < 0 || index >= widget.children.length) return;

    // Flutter 使用 animateTo 实现平滑滚动
    await _controller.animateTo(
      index * 50.0 + offset, // 假设每项高度 50，实际需要根据内容计算
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(controller: _controller, children: widget.children);
  }
}
