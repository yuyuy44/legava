/// 拖拽选择助手 - 对应原项目的 DragSelectTouchHelper.kt (1001行)
///
/// 功能：
/// - 支持拖拽多选
/// - 支持滑动多选
/// - 支持自动滚动
/// - 支持网格和列表布局
///
/// // ============================================================================
/// // 方案 A 已实施（2026-07-05）：DragSelectReorderableListView 完整对齐
/// // ============================================================================
/// // ✅ 方案 B（P3-P6 修复）：
/// //   - P3: 添加 controller 参数支持外部传入 ScrollController
/// //   - P4: _getIndexFromPosition 遍历 RenderSliverList 子项链表
/// //   - P5: 子项 GestureDetector 使用 HitTestBehavior.translucent
/// //   - P6: _findAllSliverLists 递归遍历所有 RenderSliverList
/// //
/// // ✅ 方案 A（DragSelectReorderableListView）：
/// //   - 使用 Listener 监听原始 PointerEvent（不参与手势竞技场）
/// //   - 使用 SliverReorderableList + ReorderableDelayedDragStartListener 提供排序
/// //   - 4 态状态机：normal/slide/dragFromNormal/dragFromSlide（对齐原项目 Line 67-72）
/// //   - 增量反选算法 notifySelectRangeChange（对齐原项目 Line 326-380）
/// //   - 自动滚动 + 滑动区域判断
/// //   - DragSelectConfig.mode 字段（对齐原项目 AdvanceCallback.Mode）
/// //   - DragSelectCallback.onMultiSelectChange 回调
/// //
/// // 协作机制（对齐原项目 Line 96-101 + Line 233-238）：
/// //   - 默认处于 SelectMode.slide（对应原项目 activeSlideSelect()）
/// //   - Listener 始终监听原始 PointerEvent（不阻止 ReorderableDelayedDragStartListener）
/// //   - 长按 item（延迟 500ms）→ ReorderableDelayedDragStartListener 触发排序
/// //   - 快速拖动（不等长按延迟）+ 在滑动区域内 + item 已选中 → 触发区间多选
/// //   - 这是 Flutter 平台下最接近原项目的实现（Flutter 无 OnItemTouchListener
/// //     协作机制，改用 Listener + ReorderableDragStartListener 共存方案）
/// //
/// // 试点集成：txt_toc_rule_activity.dart 已完成（2026-07-05）
/// // 后续推广：book_source/rss_source/bookshelf_manage/replace_rule/dict_rule
/// // ============================================================================
library;

import 'dart:async'; // Timer
import 'dart:ui' as ui show Image;

import 'package:flutter/gestures.dart'
    show
        DelayedMultiDragGestureRecognizer,
        Drag,
        DragEndDetails,
        DragUpdateDetails,
        ImmediateMultiDragGestureRecognizer,
        MultiDragGestureRecognizer,
        PointerDownEvent;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart'; // RenderSliverMultiBoxAdaptor
import 'package:super_sliver_list/super_sliver_list.dart';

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
/// 列表项拖拽排序手柄。
///
/// 统一使用公共列表的轻量排序手势，不再区分列表大小。
/// [delayed] 用于整行排序：长按照明后才启动；独立手柄用即时启动。
class ReorderDragHandle extends StatelessWidget {
  const ReorderDragHandle({
    super.key,
    required this.index,
    required this.child,
    this.enabled = true,
    this.delayed = false,
  });

  final int index;
  final Widget child;
  final bool enabled;
  final bool delayed;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: enabled
          ? (PointerDownEvent event) {
              context
                  .findAncestorStateOfType<DragSelectReorderableListViewState>()
                  ?.startLightweightReorder(
                    index,
                    event,
                    delayed: delayed,
                  );
            }
          : null,
      child: child,
    );
  }
}

abstract class DragSelectCallback {
  /// 是否允许多选
  bool isIndexSelectable(int index) => true;

  /// 选择状态改变回调
  void onSelectChange(int index, bool selected);

  /// 多选开始回调（对齐上游 onSelectStart(start)）
  ///
  /// [start] 为起拖位置，AdvanceCallback 据此判断 firstWasSelected。
  /// 可选参数保持既有简单实现的签名兼容。
  void onMultiSelectStart([int? start]) {}

  /// 多选范围变化回调（对应原项目 onMultiSelectChange）
  void onMultiSelectChange(int start, int end) {}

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
  void onMultiSelectStart([int? start]) {
    _originalSelection.clear();
    _originalSelection.addAll(currentSelectedId() ?? <T>{});
    // 对齐上游 onSelectStart(start)：判断「起拖项」而非硬编码第 0 项
    _firstWasSelected = _originalSelection.contains(getItemId(start ?? 0));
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
          updateSelectState(
            index,
            _originalSelection.contains(getItemId(index)),
          );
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
          updateSelectState(
            index,
            _originalSelection.contains(getItemId(index)),
          );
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

  /// 是否允许在滑动模式下从已选中项起拖（上游 setAllowDragInSlideState）
  ///
  /// 默认 false 对齐上游；书源/订阅源/书架页显式设 true 以保留既有手感。
  final bool allowDragInSlide;

  /// 滑动区域左侧位置
  final double slideAreaLeft;

  /// 滑动区域右侧位置
  final double slideAreaRight;

  /// 热点高度比例
  final double hotspotHeightRatio;

  /// 热点高度
  final double? hotspotHeight;

  /// 热点偏移（对齐上游 setHotspotOffset，热点区从边缘内缩此距离）
  final double hotspotOffset;

  /// 最大滚动速度
  final int maxScrollVelocity;

  /// 边缘类型（对齐上游 setEdgeType：inside 移出热点区即停，
  /// insideExtend 移出后继续按最大速度滚）
  final EdgeType edgeType;

  /// 拖拽选择模式（对齐原项目 AdvanceCallback.Mode）
  ///
  /// 默认 `DragSelectMode.toggleAndReverse`，对应原项目 6 个 Adapter 的默认配置。
  final DragSelectMode mode;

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
    // 对齐原项目 6 个 Adapter 的默认 Mode.ToggleAndReverse
    this.mode = DragSelectMode.toggleAndReverse,
  });
}

/// 拖拽选择列表视图（对齐原项目 Line 55-1001）
///
/// 使用 flutter_multi_select_items 实现多选功能
/// 支持长按激活、滑动选择、自动滚动等高级功能
///
/// **方案 B 状态**：P3-P6 已修复，组件可用于纯浏览场景。
/// P1（外层 GestureDetector 与 ReorderableListView 冲突）、P2（不支持 onReorder）
/// 待方案 A 修复（使用 Listener + SliverReorderableList + ReorderableDragStartListener.enabled）。
class DragSelectListView extends StatefulWidget {
  /// 子项列表
  final List<Widget> children;

  /// 回调接口
  final DragSelectCallback callback;

  /// 配置
  final DragSelectConfig config;

  /// 已选择的索引集合
  final Set<int> selectedIndices;

  /// 外部传入的 ScrollController（可选）
  ///
  /// 不传时内部创建。传入时由外部管理生命周期，用于与 PullToRefresh 等组件集成。
  /// 对应原项目 RecyclerView 外部传入 LayoutManager 的模式。
  final ScrollController? controller;

  const DragSelectListView({
    super.key,
    required this.children,
    required this.callback,
    required this.config,
    required this.selectedIndices,
    this.controller,
  });

  @override
  State<DragSelectListView> createState() => _DragSelectListViewState();
}

class _DragSelectListViewState extends State<DragSelectListView> {
  late ScrollController _controller;
  // 是否由本类持有 _controller（外部传入时为 false，不负责 dispose）
  bool _ownsController = false;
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
    _initController();
  }

  /// 初始化 ScrollController（外部传入则引用，否则内部创建）
  void _initController() {
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = ScrollController();
      _ownsController = true;
    }
  }

  @override
  void didUpdateWidget(covariant DragSelectListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 处理 controller 切换（外部动态传入或移除）
    if (widget.controller != oldWidget.controller) {
      if (_ownsController) {
        _controller.dispose();
      }
      _initController();
    }
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel(); // 取消自动滚动定时器
    // 仅释放本类创建的 controller，外部传入的由外部管理
    if (_ownsController) {
      _controller.dispose();
    }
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
  ///
  /// **P4+P6 修复**：遍历所有 RenderSliverList 的可见子项，使用 `localToGlobal`
  /// 判断触摸点是否在子项 Rect 内。支持可变高度列表和多个 SliverList 场景，
  /// 替代原"假设所有项高度相同（取 firstChild.height）+ 只找第一个 SliverList"的实现。
  int? _getIndexFromPosition(Offset globalPosition) {
    final scrollableRenderObject = context.findRenderObject();
    if (scrollableRenderObject == null) return null;

    // 查找所有 RenderSliverList（P6 修复：遍历所有，非只找第一个）
    final sliverLists = <RenderSliverList>[];
    _findAllSliverLists(scrollableRenderObject, sliverLists);

    for (final sliverList in sliverLists) {
      // 遍历可见子项（RenderSliverList.firstChild -> childAfter 链表）
      RenderBox? child = sliverList.firstChild;
      while (child != null) {
        // 跳过已 detach 的 child：长按拖拽期间列表重建会让 renderObject
        // 变 null，localToGlobal 会抛 Null check operator used on a null value。
        if (!child.hasSize || !child.attached) {
          child = sliverList.childAfter(child);
          continue;
        }
        // 获取子项在屏幕上的实际位置（包含滚动偏移的影响）
        final childTopLeft = child.localToGlobal(Offset.zero);
        final childRect = Rect.fromLTWH(
          childTopLeft.dx,
          childTopLeft.dy,
          child.size.width,
          child.size.height,
        );

        if (childRect.contains(globalPosition)) {
          // 从 parentData 获取索引（SliverMultiBoxAdaptorParentData 由
          // SliverList/ListView/GridView 的 RenderSliverList 共用）
          final parentData = child.parentData;
          if (parentData is SliverMultiBoxAdaptorParentData) {
            final index = parentData.index;
            if (index != null && index >= 0 && index < widget.children.length) {
              return index;
            }
          }
        }
        child = sliverList.childAfter(child);
      }
    }

    return null;
  }

  /// 递归查找所有 RenderSliverList（P6 修复：替代 _SliverListFinder 只找第一个的问题）
  ///
  /// CustomScrollView 多 SliverList 场景下，触摸点可能命中其中任意一个，
  /// 需遍历所有 SliverList 才能正确定位。
  void _findAllSliverLists(RenderObject parent, List<RenderSliverMultiBoxAdaptor> result) {
    if (parent is RenderSliverMultiBoxAdaptor) {
      result.add(parent);
      return;
    }
    parent.visitChildren((child) {
      _findAllSliverLists(child, result);
    });
  }

  /// 处理自动滚动（对应原项目 Line 452-550）
  void _handleAutoScroll(Offset globalPosition) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final localPosition = renderBox.globalToLocal(globalPosition);
    final viewportHeight = renderBox.size.height;

    // 计算热点区域高度（对齐上游 setHotspotHeight/Offset）
    final hotspotHeight =
        widget.config.hotspotHeight ??
        viewportHeight * widget.config.hotspotHeightRatio;
    final offset = widget.config.hotspotOffset;
    final topEnd = offset + hotspotHeight;
    final bottomStart = viewportHeight - offset - hotspotHeight;

    final outsideTop = localPosition.dy < offset;
    final outsideBottom = localPosition.dy > viewportHeight - offset;
    if (widget.config.edgeType == EdgeType.inside &&
        (outsideTop || outsideBottom)) {
      _stopAutoScroll();
      return;
    }

    // 顶部热点区域
    if (localPosition.dy < topEnd) {
      _startAutoScroll(-widget.config.maxScrollVelocity.toDouble());
    }
    // 底部热点区域
    else if (localPosition.dy > bottomStart) {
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
      widget.callback.onMultiSelectStart(position);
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
          // P5 修复：使用 translucent 让事件穿透到子项
          // 当子项有 onTap/onLongPress 时由子项处理（InkWell 等会在手势竞技场胜出），
          // 否则由本 GestureDetector 处理（触发选择切换/激活拖拽）
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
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

// ============================================================================
// 方案 A 实现：DragSelectReorderableListView
// ============================================================================
// 对齐原项目 RecyclerView + DragSelectTouchHelper + ItemTouchHelper 三组件协作：
//   1. SliverReorderableList（对应 RecyclerView + ItemTouchHelper 排序）
//   2. Listener（对应 DragSelectTouchHelper 拖拽多选）
//   3. 外部 State（对应 DragSelectTouchHelper.mSelectState 状态机）
//
// 协作机制（对齐原项目 Line 96-101 + Line 233-238）：
//   - 默认处于 SelectMode.slide（对应原项目 activeSlideSelect()）
//   - Listener 始终监听原始 PointerEvent（不参与手势竞技场，不阻止
//     ReorderableDelayedDragStartListener）
//   - 长按 item（延迟 500ms）→ ReorderableDelayedDragStartListener 触发排序
//   - 快速拖动（不等长按延迟）+ 在滑动区域内 + item 已选中 → 触发区间多选
//   - 这是 Flutter 平台下最接近原项目的实现（Flutter 无 OnItemTouchListener
//     协作机制，改用 Listener + ReorderableDragStartListener 共存方案）
// ============================================================================

/// 拖拽选择 + 可排序列表视图（方案 A 实现）
///
/// 同时支持拖拽多选和拖拽排序，对应原项目 RecyclerView + DragSelectTouchHelper
/// + ItemTouchHelper 三组件协作。
///
/// **使用方式**：
/// ```dart
/// DragSelectReorderableListView(
///   itemCount: items.length,
///   itemBuilder: (context, index) => YourItemWidget(...),
///   onReorder: (oldIndex, newIndex) => ...,
///   callback: dragSelectCallback,
///   selectedIndices: selectedSet,
///   slideSelect: true,  // 页面打开即处于 SLIDE 选择模式（对齐原项目）
/// )
/// ```
class DragSelectReorderableListView extends StatefulWidget {
  /// 子项总数
  final int itemCount;

  /// 子项构造器（对应 ReorderableListView.builder 的 itemBuilder）
  final IndexedWidgetBuilder itemBuilder;

  /// 排序回调：拖动中调用，只做内存换位，保持跟手。
  final ReorderCallback onReorder;

  /// 排序落库回调：松手后调用一次，对应原项目 onClearView。
  final VoidCallback? onReorderCommit;

  /// 拖拽选择回调
  final DragSelectCallback callback;

  /// 拖拽选择配置
  final DragSelectConfig config;

  /// 已选择的索引集合
  final Set<int> selectedIndices;

  /// 外部传入的 ScrollController（可选）
  final ScrollController? controller;

  /// 是否启用滑动选择模式（对应原项目 activeSlideSelect()）
  ///
  /// 默认 true，对齐原项目 TxtTocRuleActivity Line 97。
  /// 启用后，在已选中项的滑动区域内拖动会触发区间多选。
  final bool slideSelect;

  /// 是否启用拖拽排序（对应原项目 ItemTouchCallback.isCanDrag）
  ///
  /// 默认 true。设为 false 时，长按 item 不会触发拖拽排序，
  /// 仅保留拖拽多选能力。对齐原项目 `itemTouchCallback.isCanDrag` 字段：
  /// 仅在 `sort == Default` 且 `!groupSourcesByDomain` 时为 true。
  final bool reorderEnabled;

  /// 子项 Key 提取器（可选，用于 ReorderableListView 的 key）
  final Key Function(int index)? keyBuilder;

  /// 是否使用外部拖拽手柄（对应原项目 ItemTouchHelper 仅在 dragHandle 区域响应）
  ///
  /// 默认 false（向后兼容）：
  /// - false: 用 ReorderableDelayedDragStartListener 包裹整个 item（长按任意位置触发排序）
  ///   此模式会拦截 onLongPress，导致无法通过长按进入多选模式
  /// - true: 不包裹 ReorderableDelayedDragStartListener，由 item 自行在 dragHandle 区域
  ///   嵌入 ReorderableDelayedDragStartListener。这样长按 item 主体可进入多选模式，
  ///   长按 dragHandle 区域触发拖拽排序，对齐原项目的区域分离设计
  final bool useExternalDragHandle;

  const DragSelectReorderableListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.onReorder,
    required this.callback,
    required this.selectedIndices,
    this.config = const DragSelectConfig(),
    this.controller,
    this.slideSelect = true,
    this.reorderEnabled = true,
    this.onReorderCommit,
    this.keyBuilder,
    this.useExternalDragHandle = false,
  });

  @override
  State<DragSelectReorderableListView> createState() =>
      DragSelectReorderableListViewState();
}

/// 公开 State，供列表项在长按进入多选时调用 [activateDragSelect]，
/// 让手指不离开屏幕即可继续拖动批量选择（对齐上游长按即进入拖拽态）。
class DragSelectReorderableListViewState
    extends State<DragSelectReorderableListView> {
  late ScrollController _controller;
  bool _ownsController = false;

  // 对齐原项目 mSelectState（Line 67-72）
  // normal: 正常模式，长按触发排序
  // slide: 滑动选择模式（页面打开默认），在已选中项上拖动触发区间多选
  // dragFromNormal: 从 normal 拖拽选择（长按未选中项触发）
  // dragFromSlide: 从 slide 拖拽选择（在已选中项上拖动触发）
  _SelectMode _selectMode = _SelectMode.normal;

  // 对齐原项目 mStart/mEnd/mLastRealStart/mLastRealEnd（Line 191-194）
  // 后两者是增量反选算法 notifySelectRangeChange 的核心状态：
  // 保存上次归一化后的范围，拖拽回缩时才知道该取消哪些项。
  // 之前误以为只服务 autoChangeMode 而省略，导致方案 A（书源/订阅源）的
  // 范围回缩选择与上游不一致。
  static const int _noPosition = -1;
  int _start = _noPosition;
  int _end = _noPosition;
  int _lastRealStart = _noPosition;
  int _lastRealEnd = _noPosition;

  bool _isDragSelecting = false; // 是否正在拖拽多选
  int? _reorderIndex; // 轻量排序当前项索引（大列表 SuperSliverList 路径）
  int? _reorderTargetIndex; // 拖拽悬停的目标索引，用于高亮反馈
  bool _reorderCommitted = false;
  OverlayEntry? _reorderOverlay;
  ui.Image? _reorderImage;
  Offset _reorderOverlayOffset = Offset.zero;
  Offset _reorderGrabOffset = Offset.zero;
  Size _reorderOverlaySize = Size.zero;
  Timer? _autoScrollTimer;
  double _scrollVelocity = 0.0;

  // 缓存 RenderSliverList 引用，避免 onPointerMove 每次都递归遍历 render tree
  // 在 _activeDragSelect 时缓存，在 _inactiveSelect 时清空
  List<RenderSliverMultiBoxAdaptor>? _cachedSliverLists;

  // 拖拽多选潜在起始状态（对应原项目按下时记录，移动时激活）
  // 避免在 onPointerDown 立即激活 _activeDragSelect，
  // 否则会与 ReorderableDelayedDragStartListener 的 500ms 长按延迟冲突：
  //   - 用户按下即激活拖拽多选 → 500ms 后长按也触发排序 → 两者同时运行 → 卡死
  // 正确行为（对齐原项目）：
  //   - 用户按下：仅记录潜在起始位置，不激活
  //   - 用户移动超过阈值：激活拖拽多选（手势竞技场随后拒绝长按）
  //   - 用户保持不动 500ms：长按触发排序（Listener 不激活拖拽多选）
  bool _isPotentialDragSelect = false; // 是否处于潜在拖拽多选状态
  Offset? _potentialDragStartPosition; // 潜在起始的全局位置

  @override
  void initState() {
    super.initState();
    _initController();
    if (widget.slideSelect) {
      _selectMode = _SelectMode.slide;
    }
  }

  void _initController() {
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = ScrollController();
      _ownsController = true;
    }
  }

  @override
  void didUpdateWidget(covariant DragSelectReorderableListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      if (_ownsController) {
        _controller.dispose();
      }
      _initController();
    }
    if (widget.slideSelect != oldWidget.slideSelect) {
      _selectMode = widget.slideSelect ? _SelectMode.slide : _SelectMode.normal;
    }
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _reorderOverlay?.remove();
    _reorderOverlay = null;
    _reorderImage?.dispose();
    _reorderImage = null;
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  /// 大列表轻量排序入口。
  ///
  /// 复用 ImmediateMultiDragGestureRecognizer，只负责把指针位置映射到
  /// 列表索引并回调 [DragSelectReorderableListView.onReorder]；
  /// 不创建 SliverReorderableList 的排序 overlay/kept-alive 列表。
  void startLightweightReorder(
    int index,
    PointerDownEvent event, {
    bool delayed = false,
  }) {
    if (!widget.reorderEnabled ||
        index < 0 ||
        index >= widget.itemCount ||
        _reorderIndex != null) {
      return;
    }
    _reorderIndex = index;
    _reorderTargetIndex = index;
    _reorderCommitted = false;
    _createReorderOverlay(index, event.position);
    if (mounted) setState(() {});

    final MultiDragGestureRecognizer recognizer = delayed
        ? DelayedMultiDragGestureRecognizer(debugOwner: this)
        : ImmediateMultiDragGestureRecognizer(debugOwner: this);
    recognizer
      ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
      ..onStart = (_) => _LightweightReorderDrag(this);
    recognizer.addPointer(event);
  }

  /// 截取当前行生成跟随指针的拖拽浮层（对齐原生 ItemTouchHelper 的 drag shadow）。
  void _createReorderOverlay(int index, Offset pointerPosition) {
    final boundary = _findChildBoundaryForIndex(index);
    if (boundary == null || !boundary.hasSize || !mounted) return;
    final topLeft = boundary.localToGlobal(Offset.zero);
    // 即使截图失败，也必须用当前行位置初始化拖动上边界，
    // 否则位置判定会沿用上一次拖拽的 grabOffset。
    _reorderGrabOffset = pointerPosition - topLeft;
    _reorderOverlayOffset = topLeft;
    try {
      final image = boundary.toImageSync(
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
      _reorderImage = image;
      _reorderOverlaySize = boundary.size;
      _reorderOverlay = OverlayEntry(
        builder: (_) => Positioned(
          left: _reorderOverlayOffset.dx,
          top: _reorderOverlayOffset.dy,
          child: IgnorePointer(
            child: Material(
              color: Colors.transparent,
              elevation: 8,
              shadowColor: Colors.black54,
              child: RawImage(
                image: image,
                width: _reorderOverlaySize.width,
                height: _reorderOverlaySize.height,
              ),
            ),
          ),
        ),
      );
      Overlay.of(context).insert(_reorderOverlay!);
    } catch (_) {
      // 截图失败时退化为原位置高亮，不影响排序本身。
      _reorderImage?.dispose();
      _reorderImage = null;
      _reorderOverlay?.remove();
      _reorderOverlay = null;
    }
  }

  RenderRepaintBoundary? _findChildBoundaryForIndex(int index) {
    final root = context.findRenderObject();
    if (root == null) return null;
    final lists = <RenderSliverMultiBoxAdaptor>[];
    _findAllSliverLists(root, lists);
    for (final sliverList in lists) {
      RenderBox? child = sliverList.firstChild;
      while (child != null) {
        final parentData = child.parentData;
        if (parentData is SliverMultiBoxAdaptorParentData &&
            parentData.index == index) {
          RenderObject? candidate = child;
          while (candidate != null) {
            if (candidate is RenderRepaintBoundary) return candidate;
            if (candidate is RenderProxyBox) {
              candidate = candidate.child;
            } else {
              return null;
            }
          }
        }
        child = sliverList.childAfter(child);
      }
    }
    return null;
  }

  void _moveReorderOverlay(Offset globalPosition) {
    if (_reorderOverlay == null) return;
    _reorderOverlayOffset = globalPosition - _reorderGrabOffset;
    _reorderOverlay!.markNeedsBuild();
  }

  /// 收集当前可见列表项的全局矩形，按 index 索引。
  Map<int, Rect> _visibleReorderRects() {
    final result = <int, Rect>{};
    final root = context.findRenderObject();
    if (root == null) return result;
    final lists = <RenderSliverMultiBoxAdaptor>[];
    _findAllSliverLists(root, lists);
    for (final sliverList in lists) {
      RenderBox? child = sliverList.firstChild;
      while (child != null) {
        if (child.hasSize && child.attached) {
          final parentData = child.parentData;
          if (parentData is SliverMultiBoxAdaptorParentData) {
            final index = parentData.index;
            if (index != null && index >= 0 && index < widget.itemCount) {
              final topLeft = child.localToGlobal(Offset.zero);
              result[index] = Rect.fromLTWH(
                topLeft.dx,
                topLeft.dy,
                child.size.width,
                child.size.height,
              );
            }
          }
        }
        child = sliverList.childAfter(child);
      }
    }
    return result;
  }

  /// 按 Flutter SliverReorderableList 原生规则计算插入位置。
  ///
  /// 与 `RenderSliverReorderableList._dragUpdateItems` 一致：
  /// - 浮层起点进入目标行前半段 → 插到该行之前；
  /// - 浮层终点进入目标行后半段 → 插到该行之后；
  /// - 已在目标行下方/上方时继续修正方向。
  int? _nativeReorderInsertionIndex(double proxyStart, double proxyEnd) {
    final current = _reorderIndex;
    if (current == null) return null;
    final rects = _visibleReorderRects();
    if (rects.isEmpty) return null;

    var newIndex = current;
    final indexes = rects.keys.toList()..sort();
    for (final index in indexes) {
      final rect = rects[index]!;
      final itemStart = rect.top;
      final itemEnd = rect.bottom;
      final itemMiddle = itemStart + rect.height / 2;

      if (index == current) {
        // 与原生一致：原拖动项只在浮层终点落回自身后半段时保持原位。
        if (itemMiddle <= proxyEnd && proxyEnd <= itemEnd) {
          newIndex = current;
        }
        continue;
      }
      if (itemStart <= proxyStart && proxyStart <= itemMiddle) {
        newIndex = index;
        break;
      }
      if (itemMiddle <= proxyEnd && proxyEnd <= itemEnd) {
        newIndex = index + 1;
        break;
      }
      if (itemEnd < proxyStart && newIndex < index + 1) {
        newIndex = index + 1;
      } else if (proxyEnd < itemStart && newIndex > index) {
        newIndex = index;
      }
    }
    return newIndex;
  }

  void _updateLightweightReorder(Offset globalPosition) {
    final current = _reorderIndex;
    if (current == null) return;
    _moveReorderOverlay(globalPosition);

    final proxyStart = globalPosition.dy - _reorderGrabOffset.dy;
    final itemHeight = _reorderOverlaySize.height > 0
        ? _reorderOverlaySize.height
        : (_visibleReorderRects()[current]?.height ?? 0);
    final proxyEnd = proxyStart + itemHeight;
    final insertion = _nativeReorderInsertionIndex(proxyStart, proxyEnd);
    if (insertion != null) {
      // 与 Flutter onReorderItem 一致：目标在移除项之后时索引减一。
      final adjusted = insertion > current ? insertion - 1 : insertion;
      final clamped = adjusted.clamp(0, widget.itemCount - 1);
      if (clamped != current) {
        widget.onReorder(current, clamped);
        _reorderCommitted = true;
        _reorderIndex = clamped;
        _reorderTargetIndex = clamped;
        if (mounted) setState(() {});
      }
    }
    _handleAutoScroll(globalPosition);
  }

  void _finishLightweightReorder() {
    _reorderIndex = null;
    _reorderTargetIndex = null;
    _stopAutoScroll();
    _reorderOverlay?.remove();
    _reorderOverlay = null;
    _reorderImage?.dispose();
    _reorderImage = null;
    if (_reorderCommitted) {
      _reorderCommitted = false;
      widget.onReorderCommit?.call();
    }
    if (mounted) setState(() {});
  }

  /// 长按进入多选时由列表项调用：立即激活拖拽选择态，
  /// 使用户不松手继续拖动即可批量多选。
  ///
  /// 对齐上游 activeSelect()：长按选中第一项的同时切到 DRAG_FROM_* 态；
  /// 本端之前只选中第一项、不激活拖拽态，必须松手后重新按下才能拖。
  void activateDragSelect(int position) {
    if (!mounted) return;
    _activeDragSelect(position);
  }

  /// 激活拖拽选择（对应原项目 Line 254-263 activeDragSelect）
  void _activeDragSelect(int position) {
    if (_selectMode == _SelectMode.dragFromNormal ||
        _selectMode == _SelectMode.dragFromSlide) {
      return;
    }
    _start = position;
    _end = position;
    _isDragSelecting = true;
    if (_selectMode == _SelectMode.normal) {
      _selectMode = _SelectMode.dragFromNormal;
    } else {
      _selectMode = _SelectMode.dragFromSlide;
    }
    // 对齐上游 activeSelect()：回调 onSelectStart(position)，
    // AdvanceCallback 借此记录 mFirstWasSelected（toggle 语义依赖它）。
    widget.callback.onMultiSelectStart(position);
    _lastRealStart = position;
    _lastRealEnd = position;
    _selectFirstItem(position);
  }

  /// 选中起始项（对应原项目 DragSelectTouchHelper.selectFirstItem）
  ///
  /// 上游固定 `onSelectChange(position, true)`——起始项永远是「设为选中」。
  /// toggle 语义只作用于后续范围项（由 AdvanceCallback 依据 firstWasSelected
  /// 决定），不包含起始项。之前这里按 mode 传 `!isSelected`，导致从已选中项
  /// 起拖时第一项被取消选中、其余项却正常选中的不一致。
  void _selectFirstItem(int position) {
    if (widget.callback.isIndexSelectable(position)) {
      widget.callback.onSelectChange(position, true);
    }
  }

  /// 更新选择范围（对应原项目 updateSelectedRange）
  void _updateSelectionRange(int endIndex) {
    if (_start == _noPosition) return;
    if (_end == endIndex) return;
    _end = endIndex;
    widget.callback.onMultiSelectChange(_start, endIndex);
    _notifySelectRangeChange();
  }

  /// 增量反选算法（对齐原项目 notifySelectRangeChange Line 585-611）
  ///
  /// select 类模式：范围内全部设为选中；
  /// toggle 类模式：用 _lastRealStart/_lastRealEnd 保存的上次归一化范围，
  /// 只通知差异部分（新增选中 / 回缩取消选中）。
  void _notifySelectRangeChange() {
    if (_start == _noPosition || _end == _noPosition) return;

    final newStart = _start < _end ? _start : _end;
    final newEnd = _start > _end ? _start : _end;

    final isSelectMode =
        widget.config.mode == DragSelectMode.selectAndKeep ||
        widget.config.mode == DragSelectMode.selectAndReverse ||
        widget.config.mode == DragSelectMode.selectAndUndo;
    if (isSelectMode) {
      // 对齐上游：相邻两项（newEnd-newStart==1）时只选起点，避免抖动误选。
      // 本端所有页面都用简单 DragSelectCallback（设置语义），起始项已在
      // selectFirstItem 选中，这里重复设 true 幂等。
      if (newEnd - newStart == 1) {
        _notifySelectChangeInRange(newStart, newStart, true);
      } else {
        _notifySelectChangeInRange(newStart, newEnd, true);
      }
    } else if (_lastRealStart == _noPosition || _lastRealEnd == _noPosition) {
      // 首次范围更新
      if (newEnd - newStart == 1) {
        _notifySelectChangeInRange(newStart, newStart, true);
      } else {
        _notifySelectChangeInRange(newStart, newEnd, true);
      }
    } else {
      // 增量更新：起始端变化
      if (newStart > _lastRealStart) {
        _notifySelectChangeInRange(_lastRealStart, newStart - 1, false);
      } else if (newStart < _lastRealStart) {
        _notifySelectChangeInRange(newStart, _lastRealStart - 1, true);
      }
      // 增量更新：结束端变化
      if (newEnd > _lastRealEnd) {
        _notifySelectChangeInRange(_lastRealEnd + 1, newEnd, true);
      } else if (newEnd < _lastRealEnd) {
        _notifySelectChangeInRange(newEnd + 1, _lastRealEnd, false);
      }
    }
    _lastRealStart = newStart;
    _lastRealEnd = newEnd;
  }

  /// 通知范围内每一项的选择变化（对齐原项目 notifySelectChange）
  void _notifySelectChangeInRange(int start, int end, bool selected) {
    for (int i = start; i <= end; i++) {
      if (widget.callback.isIndexSelectable(i)) {
        widget.callback.onSelectChange(i, selected);
      }
    }
  }

  /// 结束拖拽选择（对应原项目 Line 265-272 inactiveSelect）
  void _inactiveSelect() {
    if (!_isDragSelecting) return;
    _isDragSelecting = false;
    _start = _noPosition;
    _end = _noPosition;
    _lastRealStart = _noPosition;
    _lastRealEnd = _noPosition;
    if (_selectMode == _SelectMode.dragFromNormal) {
      // 对齐上游 selectFinished：autoChangeMode 开启时拖拽结束自动回 slide 态
      _selectMode = widget.config.autoChangeMode
          ? _SelectMode.slide
          : _SelectMode.normal;
    } else if (_selectMode == _SelectMode.dragFromSlide) {
      _selectMode = _SelectMode.slide;
    }
    _stopAutoScroll();
    // 清空 RenderSliverList 缓存，避免持有已失效的 render tree 引用
    _cachedSliverLists = null;
    widget.callback.onMultiSelectEnd();
  }

  /// 根据位置计算索引（复用方案 B 的实现）
  int? _getIndexFromPosition(Offset globalPosition) {
    final sliverLists = _cachedSliverLists;
    if (sliverLists == null || sliverLists.isEmpty) {
      final scrollableRenderObject = context.findRenderObject();
      if (scrollableRenderObject == null) return null;

      final lists = <RenderSliverMultiBoxAdaptor>[];
      _findAllSliverLists(scrollableRenderObject, lists);
      if (lists.isEmpty) return null;

      // 缓存引用，后续 onPointerMove 直接复用，避免递归遍历 render tree
      _cachedSliverLists = lists;
      return _findIndexInSliverLists(lists, globalPosition);
    }
    return _findIndexInSliverLists(sliverLists, globalPosition);
  }

  /// 在 sliverLists 中查找包含 globalPosition 的 item index
  int? _findIndexInSliverLists(
    List<RenderSliverMultiBoxAdaptor> sliverLists,
    Offset globalPosition,
  ) {
    for (final sliverList in sliverLists) {
      RenderBox? child = sliverList.firstChild;
      while (child != null) {
        // 长按拖拽期间列表可能重建，child 已被 detach；此时 localToGlobal
        // 会命中 Null check operator used on a null value（renderObject 为 null）。
        if (!child.hasSize || !child.attached) {
          child = sliverList.childAfter(child);
          continue;
        }
        final childTopLeft = child.localToGlobal(Offset.zero);
        final childRect = Rect.fromLTWH(
          childTopLeft.dx,
          childTopLeft.dy,
          child.size.width,
          child.size.height,
        );
        if (childRect.contains(globalPosition)) {
          final parentData = child.parentData;
          if (parentData is SliverMultiBoxAdaptorParentData) {
            final index = parentData.index;
            if (index != null && index >= 0 && index < widget.itemCount) {
              return index;
            }
          }
        }
        child = sliverList.childAfter(child);
      }
    }
    return null;
  }

  void _findAllSliverLists(RenderObject parent, List<RenderSliverMultiBoxAdaptor> result) {
    if (parent is RenderSliverMultiBoxAdaptor) {
      result.add(parent);
      return;
    }
    parent.visitChildren((child) {
      _findAllSliverLists(child, result);
    });
  }

  /// 判断触摸点是否在滑动区域内（对应原项目 setSlideArea + isInSlideArea）
  bool _isInSlideArea(Offset globalPosition) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return false;
    final localPosition = renderBox.globalToLocal(globalPosition);
    final width = renderBox.size.width;
    // 对齐原项目 setSlideArea(16, 50)：滑动区域左侧 16dp 到右侧 50%
    final slideAreaLeft = widget.config.slideAreaLeft;
    final slideAreaRight = widget.config.slideAreaRight;
    // 如果 slideAreaRight > 0，使用绝对像素；否则按比例 0.5
    final startX = slideAreaLeft > 0 ? slideAreaLeft : 0;
    final endX = slideAreaRight > 0
        ? slideAreaRight
        : width * 0.5; // 默认前 50% 为滑动区域
    return localPosition.dx >= startX && localPosition.dx <= endX;
  }

  /// 自动滚动（复用方案 B 的实现）
  ///
  /// 使用 jumpTo 而非 animateTo，避免 Timer.periodic(16ms) + animateTo(16ms)
  /// 造成动画帧回调积压导致 UI 卡死
  void _handleAutoScroll(Offset globalPosition) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !_controller.hasClients) return;

    final localPosition = renderBox.globalToLocal(globalPosition);
    final height = renderBox.size.height;
    // 对齐上游 setHotspotHeight/Offset/Ratio：热点高度优先用显式值，
    // 否则按视口比例；offset 让热点从边缘内缩。
    final hotspotHeight =
        widget.config.hotspotHeight ??
        height * widget.config.hotspotHeightRatio;
    final offset = widget.config.hotspotOffset;
    final topEnd = offset + hotspotHeight;
    final bottomStart = height - offset - hotspotHeight;

    // edgeType=inside 时移出热点区即停止；insideExtend 时继续按最大速度滚
    final outsideTop = localPosition.dy < offset;
    final outsideBottom = localPosition.dy > height - offset;
    if (widget.config.edgeType == EdgeType.inside &&
        (outsideTop || outsideBottom)) {
      _stopAutoScroll();
      return;
    }

    if (localPosition.dy < topEnd) {
      final depth = (topEnd - localPosition.dy) / hotspotHeight;
      _scrollVelocity =
          -(widget.config.edgeType == EdgeType.insideExtend && outsideTop
              ? 1.0
              : depth.clamp(0.0, 1.0));
      _startAutoScroll();
    } else if (localPosition.dy > bottomStart) {
      final depth = (localPosition.dy - bottomStart) / hotspotHeight;
      _scrollVelocity =
          widget.config.edgeType == EdgeType.insideExtend && outsideBottom
          ? 1.0
          : depth.clamp(0.0, 1.0);
      _startAutoScroll();
    } else {
      _stopAutoScroll();
    }
  }

  void _startAutoScroll() {
    if (_autoScrollTimer != null && _autoScrollTimer!.isActive) return;
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!_controller.hasClients || _scrollVelocity == 0.0) return;
      // 使用 jumpTo 而非 animateTo，避免动画帧回调积压
      // 对应原项目 scrollBy + invalidate 的同步滚动行为
      final offset = _controller.offset + _scrollVelocity * 15;
      _controller.jumpTo(
        offset.clamp(0.0, _controller.position.maxScrollExtent),
      );
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    // Listener 监听原始 PointerEvent，不参与手势竞技场
    // ReorderableDelayedDragStartListener 仍可正常工作（长按触发排序）
    return Listener(
      onPointerDown: (event) {
        // 正在轻量排序时不进入多选潜在态，避免两个手势互相抢指针。
        if (_reorderIndex != null) return;
        // 优化：无选中项时跳过所有处理（避免 _getIndexFromPosition 的 render tree 遍历）
        // 对应原项目 DragSelectTouchHelper 在无选中项时不拦截事件
        if (widget.selectedIndices.isEmpty) return;
        // 仅在 slide/normal 模式下记录潜在拖拽多选起始
        if (_selectMode == _SelectMode.normal ||
            _selectMode == _SelectMode.slide) {
          // 先检查滑动区域（O(1)），再调用 _getIndexFromPosition（O(N) render tree 遍历）
          if (!_isInSlideArea(event.position)) return;
          final index = _getIndexFromPosition(event.position);
          if (index != null && widget.callback.isIndexSelectable(index)) {
            final isSelected = widget.selectedIndices.contains(index);
            if (_selectMode == _SelectMode.slide &&
                isSelected &&
                widget.config.allowDragInSlide) {
              // 在已选中项的滑动区域内按下 → 记录潜在拖拽多选起始
              // 对齐上游 setAllowDragInSlideState：默认 false 时
              // slide 态不从已选中项起拖，需页面显式开启。
              // 不立即激活 _activeDragSelect，避免与 ReorderableDelayedDragStartListener
              // 的 500ms 长按延迟冲突（按下即激活会导致排序与多选同时运行 → 卡死）
              // 改为在 onPointerMove 中超过移动阈值时才激活
              _isPotentialDragSelect = true;
              _potentialDragStartPosition = event.position;
            }
          }
        }
      },
      onPointerMove: (event) {
        // 轻量排序由 ReorderDragHandle 的 recognizer 处理，这里避免误入多选。
        if (_reorderIndex != null) return;
        // 已在拖拽多选中：更新选择范围 + 自动滚动
        if (_isDragSelecting) {
          final index = _getIndexFromPosition(event.position);
          if (index != null) {
            _updateSelectionRange(index);
          }
          _handleAutoScroll(event.position);
          return;
        }

        // 潜在拖拽多选：检查移动距离是否超过阈值
        if (_isPotentialDragSelect && _potentialDragStartPosition != null) {
          final distance =
              (event.position - _potentialDragStartPosition!).distance;
          // 移动阈值 8px（对齐原项目 touchSlop）
          // 超过阈值时激活拖拽多选，此时手势竞技场会拒绝 ReorderableDelayedDragStartListener
          // 的长按识别，避免两者冲突
          if (distance > 8) {
            final index = _getIndexFromPosition(event.position);
            if (index != null) {
              _isPotentialDragSelect = false;
              _potentialDragStartPosition = null;
              _activeDragSelect(index);
            }
          }
        }
      },
      onPointerUp: (_) {
        _isPotentialDragSelect = false;
        _potentialDragStartPosition = null;
        _inactiveSelect();
      },
      onPointerCancel: (_) {
        _isPotentialDragSelect = false;
        _potentialDragStartPosition = null;
        _inactiveSelect();
      },
      child: CustomScrollView(
        controller: _controller,
        slivers: [
          // 所有列表统一使用 SuperSliverList：原生 SliverReorderableList
          // 在数千条目下拖动滚动条会退化；排序改由公共轻量手势完成。
          SuperSliverList.builder(
            itemCount: widget.itemCount,
            itemBuilder: (context, index) {
              var child = widget.itemBuilder(context, index);
              // 没有独立手柄时，整行长按启动排序（对齐原生整行拖拽）。
              if (widget.reorderEnabled && !widget.useExternalDragHandle) {
                child = ReorderDragHandle(
                  index: index,
                  delayed: true,
                  child: child,
                );
              }
              final key = widget.keyBuilder?.call(index) ?? ValueKey(index);
              final isDragged = _reorderIndex == index;
              final isTarget = !isDragged && _reorderTargetIndex == index;
              return KeyedSubtree(
                key: key,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  curve: Curves.easeOut,
                  margin: EdgeInsets.only(
                    top: isTarget ? 4 : 0,
                    bottom: isTarget ? 4 : 0,
                  ),
                  decoration: BoxDecoration(
                    color: isDragged
                        ? Theme.of(context).colorScheme.primaryContainer
                        : isTarget
                        ? Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.08)
                        : null,
                    borderRadius: BorderRadius.circular(isTarget ? 8 : 0),
                  ),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 120),
                    opacity: isDragged ? 0.65 : 1.0,
                    child: child,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _LightweightReorderDrag extends Drag {
  _LightweightReorderDrag(this._state);

  final DragSelectReorderableListViewState _state;

  @override
  void update(DragUpdateDetails details) {
    _state._updateLightweightReorder(details.globalPosition);
  }

  @override
  void end(DragEndDetails details) {
    _state._finishLightweightReorder();
  }

  @override
  void cancel() {
    _state._finishLightweightReorder();
  }
}

/// 选择模式（对应原项目 SelectState，DragSelectTouchHelper.kt Line 67-72）
enum _SelectMode {
  /// 正常模式：长按触发排序
  normal,

  /// 滑动选择模式：在已选中项上拖动触发区间多选
  slide,

  /// 从 normal 拖拽选择中
  dragFromNormal,

  /// 从 slide 拖拽选择中
  dragFromSlide,
}
