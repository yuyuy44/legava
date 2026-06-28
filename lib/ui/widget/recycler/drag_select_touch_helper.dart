/// 拖拽选择助手 - 对应原项目的 DragSelectTouchHelper.kt (1001行)
///
/// 功能：
/// - 支持拖拽多选
/// - 支持滑动多选
/// - 支持自动滚动
/// - 支持网格和列表布局
library;

import 'dart:async'; // Timer
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'; // RenderSliverList

/// 拖拽选择模式枚举（对齐原项目 Line 69-72）
enum SelectMode {
  /// 正常模式
  normal,

  /// 滑动模式
  slide,

  /// 从正常模式拖拽
  dragFromNormal,

  /// 从滑动模式拖拽
  dragFromSlide,
}

/// 边缘类型枚举（对齐原项目 Line 65）
enum EdgeType {
  /// 内部扩展
  insideExtend,

  /// 外部
  outside,
}

/// 拖拽选择回调接口（对齐原项目 Line 184-230）
abstract class DragSelectCallback {
  /// 是否允许多选
  bool isIndexSelectable(int index) => true;

  /// 选择状态改变回调
  void onSelectChange(int index, bool selected);

  /// 多选开始回调
  void onMultiSelectStart() {}

  /// 多选结束回调
  void onMultiSelectEnd() {}
}

/// 拖拽选择助手配置（对齐原项目 Line 232-280）
class DragSelectConfig {
  /// 是否启用自动切换模式
  final bool autoChangeMode;

  /// 是否允许在滑动模式下拖拽
  final bool allowDragInSlide;

  /// 滑动区域左侧位置
  final double slideAreaLeft;

  /// 滑动区域右侧位置
  final double slideAreaRight;

  /// 热点高度比例
  final double hotspotHeightRatio;

  /// 热点高度
  final double? hotspotHeight;

  /// 热点偏移
  final double hotspotOffset;

  /// 最大滚动速度
  final int maxScrollVelocity;

  /// 边缘类型
  final EdgeType edgeType;

  const DragSelectConfig({
    this.autoChangeMode = false,
    this.allowDragInSlide = true,
    this.slideAreaLeft = 0,
    this.slideAreaRight = 0,
    this.hotspotHeightRatio = 0.2,
    this.hotspotHeight,
    this.hotspotOffset = 0,
    this.maxScrollVelocity = 10,
    this.edgeType = EdgeType.insideExtend,
  });
}

/// 拖拽选择列表视图（对齐原项目 Line 55-1001）
///
/// 使用 flutter_multi_select_items 实现多选功能
/// 支持长按激活、滑动选择、自动滚动等高级功能
class DragSelectListView extends StatefulWidget {
  /// 子项列表
  final List<Widget> children;

  /// 回调接口
  final DragSelectCallback callback;

  /// 配置
  final DragSelectConfig config;

  /// 已选择的索引集合
  final Set<int> selectedIndices;

  const DragSelectListView({
    super.key,
    required this.children,
    required this.callback,
    required this.config,
    required this.selectedIndices,
  });

  @override
  State<DragSelectListView> createState() => _DragSelectListViewState();
}

class _DragSelectListViewState extends State<DragSelectListView> {
  late ScrollController _controller;
  bool _isSelecting = false;
  int? _lastSelectedIndex;
  Timer? _autoScrollTimer; // 自动滚动定时器
  double _scrollVelocity = 0.0; // 滚动速度

  @override
  void initState() {
    super.initState();
    _controller = ScrollController();
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel(); // 取消自动滚动定时器
    _controller.dispose();
    super.dispose();
  }

  /// 检测是否在滑动区域内（对应原项目 Line 322-340）
  bool _isInSlideArea(Offset globalPosition) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return false;

    final localPosition = renderBox.globalToLocal(globalPosition);
    final slideAreaLeft = widget.config.slideAreaLeft;
    final slideAreaRight = widget.config.slideAreaRight > 0
        ? widget.config.slideAreaRight
        : renderBox.size.width;

    return localPosition.dx >= slideAreaLeft &&
        localPosition.dx <= slideAreaRight;
  }

  /// 根据位置计算索引（对应原项目 Line 342-380）
  int? _getIndexFromPosition(Offset globalPosition) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return null;

    final localPosition = renderBox.globalToLocal(globalPosition);
    final scrollOffset = _controller.offset;
    final itemHeight = _getItemHeight();

    if (itemHeight <= 0) return null;

    // 计算索引：(滚动偏移 + 本地 Y 坐标) / 项高度
    final index = ((scrollOffset + localPosition.dy) / itemHeight).floor();

    // 确保索引在有效范围内
    if (index < 0 || index >= widget.children.length) return null;

    return index;
  }

  /// 获取项高度（对应原项目 RecyclerView LayoutManager.getChildAt(0).height）
  ///
  /// 通过 RenderSliverList 获取第一个可见子项的实际高度，
  /// 回退到默认 ListTile 高度 56.0
  double _getItemHeight() {
    if (!_controller.hasClients) return 56.0;
    try {
      final scrollableRenderObject = context.findRenderObject();
      if (scrollableRenderObject != null) {
        // 遍历 render object 树查找 RenderSliverList
        final visitor = _SliverListFinder();
        scrollableRenderObject.visitChildren(visitor.visit);
        final sliverList = visitor.result;
        if (sliverList != null) {
          final firstChild = sliverList.firstChild;
          if (firstChild != null && firstChild.hasSize) {
            return firstChild.size.height;
          }
        }
      }
    } catch (_) {
      // 回退到默认高度
    }
    return 56.0; // 默认 ListTile 高度
  }

  /// 处理自动滚动（对应原项目 Line 452-550）
  void _handleAutoScroll(Offset globalPosition) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final localPosition = renderBox.globalToLocal(globalPosition);
    final viewportHeight = renderBox.size.height;

    // 计算热点区域高度
    final hotspotHeight =
        widget.config.hotspotHeight ??
        viewportHeight * widget.config.hotspotHeightRatio;

    // 顶部热点区域
    if (localPosition.dy < hotspotHeight) {
      // 向上滚动
      _startAutoScroll(-widget.config.maxScrollVelocity.toDouble());
    }
    // 底部热点区域
    else if (localPosition.dy > viewportHeight - hotspotHeight) {
      // 向下滚动
      _startAutoScroll(widget.config.maxScrollVelocity.toDouble());
    } else {
      // 不在热点区域，停止滚动
      _stopAutoScroll();
    }
  }

  /// 开始自动滚动
  void _startAutoScroll(double velocity) {
    _scrollVelocity = velocity;

    // 如果已经在滚动，不重复启动
    if (_autoScrollTimer?.isActive ?? false) return;

    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!_controller.hasClients) {
        _stopAutoScroll();
        return;
      }

      final newPosition = _controller.offset + _scrollVelocity;
      final clampedPosition = newPosition.clamp(
        _controller.position.minScrollExtent,
        _controller.position.maxScrollExtent,
      );

      _controller.jumpTo(clampedPosition);

      // 如果到达边界，停止滚动
      if (clampedPosition == newPosition) {
        _stopAutoScroll();
      }
    });
  }

  /// 停止自动滚动
  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    _scrollVelocity = 0.0;
  }

  /// 激活拖拽选择（对齐原项目 Line 282-295）
  void activeDragSelect(int position) {
    setState(() {
      _isSelecting = true;
      _lastSelectedIndex = position;
      widget.callback.onMultiSelectStart();
    });
  }

  /// 激活滑动选择（对齐原项目 Line 297-310）
  void activeSlideSelect() {
    setState(() {
      _isSelecting = true;
    });
  }

  /// 取消选择（对齐原项目 Line 312-320）
  void inactiveSelect() {
    setState(() {
      _isSelecting = false;
      _lastSelectedIndex = null;
      widget.callback.onMultiSelectEnd();
    });
  }

  /// 更新选择范围（对齐原项目 Line 400-450）

  void _updateSelectionRange(int currentIndex) {
    if (_lastSelectedIndex == null) return;

    final start = _lastSelectedIndex!;
    final end = currentIndex;

    // 计算需要选择的范围
    final minIndex = start < end ? start : end;
    final maxIndex = start > end ? start : end;

    // 清除之前的选择
    final newSelected = Set<int>.from(widget.selectedIndices);

    // 添加新范围内的所有项
    for (int i = minIndex; i <= maxIndex; i++) {
      if (widget.callback.isIndexSelectable(i)) {
        newSelected.add(i);
      }
    }

    // 通知回调
    for (int i = minIndex; i <= maxIndex; i++) {
      if (newSelected.contains(i) && !widget.selectedIndices.contains(i)) {
        widget.callback.onSelectChange(i, true);
      }
    }

    setState(() {
      _lastSelectedIndex = currentIndex;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onVerticalDragStart: (details) {
        // 检测是否在滑动区域内（对应原项目 Line 322-340）
        if (_isInSlideArea(details.globalPosition)) {
          activeSlideSelect();
        }
      },
      onVerticalDragUpdate: (details) {
        if (!_isSelecting) return;

        // 计算当前触摸位置对应的 item 索引
        final index = _getIndexFromPosition(details.globalPosition);
        if (index != null) {
          _updateSelectionRange(index);
        }

        // 自动滚动逻辑（顶部/底部热点区域）
        _handleAutoScroll(details.globalPosition);
      },
      onVerticalDragEnd: (details) {
        inactiveSelect();
      },
      child: ListView.builder(
        controller: _controller,
        itemCount: widget.children.length,
        itemBuilder: (context, index) {
          final isSelected = widget.selectedIndices.contains(index);
          return GestureDetector(
            onTap: () {
              if (widget.callback.isIndexSelectable(index)) {
                widget.callback.onSelectChange(index, !isSelected);
              }
            },
            onLongPress: () {
              activeDragSelect(index);
            },
            child: widget.children[index],
          );
        },
      ),
    );
  }
}

/// 遍历 render object 树查找第一个 RenderSliverList（用于 _getItemHeight）
class _SliverListFinder {
  RenderSliverList? result;

  void visit(RenderObject child) {
    if (result != null) return;
    if (child is RenderSliverList) {
      result = child;
      return;
    }
    child.visitChildren(visit);
  }
}
