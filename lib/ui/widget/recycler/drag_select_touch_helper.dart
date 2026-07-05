/// 拖拽选择助手 - 对应原项目的 DragSelectTouchHelper.kt (1001行)
///
/// 功能：
/// - 支持拖拽多选
/// - 支持滑动多选
/// - 支持自动滚动
/// - 支持网格和列表布局
///
/// // TODO: [平台限制] 原项目 6 个 Adapter（book_source/txt_toc_rule/rss_source/
/// //   replace_rule/dict_rule/bookshelf_manage）使用 Mode.ToggleAndReverse + setSlideArea(16,50)
/// //   实现拖拽多选。Flutter 平台限制：GestureDetector 与 ReorderableListView 拖拽排序手势冲突，
/// //   无法同时实现拖拽排序+拖拽多选（详见下方评估结论）。各 Activity 暂用简化多选实现
/// //   （长按进入多选 + 单击切换），缺少拖拽批量选择和增量反选功能。
///
/// // ============================================================================
/// // 评估结论（2026-07-05，txt_toc_rule_activity 试点集成）
/// // ============================================================================
/// // 状态：DragSelectListView 当前实现存在严重架构问题，无法集成到使用 ReorderableListView
/// //       的 Activity（如 txt_toc_rule_activity）。属于 Flutter 平台限制（规范第 6 条）。
/// //
/// // 关键问题（按严重程度排序）：
/// // 1. [致命] GestureDetector 包裹整个 ListView（build() Line 479）会拦截所有垂直拖拽事件，
/// //    与 ReorderableListView 的拖拽排序手势直接冲突。Flutter 没有像 Android
/// //    OnItemTouchListener 那样的协作机制（原项目 DragSelectTouchHelper 仅在已激活选择状态时
/// //    才拦截 ACTION_MOVE，让 ItemTouchHelper 在其他情况下处理拖拽排序）。
/// // 2. [致命] 不支持 onReorder。DragSelectListView 内部使用 ListView.builder，无法替代
/// //    ReorderableListView。原项目通过 RecyclerView + ItemTouchHelper 二者独立组合实现，
/// //    Flutter 中 ReorderableListView 是封装好的整体 Widget，无法简单合并。
/// // 3. [中] ScrollController 内部创建（initState Line 250），外部无法传入，无法与
/// //    PullToRefresh 等集成。
/// // 4. [中] _getIndexFromPosition（Line 276-293）假设所有项高度相同，仅取 firstChild.height。
/// //    对可变高度列表会出错。txt_toc_rule 列表项高度一致，此问题不致命。
/// // 5. [低] GestureDetector 包裹子项（Line 506-516）与外部 GestureDetector 嵌套，
/// //    事件路由不确定，可能影响子项 onTap。
/// // 6. [低] _SliverListFinder 只找第一个 RenderSliverList，CustomScrollView 多 SliverList
/// //    场景会找错。当前单一 ListView 场景不是问题。
/// //
/// // 原项目协作机制（无法在 Flutter 直接复现）：
/// // - DragSelectTouchHelper.attachToRecyclerView() 添加 OnItemTouchListener
/// // - ItemTouchHelper.attachToRecyclerView() 独立添加，通过 isLongPressDragEnabled 控制
/// // - DragSelectTouchHelper 仅在 SELECT_STATE_DRAG_FROM_NORMAL/SLIDE 状态下拦截 ACTION_MOVE
/// // - 关键顺序：activeSlideSelect() 先于 ItemTouchHelper 添加（"need judge selection first"）
/// //
/// // 试点集成结论：不修改 txt_toc_rule_activity.dart，保留其 ReorderableListView 简化多选实现。
/// //
/// // 推广评估：在不需要 ReorderableListView 拖拽排序的 Activity（如纯列表浏览）中，
/// //   DragSelectListView 可用，但需先修复问题 3、4、5。在需要拖拽排序的 Activity
/// //   （txt_toc_rule/rss_source/replace_rule/dict_rule/bookshelf_manage）中无法集成。
/// //
/// // 修复建议（未来集成到非拖拽排序场景时）：
/// // - 问题 3：添加 controller 参数支持外部传入 ScrollController
/// // - 问题 4：遍历 RenderSliverList 子项累加高度，或要求使用方提供 itemExtent
/// // - 问题 5：使用 InkWell 替代子项 GestureDetector，或 Listener 仅监听 onPointerDown
/// // - 问题 1、2：需要自定义 RenderObject 实现 ItemTouchHelper 等效功能，
/// //   工作量大，可作为 P3 后期单独任务
/// // ============================================================================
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

/// 边缘类型枚举（对齐原项目 Line 767-777 EdgeType）
enum EdgeType {
  /// 激活后移出视图边界停止滚动（对应原项目 INSIDE）
  inside,

  /// 激活后移出视图边界继续滚动（对应原项目 INSIDE_EXTEND）
  insideExtend,
}

/// 拖拽选择回调接口（对齐原项目 Line 783-806 Callback）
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

/// 高级选择模式枚举（对齐原项目 Line 932-968 AdvanceCallback.Mode）
enum DragSelectMode {
  /// 选中第一项并应用相同状态到经过的项，回拖保持状态
  selectAndKeep,

  /// 选中第一项并应用相同状态到经过的项，回拖反选
  selectAndReverse,

  /// 选中第一项并应用相同状态到经过的项，回拖恢复原状态
  selectAndUndo,

  /// 切换第一项并应用相同状态到经过的项，回拖保持状态
  toggleAndKeep,

  /// 切换第一项并应用相同状态到经过的项，回拖反选
  toggleAndReverse,

  /// 切换第一项并应用相同状态到经过的项，回拖恢复原状态
  toggleAndUndo,
}

/// 高级回调接口（对齐原项目 Line 815-928 `AdvanceCallback<T>`）
///
/// 提供 6 种选择模式 [DragSelectMode]，原项目 6 个 Adapter 均使用
/// [DragSelectMode.toggleAndReverse] 模式。
///
/// 子类需实现 [currentSelectedId]、[getItemId]、[updateSelectState] 三个方法。
/// 本类自动管理 [DragSelectMode] 模式切换和原始选中集合记录。
abstract class AdvanceDragSelectCallback<T> extends DragSelectCallback {
  DragSelectMode _mode = DragSelectMode.selectAndReverse;
  final Set<T> _originalSelection = <T>{};
  bool _firstWasSelected = false;

  /// 创建高级回调，默认 [DragSelectMode.selectAndReverse]
  AdvanceDragSelectCallback([DragSelectMode? mode]) {
    _mode = mode ?? DragSelectMode.selectAndReverse;
  }

  /// 设置选择模式
  void setMode(DragSelectMode? mode) {
    if (mode != null) _mode = mode;
  }

  @override
  void onMultiSelectStart() {
    _originalSelection.clear();
    _originalSelection.addAll(currentSelectedId() ?? <T>{});
    _firstWasSelected = _originalSelection.contains(getItemId(0));
  }

  @override
  void onMultiSelectEnd() {
    _originalSelection.clear();
  }

  @override
  void onSelectChange(int index, bool isSelected) {
    switch (_mode) {
      case DragSelectMode.selectAndKeep:
        updateSelectState(index, true);
        break;
      case DragSelectMode.selectAndReverse:
        updateSelectState(index, isSelected);
        break;
      case DragSelectMode.selectAndUndo:
        if (isSelected) {
          updateSelectState(index, true);
        } else {
          updateSelectState(index, _originalSelection.contains(getItemId(index)));
        }
        break;
      case DragSelectMode.toggleAndKeep:
        updateSelectState(index, !_firstWasSelected);
        break;
      case DragSelectMode.toggleAndReverse:
        if (isSelected) {
          updateSelectState(index, !_firstWasSelected);
        } else {
          updateSelectState(index, _firstWasSelected);
        }
        break;
      case DragSelectMode.toggleAndUndo:
        if (isSelected) {
          updateSelectState(index, !_firstWasSelected);
        } else {
          updateSelectState(index, _originalSelection.contains(getItemId(index)));
        }
        break;
    }
  }

  /// 获取当前已选项的 ID 集合（对应原项目 currentSelectedId）
  Set<T>? currentSelectedId();

  /// 获取指定位置项的 ID（对应原项目 getItemId）
  T getItemId(int position);

  /// 更新指定位置的选中状态（对应原项目 updateSelectState）
  /// 返回是否更新成功
  bool updateSelectState(int position, bool isSelected);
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
    // 对齐原项目 setAllowDragInSlideState(false) 默认值
    this.allowDragInSlide = false,
    this.slideAreaLeft = 0,
    this.slideAreaRight = 0,
    this.hotspotHeightRatio = 0.2,
    this.hotspotHeight,
    this.hotspotOffset = 0,
    this.maxScrollVelocity = 10,
    // 对齐原项目 DEFAULT_EDGE_TYPE = EdgeType.INSIDE_EXTEND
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
  // 对齐原项目 mStart/mEnd/mLastRealStart/mLastRealEnd（Line 191-194）
  // 用于增量反选算法 notifySelectRangeChange
  static const int _noPosition = -1;
  int _start = _noPosition;
  int _end = _noPosition;
  int _lastRealStart = _noPosition;
  int _lastRealEnd = _noPosition;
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

  /// 激活拖拽选择（对齐原项目 Line 360-362 activeDragSelect + Line 561-571 selectFirstItem）
  void activeDragSelect(int position) {
    setState(() {
      _isSelecting = true;
      widget.callback.onMultiSelectStart();
      // 对齐原项目 selectFirstItem: 调用 onSelectChange(position, true)
      widget.callback.onSelectChange(position, true);
      // 记录起始位置（对应原项目 mStart/mEnd/mLastRealStart/mLastRealEnd）
      _start = position;
      _end = position;
      _lastRealStart = position;
      _lastRealEnd = position;
    });
  }

  /// 激活滑动选择（对齐原项目 Line 297-310）
  void activeSlideSelect() {
    setState(() {
      _isSelecting = true;
    });
  }

  /// 取消选择（对齐原项目 Line 367-375 inactiveSelect + Line 619-652 selectFinished）
  void inactiveSelect() {
    // 对齐原项目 selectFinished: 重置位置状态
    _start = _noPosition;
    _end = _noPosition;
    _lastRealStart = _noPosition;
    _lastRealEnd = _noPosition;
    _stopAutoScroll();
    setState(() {
      _isSelecting = false;
      widget.callback.onMultiSelectEnd();
    });
  }

  /// 更新选择范围（对齐原项目 Line 577-583 updateSelectedRange + Line 585-611 notifySelectRangeChange）
  ///
  /// 增量反选算法：只通知发生变化的范围，避免重复回调已选中项
  void _updateSelectionRange(int currentIndex) {
    // 对齐原项目 updateSelectedRange: position != NO_POSITION && mEnd != position
    if (_end == currentIndex) return;
    _end = currentIndex;
    _notifySelectRangeChange();
  }

  /// 通知选择范围变化（对齐原项目 Line 585-611 notifySelectRangeChange）
  ///
  /// 增量算法核心：
  /// - 首次选择：直接选中 [newStart, newEnd]
  /// - 后续更新：比较新旧范围，只通知差异部分（新增选中/取消选中）
  void _notifySelectRangeChange() {
    if (_start == _noPosition || _end == _noPosition) return;

    final newStart = _start < _end ? _start : _end;
    final newEnd = _start > _end ? _start : _end;

    if (_lastRealStart == _noPosition || _lastRealEnd == _noPosition) {
      // 首次选择（对应原项目 Line 591-596）
      _notifySelectChange(newStart, newEnd, true);
    } else {
      // 增量更新（对应原项目 Line 597-608）
      // 起始端变化
      if (newStart > _lastRealStart) {
        // 新起点比旧起点大，取消 [旧起点, 新起点-1] 的选中
        _notifySelectChange(_lastRealStart, newStart - 1, false);
      } else if (newStart < _lastRealStart) {
        // 新起点比旧起点小，选中 [新起点, 旧起点-1]
        _notifySelectChange(newStart, _lastRealStart - 1, true);
      }
      // 结束端变化
      if (newEnd > _lastRealEnd) {
        // 新终点比旧终点大，选中 [旧终点+1, 新终点]
        _notifySelectChange(_lastRealEnd + 1, newEnd, true);
      } else if (newEnd < _lastRealEnd) {
        // 新终点比旧终点小，取消 [新终点+1, 旧终点] 的选中
        _notifySelectChange(newEnd + 1, _lastRealEnd, false);
      }
    }
    _lastRealStart = newStart;
    _lastRealEnd = newEnd;
  }

  /// 通知范围内的选择变化（对齐原项目 Line 613-617 notifySelectChange）
  void _notifySelectChange(int start, int end, bool isSelected) {
    for (int i = start; i <= end; i++) {
      if (i < 0 || i >= widget.children.length) continue;
      if (widget.callback.isIndexSelectable(i)) {
        widget.callback.onSelectChange(i, isSelected);
      }
    }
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
