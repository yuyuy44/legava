/// 垂直分割线 - 对应原项目的 VerticalDivider.kt (16行)
///
/// 功能：
/// - RecyclerView 的垂直分割线装饰
/// - 使用自定义 drawable
library;

import 'package:material_ui/material_ui.dart';

/// 垂直分割线装饰（对齐原项目 Line 8-14）
class VerticalDividerItemDecoration extends Decoration {
  /// 分割线颜色
  final Color color;

  /// 分割线厚度
  final double thickness;

  /// 上下边距
  final EdgeInsets insets;

  const VerticalDividerItemDecoration({
    // 对齐原项目 ic_divider.xml: color=bg_divider_line(#8fe0e0e0)
    this.color = const Color(0x8FE0E0E0),
    this.thickness = 1.0,
    // 对齐原项目: drawable 全宽绘制，无额外 insets
    this.insets = EdgeInsets.zero,
  });

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _VerticalDividerPainter(this);
  }
}

class _VerticalDividerPainter extends BoxPainter {
  final VerticalDividerItemDecoration decoration;

  /// 缓存 Paint 避免每条目分配（对应原项目 Drawable 复用）
  final Paint _paint;

  _VerticalDividerPainter(this.decoration)
    : _paint = Paint()
        ..color = decoration.color
        ..strokeWidth = decoration.thickness;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;

    // 绘制垂直分割线（对齐原项目 Line 11-13）
    final left = decoration.insets.left;
    final right = size.width - decoration.insets.right;
    final y = offset.dy + size.height;

    canvas.drawLine(Offset(left, y), Offset(right, y), _paint);
  }
}
