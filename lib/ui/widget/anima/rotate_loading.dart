/// 旋转加载动画 - 对应原项目的 RotateLoading.kt
///
/// 功能：显示旋转的加载指示器
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/theme_config.dart';

/// 旋转加载动画
class RotateLoading extends StatefulWidget {
  /// 加载颜色
  final Color? loadingColor;

  /// 线条宽度
  final double strokeWidth;

  /// 动画速度
  final int speed;

  const RotateLoading({
    super.key,
    this.loadingColor,
    this.strokeWidth = 6.0,
    this.speed = 10,
  });

  @override
  State<RotateLoading> createState() => _RotateLoadingState();
}

class _RotateLoadingState extends State<RotateLoading>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isStarted = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void visible() {
    if (!_isStarted && mounted) {
      setState(() {
        _isStarted = true;
      });
      _controller.repeat();
    }
  }

  void invisible() {
    if (_isStarted && mounted) {
      setState(() {
        _isStarted = false;
      });
      _controller.stop();
    }
  }

  void gone() {
    invisible();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isStarted) {
      return const SizedBox.shrink();
    }

    final color = widget.loadingColor ?? Color(ThemeConfig.getAccentColor());

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          painter: _RotateLoadingPainter(
            color: color,
            strokeWidth: widget.strokeWidth,
            progress: _controller.value,
            speed: widget.speed,
          ),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}

class _RotateLoadingPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double progress;
  final int speed;

  _RotateLoadingPainter({
    required this.color,
    required this.strokeWidth,
    required this.progress,
    required this.speed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromLTWH(
      strokeWidth * 2,
      strokeWidth * 2,
      size.width - strokeWidth * 4,
      size.height - strokeWidth * 4,
    );

    // 计算弧度和角度
    final arc = 10 + (math.sin(progress * math.pi * 2) + 1) * 75;
    final startAngle = progress * 360;

    // 绘制阴影
    final shadowPaint = Paint()
      ..color = const Color(0x1A000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final shadowRect = Rect.fromLTWH(
      strokeWidth * 2 + 2,
      strokeWidth * 2 + 2,
      size.width - strokeWidth * 4,
      size.height - strokeWidth * 4,
    );

    canvas.drawArc(
      shadowRect,
      _toRadians(startAngle),
      _toRadians(arc),
      false,
      shadowPaint,
    );
    canvas.drawArc(
      shadowRect,
      _toRadians(startAngle + 180),
      _toRadians(arc),
      false,
      shadowPaint,
    );

    // 绘制主弧线
    canvas.drawArc(rect, _toRadians(startAngle), _toRadians(arc), false, paint);
    canvas.drawArc(
      rect,
      _toRadians(startAngle + 180),
      _toRadians(arc),
      false,
      paint,
    );
  }

  double _toRadians(double degrees) {
    return degrees * math.pi / 180;
  }

  @override
  bool shouldRepaint(_RotateLoadingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
