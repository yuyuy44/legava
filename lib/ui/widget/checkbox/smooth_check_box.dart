/// 平滑复选框 - 对应原项目的 SmoothCheckBox.kt
///
/// 功能：
/// - 带平滑过渡动画的复选框
/// - 自定义绘制（边框、中心圆、勾选标记）
/// - 支持选中状态变化监听
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/theme_config.dart';

/// 平滑复选框
class SmoothCheckBox extends StatefulWidget {
  /// 初始选中状态
  final bool value;

  /// 选中颜色
  final Color? checkedColor;

  /// 未选中颜色
  final Color? uncheckedColor;

  /// 勾选标记颜色
  final Color? tickColor;

  /// 边框颜色（未选中时）
  final Color? floorColor;

  /// 动画持续时间（毫秒）
  final int duration;

  /// 线条宽度
  final double? strokeWidth;

  /// 值变化回调
  final ValueChanged<bool>? onChanged;

  const SmoothCheckBox({
    super.key,
    this.value = false,
    this.checkedColor,
    this.uncheckedColor,
    this.tickColor,
    this.floorColor,
    this.duration = 300,
    this.strokeWidth,
    this.onChanged,
  });

  @override
  State<SmoothCheckBox> createState() => _SmoothCheckBoxState();
}

class _SmoothCheckBoxState extends State<SmoothCheckBox>
    with TickerProviderStateMixin {
  late bool _isChecked;
  late AnimationController _scaleController;
  late AnimationController _floorScaleController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _floorScaleAnimation;

  // 尺寸相关
  final Offset _centerPoint = Offset.zero;
  final List<Offset> _tickPoints = [Offset.zero, Offset.zero, Offset.zero];
  final double _leftLineDistance = 0;
  final double _rightLineDistance = 0;
  double _drewDistance = 0;

  // 颜色相关
  late Color _checkedColor;
  late Color _uncheckedColor;
  late Color _tickColor;
  late Color _floorColor;

  bool _tickDrawing = false;

  /// 勾选标记的延时绘制定时器。
  /// 必须持有引用：原先使用 Future.delayed，dispose 时无法取消，
  /// widget 销毁后定时器仍挂起，既泄漏也会导致 widget 测试失败。
  Timer? _tickDelayTimer;

  @override
  void initState() {
    super.initState();
    _isChecked = widget.value;

    // 初始化颜色
    _checkedColor = widget.checkedColor ?? const Color(0xFFE0E0E0);
    _uncheckedColor = widget.uncheckedColor ?? const Color(0xFFE0E0E0);
    _tickColor = widget.tickColor ?? Color(ThemeConfig.getAccentColor());
    _floorColor = widget.floorColor ?? const Color(0x4D000000);

    // 初始化动画控制器
    _scaleController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.duration * 2 ~/ 3),
    );

    _floorScaleController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.duration),
    );

    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(parent: _scaleController, curve: Curves.linear));

    _floorScaleAnimation =
        TweenSequence<double>([
          TweenSequenceItem(
            tween: Tween<double>(begin: 1.0, end: 0.8),
            weight: 50,
          ),
          TweenSequenceItem(
            tween: Tween<double>(begin: 0.8, end: 1.0),
            weight: 50,
          ),
        ]).animate(
          CurvedAnimation(parent: _floorScaleController, curve: Curves.linear),
        );

    _reset();
  }

  @override
  void didUpdateWidget(SmoothCheckBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      setState(() {
        _isChecked = widget.value;
        _reset();
      });
    }
  }

  @override
  void dispose() {
    _tickDelayTimer?.cancel();
    _scaleController.dispose();
    _floorScaleController.dispose();
    super.dispose();
  }

  void _reset() {
    _tickDrawing = true;
    _drewDistance = _isChecked ? _leftLineDistance + _rightLineDistance : 0;
    _scaleController.value = _isChecked ? 0 : 1;
  }

  void _toggle() {
    setState(() {
      _isChecked = !_isChecked;
      _tickDrawing = false;
      _drewDistance = 0;

      if (_isChecked) {
        _startCheckedAnimation();
      } else {
        _startUncheckedAnimation();
      }

      widget.onChanged?.call(_isChecked);
    });
  }

  void _startCheckedAnimation() {
    unawaited(
      _scaleController.forward().then((_) {
        // 用可取消的 Timer 替代 Future.delayed，使其能在 dispose 中被取消
        _tickDelayTimer?.cancel();
        _tickDelayTimer = Timer(Duration(milliseconds: widget.duration), () {
          if (mounted) {
            setState(() {
              _tickDrawing = true;
            });
          }
        });
      }),
    );

    unawaited(
      _floorScaleController.forward().then((_) {
        _floorScaleController.reverse();
      }),
    );
  }

  void _startUncheckedAnimation() {
    _scaleController.reverse();
    unawaited(
      _floorScaleController.forward().then((_) {
        _floorScaleController.reverse();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _toggle,
      child: AnimatedBuilder(
        animation: Listenable.merge([_scaleController, _floorScaleController]),
        builder: (context, child) {
          return CustomPaint(
            size: const Size(25, 25),
            painter: _SmoothCheckBoxPainter(
              isChecked: _isChecked,
              scaleVal: _scaleAnimation.value,
              floorScale: _floorScaleAnimation.value,
              drewDistance: _drewDistance,
              tickDrawing: _tickDrawing,
              leftLineDistance: _leftLineDistance,
              rightLineDistance: _rightLineDistance,
              centerPoint: _centerPoint,
              tickPoints: _tickPoints,
              strokeWidth: widget.strokeWidth ?? 2.5,
              checkedColor: _checkedColor,
              uncheckedColor: _uncheckedColor,
              tickColor: _tickColor,
              floorColor: _floorColor,
              onTickUpdate: (distance) {
                if (mounted) {
                  setState(() {
                    _drewDistance = distance;
                  });
                }
              },
            ),
          );
        },
      ),
    );
  }
}

/// 平滑复选框绘制器
class _SmoothCheckBoxPainter extends CustomPainter {
  final bool isChecked;
  final double scaleVal;
  final double floorScale;
  final double drewDistance;
  final bool tickDrawing;
  final double leftLineDistance;
  final double rightLineDistance;
  final Offset centerPoint;
  final List<Offset> tickPoints;
  final double strokeWidth;
  final Color checkedColor;
  final Color uncheckedColor;
  final Color tickColor;
  final Color floorColor;
  final ValueChanged<double>? onTickUpdate;

  _SmoothCheckBoxPainter({
    required this.isChecked,
    required this.scaleVal,
    required this.floorScale,
    required this.drewDistance,
    required this.tickDrawing,
    required this.leftLineDistance,
    required this.rightLineDistance,
    required this.centerPoint,
    required this.tickPoints,
    required this.strokeWidth,
    required this.checkedColor,
    required this.uncheckedColor,
    required this.tickColor,
    required this.floorColor,
    this.onTickUpdate,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 测量尺寸
    final width = size.width;
    final height = size.height;

    // 绘制边框
    _drawBorder(canvas, width, height);

    // 绘制中心圆
    _drawCenter(canvas, width, height);

    // 绘制勾选标记
    if (tickDrawing && isChecked) {
      _drawTick(canvas, width);
    }
  }

  void _drawBorder(Canvas canvas, double width, double height) {
    final floorPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = floorColor;

    final radius = width / 2;
    canvas.drawCircle(centerPoint, radius * floorScale, floorPaint);
  }

  void _drawCenter(Canvas canvas, double width, double height) {
    final centerPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = uncheckedColor;

    final radius = (width / 2 - strokeWidth) * scaleVal;
    canvas.drawCircle(centerPoint, radius, centerPaint);
  }

  void _drawTick(Canvas canvas, double width) {
    final tickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth
      ..color = tickColor;

    final tickPath = Path();

    double drewDistance = this.drewDistance;

    // 绘制左侧线条
    if (drewDistance < leftLineDistance) {
      final step = width / 20 < 3 ? 3.0 : width / 20;
      drewDistance += step;

      final stopX =
          tickPoints[0].dx +
          (tickPoints[1].dx - tickPoints[0].dx) *
              drewDistance /
              leftLineDistance;
      final stopY =
          tickPoints[0].dy +
          (tickPoints[1].dy - tickPoints[0].dy) *
              drewDistance /
              leftLineDistance;

      tickPath.moveTo(tickPoints[0].dx, tickPoints[0].dy);
      tickPath.lineTo(stopX, stopY);
      canvas.drawPath(tickPath, tickPaint);

      if (drewDistance > leftLineDistance) {
        drewDistance = leftLineDistance;
      }
    } else {
      tickPath.moveTo(tickPoints[0].dx, tickPoints[0].dy);
      tickPath.lineTo(tickPoints[1].dx, tickPoints[1].dy);
      canvas.drawPath(tickPath, tickPaint);

      // 绘制右侧线条
      if (drewDistance < leftLineDistance + rightLineDistance) {
        final stopX =
            tickPoints[1].dx +
            (tickPoints[2].dx - tickPoints[1].dx) *
                (drewDistance - leftLineDistance) /
                rightLineDistance;
        final stopY =
            tickPoints[1].dy -
            (tickPoints[1].dy - tickPoints[2].dy) *
                (drewDistance - leftLineDistance) /
                rightLineDistance;

        tickPath.reset();
        tickPath.moveTo(tickPoints[1].dx, tickPoints[1].dy);
        tickPath.lineTo(stopX, stopY);
        canvas.drawPath(tickPath, tickPaint);

        final step = width / 20 < 3 ? 3.0 : width / 20;
        drewDistance += step;
      } else {
        tickPath.reset();
        tickPath.moveTo(tickPoints[1].dx, tickPoints[1].dy);
        tickPath.lineTo(tickPoints[2].dx, tickPoints[2].dy);
        canvas.drawPath(tickPath, tickPaint);
      }
    }

    // 通知更新
    if (drewDistance < leftLineDistance + rightLineDistance) {
      onTickUpdate?.call(drewDistance);
    }
  }

  @override
  bool shouldRepaint(covariant _SmoothCheckBoxPainter oldDelegate) {
    return oldDelegate.isChecked != isChecked ||
        oldDelegate.scaleVal != scaleVal ||
        oldDelegate.floorScale != floorScale ||
        oldDelegate.drewDistance != drewDistance ||
        oldDelegate.tickDrawing != tickDrawing ||
        oldDelegate.floorColor != floorColor;
  }
}
