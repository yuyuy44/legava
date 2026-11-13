/// 弧形视图 - 对应原项目的 ArcView.kt (87行)
///
/// 功能：绘制顶部或底部弧形背景
library;

import 'package:material_ui/material_ui.dart';

/// 弧形方向枚举
enum ArcDirection {
  /// 顶部弧形
  top,

  /// 底部弧形
  bottom,
}

/// 弧形视图组件
class ArcView extends StatefulWidget {
  /// 弧形高度
  final double arcHeight;

  /// 背景颜色
  final Color bgColor;

  /// 弧形方向
  final ArcDirection direction;

  const ArcView({
    super.key,
    this.arcHeight = 0,
    this.bgColor = const Color(0xFF303F9F), // 对齐原项目 Line 36
    this.direction = ArcDirection.bottom,
  });

  @override
  State<ArcView> createState() => _ArcViewState();
}

class _ArcViewState extends State<ArcView> {
  double _width = 0;
  double _height = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth;
        _height = constraints.maxHeight;

        return CustomPaint(
          size: Size(_width, _height),
          painter: _ArcPainter(
            arcHeight: widget.arcHeight,
            bgColor: widget.bgColor,
            direction: widget.direction,
            width: _width,
            height: _height,
          ),
        );
      },
    );
  }
}

/// 弧形绘制器
class _ArcPainter extends CustomPainter {
  final double arcHeight;
  final Color bgColor;
  final ArcDirection direction;
  final double width;
  final double height;

  /// 缓存画笔（对应原项目 paint 复用）
  final Paint _paint;

  /// 缓存矩形和弧形路径（width/height/arcHeight/direction 均为构造参数，可预计算）
  final Rect _rect;
  final Path _arcPath;

  _ArcPainter({
    required this.arcHeight,
    required this.bgColor,
    required this.direction,
    required this.width,
    required this.height,
  }) : _paint = Paint()
         ..style = PaintingStyle.fill
         ..color = bgColor
         ..isAntiAlias = true,
       _rect = direction == ArcDirection.top
           ? Rect.fromLTWH(0, arcHeight, width, height - arcHeight)
           : Rect.fromLTWH(0, 0, width, height - arcHeight),
       _arcPath = _buildArcPath(direction, width, height, arcHeight);

  static Path _buildArcPath(
    ArcDirection direction,
    double width,
    double height,
    double arcHeight,
  ) {
    final path = Path();
    if (direction == ArcDirection.top) {
      path.moveTo(0, arcHeight);
      path.quadraticBezierTo(width / 2, 0, width, arcHeight);
    } else {
      path.moveTo(0, height - arcHeight);
      path.quadraticBezierTo(width / 2, height, width, height - arcHeight);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 绘制矩形和弧形路径（使用缓存的预计算结果）
    canvas.drawRect(_rect, _paint);
    canvas.drawPath(_arcPath, _paint);
  }

  @override
  bool shouldRepaint(covariant _ArcPainter oldDelegate) {
    return oldDelegate.arcHeight != arcHeight ||
        oldDelegate.bgColor != bgColor ||
        oldDelegate.direction != direction ||
        oldDelegate.width != width ||
        oldDelegate.height != height;
  }
}
