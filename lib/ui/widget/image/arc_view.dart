/// 弧形视图 - 对应原项目的 ArcView.kt (87行)
///
/// 功能：绘制顶部或底部弧形背景
library;

import 'package:flutter/material.dart';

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

  /// 设置背景颜色（对齐原项目 Line 83-86）
  void setBgColor(Color color) {
    setState(() {
      // TODO: Flutter 中通常通过 widget 参数更新
    });
  }
}

/// 弧形绘制器
class _ArcPainter extends CustomPainter {
  final double arcHeight;
  final Color bgColor;
  final ArcDirection direction;
  final double width;
  final double height;

  _ArcPainter({
    required this.arcHeight,
    required this.bgColor,
    required this.direction,
    required this.width,
    required this.height,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..color = bgColor
      ..isAntiAlias = true;

    if (direction == ArcDirection.top) {
      // 顶部弧形（对齐原项目 Line 46-52）
      // 绘制矩形
      canvas.drawRect(
        Rect.fromLTWH(0, arcHeight, width, height - arcHeight),
        paint,
      );

      // 绘制弧形路径
      final path = Path();
      path.moveTo(0, arcHeight);
      path.quadraticBezierTo(width / 2, 0, width, arcHeight);
      canvas.drawPath(path, paint);
    } else {
      // 底部弧形（对齐原项目 Line 53-64）
      // 绘制矩形
      canvas.drawRect(Rect.fromLTWH(0, 0, width, height - arcHeight), paint);

      // 绘制弧形路径
      final path = Path();
      path.moveTo(0, height - arcHeight);
      path.quadraticBezierTo(width / 2, height, width, height - arcHeight);
      canvas.drawPath(path, paint);
    }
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
