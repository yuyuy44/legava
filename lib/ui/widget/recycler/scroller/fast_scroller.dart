/// 快速滚动器 - 对应原项目的 FastScroller.kt (550行)
///
/// 功能：
/// - 显示滚动条和滑块
/// - 支持拖动滑块快速定位
/// - 支持显示索引气泡
/// - 支持淡入淡出动画
/// - 支持自定义颜色和样式
///
/// 注意：原项目有 550 行代码，包含复杂的触摸事件处理、动画、布局逻辑
/// Flutter 中使用原生 Scrollbar 组件即可实现大部分功能
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/color_utils.dart';

import 'fast_scroll_state_change_listener.dart';

/// Section 索引器接口（对齐原项目 Line 540-546）
abstract class SectionIndexer {
  /// 获取 section 文本
  String getSectionText(int position);
}

/// 快速滚动器配置（对齐原项目 Line 38-150）
class FastScrollerConfig {
  /// 是否淡出滚动条
  final bool fadeScrollbar;

  /// 是否显示气泡
  final bool showBubble;

  /// 轨道颜色
  final Color? trackColor;

  /// 滑块颜色
  final Color? handleColor;

  /// 气泡背景色
  final Color? bubbleColor;

  /// 气泡文本颜色
  final Color? bubbleTextColor;

  /// 滚动条隐藏延迟（毫秒）
  final int scrollbarHideDelay;

  const FastScrollerConfig({
    // 对齐原项目 FastScroller.kt Line 506-513 默认值
    this.fadeScrollbar = true,
    this.showBubble = false,
    this.trackColor,
    this.handleColor,
    this.bubbleColor,
    this.bubbleTextColor,
    this.scrollbarHideDelay = 1000,
  });
}

/// 快速滚动列表视图（对齐原项目 Line 38-550）
class FastScrollerView extends StatefulWidget {
  /// 子项列表
  final List<Widget> children;

  /// Section 索引器
  final SectionIndexer? sectionIndexer;

  /// 配置
  final FastScrollerConfig config;

  /// 快速滚动状态变化监听器
  final FastScrollStateChangeListener? stateChangeListener;

  /// 滚动控制器
  final ScrollController? controller;

  const FastScrollerView({
    super.key,
    required this.children,
    this.sectionIndexer,
    this.config = const FastScrollerConfig(),
    this.stateChangeListener,
    this.controller,
  });

  @override
  State<FastScrollerView> createState() => _FastScrollerViewState();
}

class _FastScrollerViewState extends State<FastScrollerView> {
  late ScrollController _controller;
  bool _isDragging = false;
  String? _currentSectionText; // 当前显示的 section 文本
  OverlayEntry? _bubbleOverlay; // 气泡 Overlay
  // handle 的 Y 坐标（屏幕坐标），对应原项目 setViewPositions 中的 handle 位置
  double _handleY = 0.0;
  // 用于获取滚动视图在屏幕中的位置，将视口内坐标转换为屏幕坐标
  final GlobalKey _scrollableKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? ScrollController();

    // 监听滚动状态（对齐原项目 Line 63-87）
    _controller.addListener(() {
      if (_controller.position.isScrollingNotifier.value) {
        // SCROLL_STATE_DRAGGING
        if (!_isDragging) {
          _isDragging = true;
          widget.stateChangeListener?.onFastScrollStart(_controller);
        }
      } else {
        // SCROLL_STATE_IDLE
        if (_isDragging) {
          _isDragging = false;
          widget.stateChangeListener?.onFastScrollStop(_controller);

          // 隐藏气泡（对应原项目 Line 81-83）
          _hideBubble();
        }
      }

      // 更新气泡位置和内容（对应原项目 Line 64-67）
      if (widget.config.showBubble && widget.sectionIndexer != null) {
        _updateBubble();
      }
    });
  }

  @override
  void dispose() {
    _hideBubble(); // 清理气泡
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  /// 计算滚动比例（对齐原项目 Line 200-220）
  double getScrollProportion() {
    if (!_controller.hasClients) return 0.0;

    final maxScroll = _controller.position.maxScrollExtent;
    if (maxScroll <= 0) return 0.0;

    return _controller.offset / maxScroll;
  }

  /// 更新 handle 的 Y 坐标（对应原项目 Line 381-395 setViewPositions）
  ///
  /// 原项目通过触摸事件计算 y 坐标，Flutter 中 Scrollbar 内部管理 handle，
  /// 因此基于滚动比例推算 handle 在视口中的中心位置，再转换为屏幕坐标。
  void _updateHandleY() {
    if (!_controller.hasClients) return;

    final viewHeight = _controller.position.viewportDimension;
    if (viewHeight <= 0) return;

    // 计算滚动比例（对应原项目 getScrollProportion）
    final scrollProportion = getScrollProportion();

    // handle 在视口中的 Y 坐标（中心点）
    final handleYInViewport = scrollProportion * viewHeight;

    // 转换为屏幕坐标（Overlay 使用屏幕坐标系）
    final renderBox =
        _scrollableKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final viewportTop = renderBox.localToGlobal(Offset.zero).dy;

    _handleY = viewportTop + handleYInViewport;
  }

  /// 更新气泡显示（对应原项目 Line 64-67, 222-240）
  void _updateBubble() {
    if (!widget.config.showBubble || widget.sectionIndexer == null) return;
    if (!_controller.hasClients) return;

    // 更新 handle Y 坐标，使气泡位置跟随 handle（对应原项目 setViewPositions）
    _updateHandleY();

    // 计算当前可见的第一个 item 索引
    final scrollProportion = getScrollProportion();
    final itemCount = widget.children.length;
    if (itemCount == 0) return;

    final currentIndex = (scrollProportion * (itemCount - 1)).round().clamp(
      0,
      itemCount - 1,
    );
    final sectionText = widget.sectionIndexer!.getSectionText(currentIndex);

    // 如果 section 文本发生变化，更新气泡
    if (sectionText != _currentSectionText) {
      _currentSectionText = sectionText;
      _showBubble(sectionText);
    } else if (_bubbleOverlay != null) {
      // 文本未变但 handle 位置已更新，触发重建以更新气泡位置
      _bubbleOverlay!.markNeedsBuild();
    }
  }

  /// 显示气泡（对应原项目 BubbleView）
  void _showBubble(String text) {
    // 移除旧的气泡
    _hideBubble();

    if (!mounted) return;

    // 创建新的气泡 Overlay
    // 对齐原项目 Line 506-513:
    //   bubbleColor = adjustAlpha(accentColor, 0.8f)
    //   textColor = isColorLight(bubbleColor) ? BLACK : WHITE
    final bubbleColor =
        widget.config.bubbleColor ??
        Color(ThemeConfig.getAccentColor()).withValues(alpha: 0.8);
    final bubbleTextColor =
        widget.config.bubbleTextColor ??
        ColorUtils.getPrimaryTextColor(ColorUtils.isColorLight(bubbleColor));
    _bubbleOverlay = OverlayEntry(
      builder: (context) => Positioned(
        right: 20,
        // 气泡位置跟随 handle 的 Y 坐标，对齐原项目 mBubbleView.y = bubbleY
        // offset -30 约为气泡高度的一半，使气泡垂直居中于 handle
        top: _handleY - 30,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: bubbleColor,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              text,
              style: TextStyle(
                color: bubbleTextColor,
                // 对齐原项目 dimens.xml: fastscroll_bubble_textsize = 48sp
                fontSize: 48,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_bubbleOverlay!);
  }

  /// 隐藏气泡
  void _hideBubble() {
    _bubbleOverlay?.remove();
    _bubbleOverlay = null;
    _currentSectionText = null;
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      key: _scrollableKey,
      controller: _controller,
      thumbVisibility: !widget.config.fadeScrollbar,
      trackVisibility: widget.config.trackColor != null,
      thickness: 8,
      radius: const Radius.circular(4),
      child: ListView.builder(
        controller: _controller,
        itemCount: widget.children.length,
        itemBuilder: (context, index) {
          return widget.children[index];
        },
      ),
    );
  }
}
