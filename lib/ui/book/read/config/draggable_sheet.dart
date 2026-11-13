import 'package:material_ui/material_ui.dart';

/// 可拖拽调整高度的底部对话框容器
///
/// 在内容上方添加拉手（横杠），拖动拉手可调整对话框高度。
/// 首次打开时自适应内容高度，拖动拉手后切换为固定高度模式。
/// 若指定 initialHeight，则初始使用该固定高度（对应原项目固定 dp 高度的弹窗）。
class DraggableSheet extends StatefulWidget {
  final Widget child;

  /// 拉手颜色，通常传入与文字色一致的颜色
  final Color? handleColor;

  /// 初始固定高度（逻辑像素），对应原项目 setLayout(MATCH_PARENT, fixedDp)
  /// null = 自适应内容高度（WRAP_CONTENT）
  final double? initialHeight;

  /// 拖动时的最小高度
  ///
  /// 默认取屏幕 15%，但内容较多的弹窗（如自动翻页速度页，含速度行 + 滑块 +
  /// 50px 按钮行约 170px）被拖到该高度时，Expanded 会把内容压爆并报 overflow。
  /// 这类弹窗应自行指定一个不小于内容所需高度的下限。
  final double? minHeight;

  const DraggableSheet({
    super.key,
    required this.child,
    this.handleColor,
    this.initialHeight,
    this.minHeight,
  });

  @override
  State<DraggableSheet> createState() => _DraggableSheetState();
}

class _DraggableSheetState extends State<DraggableSheet> {
  /// null = 自适应内容高度；非 null = 固定高度（拖动后生效）
  double? _height;

  /// 用于测量当前渲染高度的 key
  final GlobalKey _key = GlobalKey();

  @override
  void initState() {
    super.initState();
    // 使用初始固定高度（对应原项目固定 dp 高度的弹窗，如 MoreConfigDialog 的 360dp）
    _height = widget.initialHeight;
  }

  /// 拖动开始时测量当前高度，避免在 onDragUpdate 中切换树结构导致手势中断
  void _onVerticalDragStart(DragStartDetails details) {
    if (_height == null) {
      final box = _key.currentContext?.findRenderObject() as RenderBox?;
      _height = box?.size.height ?? MediaQuery.of(context).size.height * 0.4;
      setState(() {});
    }
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    final screenH = MediaQuery.of(context).size.height;
    final minH = widget.minHeight ?? screenH * 0.15;
    final maxH = screenH * 0.85;

    // 向上拖（delta.dy < 0）增加高度，向下拖减少高度
    final newHeight = (_height! - details.delta.dy).clamp(minH, maxH);
    if (newHeight != _height) {
      setState(() => _height = newHeight);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.of(context).size.height;
    final maxH = screenH * 0.85;

    final content = Column(
      mainAxisSize: _height == null ? MainAxisSize.min : MainAxisSize.max,
      children: [
        _buildHandle(),
        _height == null
            ? Flexible(child: widget.child)
            : Expanded(child: widget.child),
      ],
    );

    // 始终使用 Container 保持 widget 类型不变，
    // 避免 ConstrainedBox→SizedBox 切换导致 GlobalKey 元素被替换、手势中断
    return Container(
      key: _key,
      height: _height,
      constraints: _height == null ? BoxConstraints(maxHeight: maxH) : null,
      child: content,
    );
  }

  Widget _buildHandle() {
    return GestureDetector(
      onVerticalDragStart: _onVerticalDragStart,
      onVerticalDragUpdate: _onVerticalDragUpdate,
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color:
                widget.handleColor?.withValues(alpha: 0.4) ?? Colors.grey[400],
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}
