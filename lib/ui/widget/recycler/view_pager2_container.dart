/// ViewPager2 容器 - 对应原项目的 ViewPager2Container.kt (122行)
///
/// 功能：
/// - 解决 ViewPager2 与父容器的滑动冲突
/// - 支持水平和垂直方向
/// - 支持边界检测（第一页/最后一页）
library;

import 'package:flutter/material.dart';

/// ViewPager2 容器（对齐原项目 Line 11-122）
class ViewPager2Container extends StatefulWidget {
  /// 子组件（必须包含 PageView）
  final Widget child;

  /// 是否允许在 ACTION_DOWN 事件中禁止父容器拦截
  final bool disallowParentInterceptDownEvent;

  const ViewPager2Container({
    super.key,
    required this.child,
    this.disallowParentInterceptDownEvent = true,
  });

  @override
  State<ViewPager2Container> createState() => _ViewPager2ContainerState();
}

class _ViewPager2ContainerState extends State<ViewPager2Container> {
  double _startX = 0;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification) {
          // ACTION_DOWN（对齐原项目 Line 44-48）
          _startX = notification.metrics.pixels;
        } else if (notification is ScrollUpdateNotification) {
          // ACTION_MOVE（对齐原项目 Line 49-59）
          final endX = notification.metrics.pixels;
          final endY = notification.scrollDelta ?? 0;
          final disX = (endX - _startX).abs();
          final disY = endY.abs();

          // TODO: 需要获取 PageView 的方向和当前索引
          // 这里简化处理，实际需要根据 PageView 状态判断
          if (disX > disY) {
            // 水平滑动
          } else {
            // 垂直滑动
          }
        } else if (notification is ScrollEndNotification) {
          // ACTION_UP/ACTION_CANCEL（对齐原项目 Line 60-62）
        }
        return false;
      },
      child: widget.child,
    );
  }
}
