/// 拖拽选择与排序列表，对齐原项目 DragSelectTouchHelper + ItemTouchHelper 的协作。
///
/// - 列表统一使用 SuperSliverList，避免大列表快速滚动退化。
/// - 标题复选框常显，拖动已选行左侧区域触发区间多选。
/// - 整行长按启动轻量排序，浮层跟随指针并给出目标位高亮。
/// - 拖动中只改内存顺序，松手后统一落库。
library;

import 'dart:async'; // Timer
import 'dart:ui' as ui show Image;

import 'package:flutter/gestures.dart'
    show
        DelayedMultiDragGestureRecognizer,
        Drag,
        DragEndDetails,
        DragUpdateDetails,
        PointerDownEvent;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart'; // RenderSliverMultiBoxAdaptor
import 'package:super_sliver_list/super_sliver_list.dart'
    show SuperRangeMaintainingScrollPhysics, SuperSliverList;

/// SuperSliverList 配套滚动行为（包作者 example 的推荐做法）。
///
/// - iOS 的 CupertinoScrollbar overscroll 有已知 bug：拖动滚动条到底会
///   露出空白；强制 macOS 平台改用不回弹的 physics 绕开（Windows 无此问题）。
/// - SuperRangeMaintainingScrollPhysics 让 extent 被修正时滚动位置不跳动。
class _SuperListScrollBehavior extends ScrollBehavior {
  const _SuperListScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      SuperRangeMaintainingScrollPhysics(
        parent: super.getScrollPhysics(context),
      );

  @override
  TargetPlatform getPlatform(BuildContext context) {
    final platform = super.getPlatform(context);
    return platform == TargetPlatform.iOS ? TargetPlatform.macOS : platform;
  }
}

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
/// 整行排序手势：长按后才启动拖拽，与上游 ItemTouchHelper 一致。
class _RowReorderHandle extends StatelessWidget {
  const _RowReorderHandle({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (PointerDownEvent event) {
        context
            .findAncestorStateOfType<DragSelectReorderableListViewState>()
            ?.prepareLightweightReorder(index, event);
      },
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
class DragSelectConfig {
  /// 是否启用自动切换模式
  final bool autoChangeMode;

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

/// 简单拖拽选择列表视图。
///
/// 支持滑动选择与自动滚动；需要排序时使用 [DragSelectReorderableListView]。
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
  });

  @override
  State<DragSelectReorderableListView> createState() =>
      DragSelectReorderableListViewState();
}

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
  int? _reorderStartIndex;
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
  // 正确行为：按下仅记录起点；移动超过阈值进入区间多选；原地长按由排序手势处理。
  bool _isPotentialDragSelect = false; // 是否处于潜在拖拽多选状态
  int? _potentialDragStartIndex; // 按下时记录的起始索引
  Offset? _potentialDragStartPosition; // 潜在起始的全局位置
  bool _firstWasSelected = false; // ToggleAndReverse 起拖项原始状态
  bool _selectionTarget = true; // 本次拖拽要统一设置的目标状态
  Offset? _lastPointerPosition; // 自动滚动时重算选区/排序目标用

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
  /// 注册长按手势；只有真正开始拖拽时才进入排序态。
  ///
  /// 这样短按标题复选框、开关和按钮不会被拖拽手势抢走。
  void prepareLightweightReorder(int index, PointerDownEvent event) {
    if (!widget.reorderEnabled ||
        index < 0 ||
        index >= widget.itemCount ||
        _reorderIndex != null) {
      return;
    }
    final recognizer = DelayedMultiDragGestureRecognizer(debugOwner: this)
      ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
      ..onStart = (position) {
        beginLightweightReorder(index, position);
        return _LightweightReorderDrag(this);
      };
    recognizer.addPointer(event);
  }

  void beginLightweightReorder(int index, Offset pointerPosition) {
    if (!widget.reorderEnabled ||
        index < 0 ||
        index >= widget.itemCount ||
        _reorderIndex != null) {
      return;
    }
    _reorderIndex = index;
    _reorderStartIndex = index;
    _reorderTargetIndex = index;
    _reorderCommitted = false;
    _cachedSliverLists = null;
    _lastPointerPosition = pointerPosition;
    _createReorderOverlay(index, pointerPosition);
    if (mounted) setState(() {});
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
    _lastPointerPosition = globalPosition;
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
    _lastPointerPosition = null;
    _reorderTargetIndex = null;
    _stopAutoScroll();
    _reorderOverlay?.remove();
    _reorderOverlay = null;
    _reorderImage?.dispose();
    _reorderImage = null;
    if (_reorderCommitted && _reorderIndex != _reorderStartIndex) {
      widget.onReorderCommit?.call();
    }
    _reorderCommitted = false;
    _reorderStartIndex = null;
    if (mounted) setState(() {});
  }

  /// 激活拖拽选择（对应原项目 Line 254-263 activeDragSelect）
  void _activeDragSelect(int position) {
    _cachedSliverLists = null;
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
    _firstWasSelected = widget.selectedIndices.contains(position);
    final isToggleMode =
        widget.config.mode == DragSelectMode.toggleAndKeep ||
        widget.config.mode == DragSelectMode.toggleAndReverse ||
        widget.config.mode == DragSelectMode.toggleAndUndo;
    _selectionTarget = isToggleMode ? !_firstWasSelected : true;
    _lastRealStart = position;
    _lastRealEnd = position;
    _selectFirstItem(position);
  }

  /// 选中起始项（对应原项目 DragSelectTouchHelper.selectFirstItem）
  ///
  /// 上游 ToggleAndReverse：起拖项已选中时整段取消，未选中时整段选中。
  /// [_selectionTarget] 在 [_activeDragSelect] 中按起拖项原始状态计算。
  void _selectFirstItem(int position) {
    if (widget.callback.isIndexSelectable(position)) {
      widget.callback.onSelectChange(position, _selectionTarget);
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
      if (newEnd - newStart == 1) {
        _notifySelectChangeInRange(newStart, newStart, _selectionTarget);
      } else {
        _notifySelectChangeInRange(newStart, newEnd, _selectionTarget);
      }
    } else if (_lastRealStart == _noPosition || _lastRealEnd == _noPosition) {
      // 首次范围更新
      if (newEnd - newStart == 1) {
        _notifySelectChangeInRange(newStart, newStart, _selectionTarget);
      } else {
        _notifySelectChangeInRange(newStart, newEnd, _selectionTarget);
      }
    } else {
      // 增量更新：起始端变化
      if (newStart > _lastRealStart) {
        _notifySelectChangeInRange(
          _lastRealStart,
          newStart - 1,
          !_selectionTarget,
        );
      } else if (newStart < _lastRealStart) {
        _notifySelectChangeInRange(
          newStart,
          _lastRealStart - 1,
          _selectionTarget,
        );
      }
      // 增量更新：结束端变化
      if (newEnd > _lastRealEnd) {
        _notifySelectChangeInRange(_lastRealEnd + 1, newEnd, _selectionTarget);
      } else if (newEnd < _lastRealEnd) {
        _notifySelectChangeInRange(newEnd + 1, _lastRealEnd, !_selectionTarget);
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
    sliverLists.removeWhere((sliver) => !sliver.attached);
    if (sliverLists.isEmpty) {
      _cachedSliverLists = null;
      return null;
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

  void _findAllSliverLists(
    RenderObject parent,
    List<RenderSliverMultiBoxAdaptor> result,
  ) {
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
    // 对齐原项目 setSlideArea(16, 50)：左侧 16dp 到 50dp 的窄条。
    final startX = widget.config.slideAreaLeft;
    final endX = widget.config.slideAreaRight;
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
      final position = _lastPointerPosition;
      if (position == null) return;
      if (_reorderIndex != null) {
        _updateLightweightReorder(position);
      } else if (_isDragSelecting) {
        final index = _getIndexFromPosition(position);
        if (index != null) _updateSelectionRange(index);
      }
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    // Listener 只监听原始 PointerEvent，不参与手势竞技场。
    return ScrollConfiguration(
      behavior: const _SuperListScrollBehavior(),
      child: Listener(
        onPointerDown: (event) {
          // 正在轻量排序时不进入多选潜在态，避免两个手势互相抢指针。
          if (_reorderIndex != null) return;
          // 与上游 activeSlideSelect 一致：在滑动区域按下即可，
          // 不要求当前项已经选中。
          if (!_isInSlideArea(event.position)) return;
          final index = _getIndexFromPosition(event.position);
          if (index != null && widget.callback.isIndexSelectable(index)) {
            _isPotentialDragSelect = true;
            _potentialDragStartIndex = index;
            _potentialDragStartPosition = event.position;
          }
        },
        onPointerMove: (event) {
          _lastPointerPosition = event.position;
          // 正在排序时不进入多选路径。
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
            // 超过阈值时激活拖拽多选，长按排序手势不会启动。
            if (distance > 8) {
              final index = _potentialDragStartIndex;
              if (index != null) {
                _isPotentialDragSelect = false;
                _potentialDragStartIndex = null;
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
        child: Scrollbar(
          controller: _controller,
          // 常驻可拖动：大列表（书源管理等）需要靠滚动条快速翻动。
          // 卡顿根因是排序 overlay，已改轻量排序，与滚动条无关。
          thumbVisibility: true,
          child: CustomScrollView(
            controller: _controller,
            slivers: [
              // 所有列表统一用 SuperSliverList：原生 SliverReorderableList
              // 在数千条目下排序 overlay 会退化；排序改由公共轻量手势完成。
              // 滚动条仍常驻（外层 Scrollbar），大列表需要拖动快速翻动。
              SuperSliverList.builder(
                itemCount: widget.itemCount,
                itemBuilder: (context, index) {
                  var child = widget.itemBuilder(context, index);
                  // 没有独立手柄时，整行长按启动排序（对齐原生整行拖拽）。
                  if (widget.reorderEnabled) {
                    child = _RowReorderHandle(index: index, child: child);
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
                            ? Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.08)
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
        ),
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
