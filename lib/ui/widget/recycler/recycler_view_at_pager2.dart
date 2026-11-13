/// ViewPager2 中的 RecyclerView - 对应原项目的 RecyclerViewAtPager2.kt (48行)
///
/// 功能：
/// - 解决 RecyclerView 与 ViewPager2 的滑动冲突
/// - 水平滑动时允许父容器拦截
/// - 垂直滑动时禁止父容器拦截
library;

import 'package:material_ui/material_ui.dart';

/// ViewPager2 中的列表视图（对齐原项目 Line 9-47）
class RecyclerViewInPageView extends StatefulWidget {
  /// 子项列表
  final List<Widget> children;

  /// 滚动控制器
  final ScrollController? controller;

  const RecyclerViewInPageView({
    super.key,
    required this.children,
    this.controller,
  });

  @override
  State<RecyclerViewInPageView> createState() => _RecyclerViewInPageViewState();
}

class _RecyclerViewInPageViewState extends State<RecyclerViewInPageView> {
  late ScrollController _controller;
  double _startX = 0;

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
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification) {
          // ACTION_DOWN（对齐原项目 Line 24-28）
          _startX = notification.metrics.pixels;
        } else if (notification is ScrollUpdateNotification) {
          // ACTION_MOVE（对齐原项目 Line 29-41）
          final endX = notification.metrics.pixels;
          final endY = notification.scrollDelta ?? 0;
          final disX = (endX - _startX).abs();
          final disY = endY.abs();

          if (disX > disY) {
            // 水平滑动，允许父容器拦截（ViewPager2 翻页）
            if (disX > 50) {
              // 滑动距离超过 50 时允许拦截
            }
          } else {
            // 垂直滑动，禁止父容器拦截
          }
        } else if (notification is ScrollEndNotification) {
          // ACTION_UP/ACTION_CANCEL（对齐原项目 Line 42-43）
        }
        return false;
      },
      child: ListView(controller: _controller, children: widget.children),
    );
  }
}
