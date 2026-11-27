import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerScrollEvent, PointerSignalEvent;
import 'package:material_ui/material_ui.dart';

/// 横向滚动条带用的 [ScrollBehavior]：放开鼠标拖动
///
/// Flutter 桌面端的 [ScrollBehavior.dragDevices] 默认只有触摸/触控板，鼠标拖不动
/// 横向列表，用户只能 Shift+滚轮（`pointerAxisModifiers`），很难发现。
///
/// 只作用于显式传入它的滚动视图（`ListView.scrollBehavior`），不动全局
/// `MaterialApp.scrollBehavior`：全局放开会让阅读页翻页、书架拖拽排序这类
/// 纵向手势也被鼠标拖动干扰。
///
/// ```dart
/// ListView.builder(
///   scrollDirection: Axis.horizontal,
///   scrollBehavior: const MouseDragScrollBehavior(),
///   ...
/// )
/// ```
class MouseDragScrollBehavior extends MaterialScrollBehavior {
  const MouseDragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    ...super.dragDevices,
    PointerDeviceKind.mouse,
  };
}

/// 给没有 `scrollBehavior` 参数的横向滚动视图补上鼠标拖动
///
/// `SingleChildScrollView`、`TabBar` 之类的内部滚动视图不接受 behavior 参数，
/// 用这个包一层即可，语义同 [MouseDragScrollBehavior]。
class MouseDragScroll extends StatelessWidget {
  const MouseDragScroll({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    return ScrollConfiguration(
      behavior: behavior.copyWith(
        dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
      ),
      child: child,
    );
  }
}

/// 横向滚动区：支持鼠标拖动，也把普通滚轮的垂直滚动映射为横向滚动。
///
/// Windows 上鼠标滚轮默认只产生 dy；[SingleChildScrollView] 横向滚动不会响应，
/// 这里显式转换为横向 offset。
class MouseWheelHorizontalScroll extends StatefulWidget {
  const MouseWheelHorizontalScroll({super.key, required this.child});

  final Widget child;

  @override
  State<MouseWheelHorizontalScroll> createState() =>
      _MouseWheelHorizontalScrollState();
}

class _MouseWheelHorizontalScrollState
    extends State<MouseWheelHorizontalScroll> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPointerSignal(PointerSignalEvent signal) {
    if (signal is! PointerScrollEvent || !_controller.hasClients) return;
    final delta = signal.scrollDelta.dy;
    if (delta == 0) return;
    final position = _controller.position;
    final target = (_controller.offset + delta).clamp(
      0.0,
      position.maxScrollExtent,
    );
    _controller.jumpTo(target.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    return MouseDragScroll(
      child: Listener(
        onPointerSignal: _onPointerSignal,
        child: SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          child: widget.child,
        ),
      ),
    );
  }
}

/// 用于 `AppBar.bottom` 等要求 [PreferredSizeWidget] 的位置
///
/// [MouseDragScroll] 是普通 Widget，放不进这些参数；这里转发 child 的
/// preferredSize，尺寸行为与直接放 TabBar 一致。
class MouseDragScrollTabBar extends StatelessWidget
    implements PreferredSizeWidget {
  const MouseDragScrollTabBar({super.key, required this.child});

  final PreferredSizeWidget child;

  @override
  Size get preferredSize => child.preferredSize;

  @override
  Widget build(BuildContext context) => MouseDragScroll(child: child);
}
