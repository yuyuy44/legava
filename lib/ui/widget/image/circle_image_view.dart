/// 圆形图片视图 - 对应原项目的 CircleImageView.kt (450行)
///
/// 功能：
/// - 显示圆形图片
/// - 支持边框
/// - 支持背景色
/// - 支持占位文字（完整实现文字绘制逻辑）
library;

import 'package:flutter/material.dart';

/// 圆形图片视图组件
class CircleImageView extends StatelessWidget {
  /// 图片提供者
  final ImageProvider? image;

  /// 边框颜色
  final Color borderColor;

  /// 边框宽度
  final double borderWidth;

  /// 圆形背景色
  final Color circleBackgroundColor;

  /// 占位文字
  final String? placeholderText;

  /// 占位文字颜色
  final Color placeholderTextColor;

  /// 占位文字大小
  final double placeholderTextSize;

  /// 宽度
  final double? width;

  /// 高度
  final double? height;

  const CircleImageView({
    super.key,
    this.image,
    this.borderColor = const Color(0xFFCCCCCC), // 默认灰色边框
    this.borderWidth = 2,
    this.circleBackgroundColor = Colors.transparent,
    this.placeholderText,
    this.placeholderTextColor = const Color(0xFF999999),
    this.placeholderTextSize = 16,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final size = width ?? height ?? 48; // 默认 48dp

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: circleBackgroundColor,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: ClipOval(child: _buildContent(size)),
    );
  }

  Widget _buildContent(double size) {
    if (image != null) {
      return Image(image: image!, fit: BoxFit.cover);
    } else if (placeholderText != null && placeholderText!.isNotEmpty) {
      // 实现文字绘制逻辑（对齐原项目 Line 39-44, 197-210）
      // 原项目使用 Canvas.drawText() 在圆心绘制文字
      // Flutter 中使用 CustomPainter 实现相同的逻辑
      return CustomPaint(
        painter: _CircleTextPainter(
          text: placeholderText!,
          textColor: placeholderTextColor,
          textSize: placeholderTextSize,
          width: size,
          height: size,
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
  }
}

/// 圆形文字绘制器（对齐原项目 Line 39-44, 197-210）
class _CircleTextPainter extends CustomPainter {
  final String text;
  final Color textColor;
  final double textSize;
  final double width;
  final double height;

  /// 缓存 TextPainter（text/textColor/textSize 为构造参数，可预计算）
  final TextPainter _textPainter;

  /// 缓存居中偏移（lazy 计算以复用 _textPainter，避免重复构造）
  late final Offset _offset = _computeOffset(width, height, _textPainter);

  _CircleTextPainter({
    required this.text,
    required this.textColor,
    required this.textSize,
    required this.width,
    required this.height,
  }) : _textPainter = _createAndLayoutTextPainter(text, textColor, textSize);

  static TextPainter _createAndLayoutTextPainter(
      String text, Color textColor, double textSize) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: textColor,
          fontSize: textSize,
          fontWeight: FontWeight.normal, // 对应原项目 textBold
        ),
      ),
      textAlign: TextAlign
          .center, // 对应原项目 Line 42: textPaint.textAlign = Paint.Align.CENTER
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    return tp;
  }

  static Offset _computeOffset(
      double width, double height, TextPainter textPainter) {
    // 计算居中位置（对齐原项目 Line 203-208）
    final dx = width / 2 - textPainter.width / 2;
    final dy = height / 2 - textPainter.height / 2;
    return Offset(dx, dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 绘制文字（使用缓存的 TextPainter 和 Offset）
    _textPainter.paint(canvas, _offset);
  }

  @override
  bool shouldRepaint(covariant _CircleTextPainter oldDelegate) {
    return oldDelegate.text != text ||
        oldDelegate.textColor != textColor ||
        oldDelegate.textSize != textSize ||
        oldDelegate.width != width ||
        oldDelegate.height != height;
  }
}
