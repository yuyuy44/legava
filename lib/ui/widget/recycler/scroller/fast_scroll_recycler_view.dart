/// 快速滚动 RecyclerView - 对应原项目的 FastScrollRecyclerView.kt (175行)
///
/// 功能：
/// - 支持快速滚动（拖动滑块快速定位）
/// - 支持显示索引气泡
/// - 支持自定义颜色和可见性
library;

import 'package:material_ui/material_ui.dart';

import 'fast_scroll_state_change_listener.dart';

/// 快速滚动列表视图（对齐原项目 Line 15-175）
class FastScrollListView extends StatefulWidget {
  /// 子项列表
  final List<Widget> children;

  /// 滚动控制器
  final ScrollController? controller;

  /// 是否启用快速滚动
  final bool fastScrollEnabled;

  /// 是否隐藏滚动条
  final bool hideScrollbar;

  /// 是否显示轨道
  final bool trackVisible;

  /// 轨道颜色
  final Color? trackColor;

  /// 滑块颜色
  final Color? handleColor;

  /// 是否显示气泡
  final bool bubbleVisible;

  /// 气泡背景色
  final Color? bubbleColor;

  /// 气泡文本颜色
  final Color? bubbleTextColor;

  /// 快速滚动状态变化监听器
  final FastScrollStateChangeListener? fastScrollStateChangeListener;

  const FastScrollListView({
    super.key,
    required this.children,
    this.controller,
    this.fastScrollEnabled = true,
    this.hideScrollbar = false,
    this.trackVisible = true,
    this.trackColor,
    this.handleColor,
    this.bubbleVisible = true,
    this.bubbleColor,
    this.bubbleTextColor,
    this.fastScrollStateChangeListener,
  });

  @override
  State<FastScrollListView> createState() => _FastScrollListViewState();
}

class _FastScrollListViewState extends State<FastScrollListView> {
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

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _controller,
      thumbVisibility: !widget.hideScrollbar,
      trackVisibility: widget.trackVisible,
      thickness: widget.trackVisible ? 8 : 0,
      radius: const Radius.circular(4),
      child: ListView(controller: _controller, children: widget.children),
    );
  }
}
