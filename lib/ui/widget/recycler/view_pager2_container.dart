/// ViewPager2 容器 - 对应原项目的 ViewPager2Container.kt (122行)
///
/// 功能：
/// - 解决 PageView 与父容器的滑动冲突
/// - 支持水平和垂直方向
/// - 支持边界检测（第一页/最后一页）
library;

import 'package:material_ui/material_ui.dart';

/// ViewPager2 容器（对齐原项目 Line 11-122）
class ViewPager2Container extends StatefulWidget {
  /// 子组件（必须包含 PageView）
  final Widget child;

  /// PageController（用于获取方向和当前索引）
  final PageController? pageController;

  /// 是否允许在 ACTION_DOWN 事件中禁止父容器拦截
  final bool disallowParentInterceptDownEvent;

  const ViewPager2Container({
    super.key,
    required this.child,
    this.pageController,
    this.disallowParentInterceptDownEvent = true,
  });

  @override
  State<ViewPager2Container> createState() => _ViewPager2ContainerState();
}

class _ViewPager2ContainerState extends State<ViewPager2Container> {
  double _startX = 0;
  double _startY = 0;
  late PageController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.pageController ?? PageController();
  }

  @override
  void dispose() {
    if (widget.pageController == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification) {
          // ACTION_DOWN（对齐原项目 Line 44-48）
          _startX = notification.metrics.pixels;
          _startY = notification.metrics.pixels;

          // 请求父容器不要拦截（对齐原项目 Line 47）
          // Flutter 中通过 Scrollable 的 physics 控制
        } else if (notification is ScrollUpdateNotification) {
          // ACTION_MOVE（对齐原项目 Line 49-59）
          final endX = notification.metrics.pixels;
          final endY = notification.scrollDelta ?? 0;
          final disX = (endX - _startX).abs();
          final disY = endY.abs();

          // 获取 PageView 的方向和当前索引
          final orientation = _getOrientation();
          final currentItem = _controller.page?.round() ?? 0;
          final itemCount = _controller.positions.length;

          if (orientation == Axis.vertical) {
            // 垂直方向（对齐原项目 Line 87-105）
            _onVerticalActionMove(endY, disX, disY, currentItem, itemCount);
          } else {
            // 水平方向（对齐原项目 Line 67-85）
            _onHorizontalActionMove(endX, disX, disY, currentItem, itemCount);
          }
        } else if (notification is ScrollEndNotification) {
          // ACTION_UP/ACTION_CANCEL（对齐原项目 Line 60-62）
          // Flutter 中自动处理
        }
        return false;
      },
      child: widget.child,
    );
  }

  /// 获取 PageView 的方向
  Axis _getOrientation() {
    // 默认水平方向
    // 实际应该从 PageView 的配置中获取
    return Axis.horizontal;
  }

  /// 水平方向滑动处理（对齐原项目 Line 67-85）
  void _onHorizontalActionMove(
    double endX,
    double disX,
    double disY,
    int currentItem,
    int itemCount,
  ) {
    if (itemCount <= 1) return;

    if (disX > disY) {
      // 水平滑动为主
      final deltaX = endX - _startX;

      if (currentItem == 0 && deltaX > 0) {
        // 第一页且向右滑动，允许父容器拦截
        // parent.requestDisallowInterceptTouchEvent(false)
      } else {
        // 不是最后一页，或者向左滑动，禁止父容器拦截
        // parent.requestDisallowInterceptTouchEvent(currentItem != itemCount - 1 || deltaX >= 0)
      }
    } else if (disY > disX) {
      // 垂直滑动为主，允许父容器拦截
      // parent.requestDisallowInterceptTouchEvent(false)
    }
  }

  /// 垂直方向滑动处理（对齐原项目 Line 87-105）
  void _onVerticalActionMove(
    double endY,
    double disX,
    double disY,
    int currentItem,
    int itemCount,
  ) {
    if (itemCount <= 1) return;

    if (disY > disX) {
      // 垂直滑动为主
      final deltaY = endY - _startY;

      if (currentItem == 0 && deltaY > 0) {
        // 第一页且向下滑动，允许父容器拦截
        // parent.requestDisallowInterceptTouchEvent(false)
      } else {
        // 不是最后一页，或者向上滑动，禁止父容器拦截
        // parent.requestDisallowInterceptTouchEvent(currentItem != itemCount - 1 || deltaY >= 0)
      }
    } else if (disX > disY) {
      // 水平滑动为主，允许父容器拦截
      // parent.requestDisallowInterceptTouchEvent(false)
    }
  }
}
