/// 电池视图 - 对应原项目的 BatteryView.kt (122行)
///
/// 功能：
/// - 显示电池电量和图标
/// - 使用自定义字体显示数字
/// - 绘制电池外框和电极
library;

import 'package:flutter/material.dart';

/// 电池视图（对齐原项目 Line 19-122）
class BatteryView extends StatefulWidget {
  /// 电池电量（0-100）
  final int battery;

  /// 附加文本
  final String? text;

  /// 是否显示电池模式
  final bool isBattery;

  /// 文本颜色
  final Color? color;

  const BatteryView({
    super.key,
    required this.battery,
    this.text,
    this.isBattery = false,
    this.color,
  });

  @override
  State<BatteryView> createState() => _BatteryViewState();
}

class _BatteryViewState extends State<BatteryView> {
  /// 内部可变状态（对应原项目 private var battery）
  late int _battery;

  /// 内部可变文本（对应原项目 setText）
  late String? _text;

  /// 内部可变颜色（对应原项目 batteryPaint.color / setTextColor）
  late Color? _color;

  @override
  void initState() {
    super.initState();
    _battery = widget.battery;
    _text = widget.text;
    _color = widget.color;
  }

  @override
  void didUpdateWidget(covariant BatteryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 同步外部构造参数变化（对应原项目 Widget 重建）
    if (oldWidget.battery != widget.battery) {
      _battery = widget.battery;
    }
    if (oldWidget.text != widget.text) {
      _text = widget.text;
    }
    if (oldWidget.color != widget.color) {
      _color = widget.color;
    }
  }

  /// 设置电池电量（对齐原项目 Line 63-70）
  ///
  /// 通过 setState 更新状态，触发重绘
  void setBattery(int battery, {String? text}) {
    setState(() {
      _battery = battery;
      if (text != null) {
        _text = text;
      }
    });
  }

  /// 设置颜色（对齐原项目 Line 56-60）
  ///
  /// 通过 setState 更新文本颜色和画笔颜色
  void setColor(Color color) {
    setState(() {
      _color = color;
    });
  }

  @override
  Widget build(BuildContext context) {
    final displayText = _text != null
        ? '$_text  $_battery'
        : '$_battery';

    final effectiveColor = _color ??
        Theme.of(context).textTheme.bodyLarge?.color ??
        Colors.black;

    // 添加 padding（对齐原项目 setPadding(4,3,6,3)dp Line 41）
    // Android: setPadding(left=4dp, top=3dp, right=6dp, bottom=3dp)
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 3, 6, 3),
      child: _buildContent(context, displayText, effectiveColor),
    );
  }

  Widget _buildContent(BuildContext context, String displayText, Color color) {
    if (!widget.isBattery) {
      // 非电池模式，直接显示文本
      return Text(
        displayText,
        style: TextStyle(color: color),
      );
    }

    // 电池模式，使用 CustomPaint 绘制电池图标
    // TODO: [canvasRecorder] 原项目使用 canvasRecorder.recordIfNeededThenDraw 进行渲染优化
    // 原项目 Line 77-87: AppConfig.optimizeRender 时使用 CanvasRecorder 缓存绘制结果
    // Flutter 的 CustomPainter 已通过 shouldRepaint 机制实现类似优化，
    // 但原项目的 CanvasRecorder 可缓存整个绘制序列，Flutter 暂无直接等价方案
    return CustomPaint(
      painter: _BatteryPainter(
        text: displayText,
        battery: _battery,
        textColor: color,
        strokeWidth: 1.0, // 对应原项目 batteryPaint.strokeWidth = 1f.dpToPx()
      ),
      child: Text(
        displayText,
        style: TextStyle(
          color: color,
          fontFamily: 'font/number.ttf', // 自定义字体（对应原项目 batteryTypeface）
        ),
      ),
    );
  }
}

/// 电池图标绘制器
class _BatteryPainter extends CustomPainter {
  final String text;
  final int battery;
  final Color textColor;
  final double strokeWidth;

  _BatteryPainter({
    required this.text,
    required this.battery,
    required this.textColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 获取电池数字部分
    final batteryStr = battery.toString();

    // 计算电池数字的起始位置（对应原项目 Line 92-94）
    // 原项目: layout.getPrimaryHorizontal(text.length - battery.toString().length)
    final batteryNumberStartIndex = text.length - batteryStr.length;
    final textBeforeBattery = text.substring(0, batteryNumberStartIndex);

    final beforeBatteryPainter = TextPainter(
      text: TextSpan(
        text: textBeforeBattery,
        style: const TextStyle(fontFamily: 'font/number.ttf'),
      ),
      textDirection: TextDirection.ltr,
    );
    beforeBatteryPainter.layout();

    final batteryNumberPainter = TextPainter(
      text: TextSpan(
        text: batteryStr,
        style: const TextStyle(fontFamily: 'font/number.ttf'),
      ),
      textDirection: TextDirection.ltr,
    );
    batteryNumberPainter.layout();

    // 计算电池外框位置（对齐原项目 Line 94-102）
    final batteryStart = beforeBatteryPainter.width + 2; // + 2.dpToPx()
    final batteryEnd = batteryStart + batteryNumberPainter.width + 4; // + 4.dpToPx()

    final outFrame = Rect.fromLTRB(
      batteryStart,
      2, // 2.dpToPx()
      batteryEnd,
      size.height - 2, // height - 2.dpToPx()
    );

    // 计算电极位置（对齐原项目 Line 103-109）
    final dj = (outFrame.bottom - outFrame.top) / 3;
    final polar = Rect.fromLTRB(
      batteryEnd,
      outFrame.top + dj,
      batteryEnd + 2, // + 2.dpToPx()
      outFrame.bottom - dj,
    );

    // 创建画笔（对齐原项目 batteryPaint）
    final paint = Paint()
      ..color = textColor
      ..strokeWidth = strokeWidth
      ..isAntiAlias = true;

    // 绘制电池外框（对齐原项目 Line 110-111）
    paint.style = PaintingStyle.stroke;
    canvas.drawRect(outFrame, paint);

    // 绘制电极（对齐原项目 Line 112-113）
    paint.style = PaintingStyle.fill;
    canvas.drawRect(polar, paint);
  }

  @override
  bool shouldRepaint(covariant _BatteryPainter oldDelegate) {
    return oldDelegate.text != text ||
        oldDelegate.battery != battery ||
        oldDelegate.textColor != textColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
