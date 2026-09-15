/// 骨架屏加载占位
///
/// 用于在网络/耗时加载时预示内容布局，替代单纯的转圈指示。
///
/// 本组件**自实现**，不引入 shimmer 等第三方依赖：骨架屏本质只是一段
/// 循环移动的渐变扫光，自实现可避免为几行效果增加一个包。
///
/// 颜色取自当前主题的 `surfaceContainerHighest` / `surface`，
/// 因此自动适配亮/暗主题，无需手写 isDark 分支。
library;

import 'package:flutter/material.dart';

/// 单个骨架块（带从左到右循环的扫光动画）
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 16,
    this.radius = 4,
  });

  /// 宽度；为 null 时撑满父容器可用宽度
  final double? width;

  /// 高度
  final double height;

  /// 圆角
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    // 必须释放，否则会泄漏定时器（与其他 Ticker 类组件同理）
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final base = colorScheme.surfaceContainerHighest;
    final highlight = colorScheme.surface;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        // 扫光窗口随动画从左向右移动
        final progress = _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1.0 + 2.0 * progress, 0),
              end: Alignment(0.0 + 2.0 * progress, 0),
              colors: <Color>[base, highlight, base],
              stops: const <double>[0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// 列表骨架 —— 模拟「前导图标 + 主标题 + 副标题」的常见列表行
///
/// 用于发现页、搜索结果等网络加载的列表，在真实数据到达前展示布局轮廓。
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.itemCount = 6,
    this.leading = true,
    this.leadingSize = 40,
  });

  /// 占位行数
  final int itemCount;

  /// 是否显示前导圆形占位（对应列表项的图标/头像）
  final bool leading;

  /// 前导占位尺寸
  final double leadingSize;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      // 骨架不可交互，禁用滚动以避免与真实列表的手势冲突
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            if (leading) ...<Widget>[
              SkeletonBox(
                width: leadingSize,
                height: leadingSize,
                radius: leadingSize / 2,
              ),
              const SizedBox(width: 12),
            ],
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SkeletonBox(height: 14),
                  SizedBox(height: 8),
                  // 副标题较窄，模拟真实文本长度差异
                  SkeletonBox(height: 12, width: 140),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
