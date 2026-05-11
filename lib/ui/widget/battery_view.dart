/// 电池视图 - 对应原项目的 BatteryView.kt (122行)
///
/// 功能：
/// - 显示电池电量和图标
/// - 使用自定义字体显示数字
/// - 绘制电池外框和电极
///
/// TODO: 完整实现需要使用 CustomPainter 绘制电池图标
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
  @override
  Widget build(BuildContext context) {
    // TODO: 使用 CustomPainter 绘制电池图标（对齐原项目 Line 89-114）
    // 原项目使用 Canvas.drawRect 绘制电池外框和电极
    // Flutter 中可以使用 CustomPaint 或 Icon + Text 组合

    final displayText = widget.text != null
        ? '${widget.text}  ${widget.battery}'
        : '${widget.battery}';

    return Text(
      displayText,
      style: TextStyle(
        color: widget.color ?? Theme.of(context).textTheme.bodyLarge?.color,
        fontFamily: widget.isBattery ? 'font/number.ttf' : null, // 自定义字体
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
