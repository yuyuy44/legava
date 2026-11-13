/// 刷新进度条 - 对应原项目的 RefreshProgressBar.kt
///
/// 功能：显示双层进度条（背景+第二层+前景）
library;

import 'package:material_ui/material_ui.dart';

/// 刷新进度条
class RefreshProgressBar extends StatefulWidget {
  /// 背景颜色
  final Color bgColor;

  /// 第二层颜色
  final Color secondColor;

  /// 前景颜色（字体颜色）
  final Color fontColor;

  /// 最大进度
  final int maxProgress;

  /// 当前进度
  final int durProgress;

  /// 第二层最大进度
  final int secondMaxProgress;

  /// 第二层当前进度
  final int secondDurProgress;

  /// 动画速度
  final double speed;

  /// 是否自动加载动画
  final bool isAutoLoading;

  const RefreshProgressBar({
    super.key,
    this.bgColor = Colors.transparent,
    this.secondColor = const Color(0xFFC1C1C1),
    this.fontColor = const Color(0xFF363636),
    this.maxProgress = 100,
    this.durProgress = 0,
    this.secondMaxProgress = 100,
    this.secondDurProgress = 0,
    this.speed = 2.0,
    this.isAutoLoading = false,
  });

  @override
  State<RefreshProgressBar> createState() => _RefreshProgressBarState();
}

class _RefreshProgressBarState extends State<RefreshProgressBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  int _secondDurProgress = 0;
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    _secondDurProgress = widget.secondDurProgress;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 16), // ~60fps
    );

    if (widget.isAutoLoading) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(RefreshProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAutoLoading != oldWidget.isAutoLoading) {
      if (widget.isAutoLoading) {
        _controller.repeat();
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void setDurProgress(int progress) {
    if (mounted) {
      setState(() {});
    }
  }

  void setSecondDurProgress(int progress) {
    if (mounted) {
      setState(() {
        _secondDurProgress = progress;
      });
    }
  }

  void clean() {
    if (mounted) {
      setState(() {
        _secondDurProgress = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            // 自动加载动画逻辑
            if (widget.isAutoLoading) {
              if (_secondDurProgress >= widget.secondMaxProgress) {
                _direction = -1;
              } else if (_secondDurProgress <= 0) {
                _direction = 1;
              }
              _secondDurProgress += (_direction * widget.speed).round();
              _secondDurProgress = _secondDurProgress.clamp(
                0,
                widget.secondMaxProgress,
              );
            }

            return CustomPaint(
              painter: _RefreshProgressBarPainter(
                bgColor: widget.bgColor,
                secondColor: widget.secondColor,
                fontColor: widget.fontColor,
                maxProgress: widget.maxProgress,
                durProgress: widget.durProgress,
                secondMaxProgress: widget.secondMaxProgress,
                secondDurProgress: _secondDurProgress,
                width: constraints.maxWidth,
                height: constraints.maxHeight,
              ),
              child: SizedBox(
                width: constraints.maxWidth,
                height: constraints.maxHeight,
              ),
            );
          },
        );
      },
    );
  }
}

class _RefreshProgressBarPainter extends CustomPainter {
  final Color bgColor;
  final Color secondColor;
  final Color fontColor;
  final int maxProgress;
  final int durProgress;
  final int secondMaxProgress;
  final int secondDurProgress;
  final double width;
  final double height;

  _RefreshProgressBarPainter({
    required this.bgColor,
    required this.secondColor,
    required this.fontColor,
    required this.maxProgress,
    required this.durProgress,
    required this.secondMaxProgress,
    required this.secondDurProgress,
    required this.width,
    required this.height,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();

    // 绘制背景
    paint.color = bgColor;
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), paint);

    // 绘制第二层进度条
    if (secondDurProgress > 0 && secondMaxProgress > 0) {
      final secondDur = secondDurProgress.clamp(0, secondMaxProgress);
      paint.color = secondColor;
      final tempW = width * (secondDur / secondMaxProgress);
      final rect = Rect.fromLTWH(width / 2 - tempW / 2, 0, tempW, height);
      canvas.drawRect(rect, paint);
    }

    // 绘制前景进度条
    if (durProgress > 0 && maxProgress > 0) {
      paint.color = fontColor;
      final progressWidth = width * (durProgress / maxProgress);
      final rect = Rect.fromLTWH(0, 0, progressWidth, height);
      canvas.drawRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_RefreshProgressBarPainter oldDelegate) {
    return oldDelegate.durProgress != durProgress ||
        oldDelegate.secondDurProgress != secondDurProgress ||
        oldDelegate.bgColor != bgColor ||
        oldDelegate.secondColor != secondColor ||
        oldDelegate.fontColor != fontColor;
  }
}
