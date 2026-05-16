/// 电池视图 - 对应原项目的 BatteryView.kt (122行)
///
/// 功能：
/// - 显示电池电量和图标
/// - 使用自定义字体显示数字
/// - 绘制电池外框和电极
library;

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';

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
  @override
  Widget build(BuildContext context) {
    final displayText = widget.text != null
        ? '${widget.text}  ${widget.battery}'
        : '${widget.battery}';

    if (!widget.isBattery) {
      // 非电池模式，直接显示文本
      return Text(
        displayText,
        style: TextStyle(
          color: widget.color ?? Theme.of(context).textTheme.bodyLarge?.color,
        ),
      );
    }

    // 电池模式，使用 CustomPaint 绘制电池图标
    return CustomPaint(
      painter: _BatteryPainter(
        text: displayText,
        textColor:
            widget.color ??
            Theme.of(context).textTheme.bodyLarge?.color ??
            Colors.black,
        strokeWidth: 1.0,
      ),
      child: Text(
        displayText,
        style: TextStyle(
          color: widget.color ?? Theme.of(context).textTheme.bodyLarge?.color,
          fontFamily: 'font/number.ttf', // 自定义字体
        ),
      ),
    );
  }

  /// 设置电池电量（对齐原项目 Line 63-70）
  void setBattery(int battery, {String? text}) {
    // 在 Flutter 中，通过 setState 更新 widget 属性
    // 此方法保留用于 API 兼容性
  }

  /// 设置颜色（对齐原项目 Line 56-60）
  void setColor(Color color) {
    // 在 Flutter 中，通过 setState 更新 widget.color
    // 此方法保留用于 API 兼容性
  }
}

/// 电池图标绘制器
class _BatteryPainter extends CustomPainter {
  final String text;
  final Color textColor;
  final double strokeWidth;

  _BatteryPainter({
    required this.text,
    required this.textColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 计算电池文本的位置和宽度
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: 'font/number.ttf'),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    // 获取电池数字部分的起始位置
    final batteryStart = textPainter.width;

    // 计算电池外框的位置（对齐原项目 Line 91-102）
    final batteryLeft = batteryStart + 2; // + 2.dpToPx()
    final batteryTop = 2.0; // 2.dpToPx()
    final batteryRight = batteryLeft + textPainter.width + 4; // + 4.dpToPx()
    final batteryBottom = size.height - 2; // height - 2.dpToPx()

    final outFrame = Rect.fromLTRB(
      batteryLeft,
      batteryTop,
      batteryRight,
      batteryBottom,
    );

    // 计算电极位置（对齐原项目 Line 103-109）
    final dj = (outFrame.bottom - outFrame.top) / 3;
    final polar = Rect.fromLTRB(
      batteryRight,
      outFrame.top + dj,
      batteryRight + 2, // + 2.dpToPx()
      outFrame.bottom - dj,
    );

    // 创建画笔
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
        oldDelegate.textColor != textColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
