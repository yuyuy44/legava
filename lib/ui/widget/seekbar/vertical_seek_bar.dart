/// 垂直 SeekBar - 对应原项目的 VerticalSeekBar.kt (347行)
///
/// 功能：
/// - 垂直方向的滑动条
/// - 支持 90° 和 270° 旋转
/// - 支持触摸拖动和键盘控制
/// - 支持自定义颜色和样式
///
/// Flutter 中使用 RotatedBox + Slider 实现
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/theme_config.dart';

import 'seek_bar_change_listener.dart';

/// 垂直 SeekBar（对齐原项目 Line 20-346）
class VerticalSeekBar extends StatefulWidget {
  /// 当前值
  final double value;

  /// 最小值
  final double min;

  /// 最大值
  final double max;

  /// 值改变回调
  final ValueChanged<double>? onChanged;

  /// 开始拖动回调
  final VoidCallback? onChangeStart;

  /// 停止拖动回调
  final VoidCallback? onChangeEnd;

  /// 监听器
  final SeekBarChangeListener? listener;

  /// 旋转角度（90 或 270，对齐原项目 Line 339-340）
  final int rotationAngle;

  /// 是否启用
  final bool enabled;

  /// 激活颜色
  final Color? activeColor;

  /// 非激活颜色
  final Color? inactiveColor;

  const VerticalSeekBar({
    super.key,
    required this.value,
    this.min = 0.0,
    this.max = 100.0,
    this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.listener,
    this.rotationAngle = 90,
    this.enabled = true,
    this.activeColor,
    this.inactiveColor,
  }) : assert(
         rotationAngle == 90 || rotationAngle == 270,
         'Invalid rotation angle',
       );

  @override
  State<VerticalSeekBar> createState() => _VerticalSeekBarState();
}

class _VerticalSeekBarState extends State<VerticalSeekBar> {
  late double _value;

  @override
  void initState() {
    super.initState();
    _value = widget.value;
  }

  @override
  void didUpdateWidget(VerticalSeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _value = widget.value;
    }
  }

  void _onChanged(double newValue) {
    setState(() {
      _value = newValue;
    });

    // 通知监听器（对齐原项目 Line 7）
    widget.listener?.onProgressChanged(newValue, true);
    widget.onChanged?.call(newValue);
  }

  void _onChangeStart() {
    // 通知监听器（对齐原项目 Line 11）
    widget.listener?.onStartTrackingTouch();
    widget.onChangeStart?.call();
  }

  void _onChangeEnd() {
    // 通知监听器（对齐原项目 Line 15）
    widget.listener?.onStopTrackingTouch();
    widget.onChangeEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    // 使用 RotatedBox 实现垂直方向（对齐原项目 Line 310-326）
    final rotations = widget.rotationAngle == 90 ? 1 : 3; // 90° = 1次, 270° = 3次

    // 对齐原项目 Line 60: applyTint(context.accentColor)
    final accentColor =
        widget.activeColor ?? Color(ThemeConfig.getAccentColor());
    return RotatedBox(
      quarterTurns: rotations,
      child: Slider(
        value: _value,
        min: widget.min,
        max: widget.max,
        onChanged: widget.enabled ? _onChanged : null,
        onChangeStart: widget.enabled ? (_) => _onChangeStart() : null,
        onChangeEnd: widget.enabled ? (_) => _onChangeEnd() : null,
        activeColor: accentColor,
        inactiveColor:
            widget.inactiveColor ?? accentColor.withValues(alpha: 0.24),
      ),
    );
  }
}
