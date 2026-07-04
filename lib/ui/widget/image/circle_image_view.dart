/// 圆形图片视图 - 对应原项目的 CircleImageView.kt (450行)
///
/// 功能：
/// - 显示圆形图片（BitmapShader + drawCircle）
/// - 支持边框（默认无边框：DEFAULT_BORDER_WIDTH=0, DEFAULT_BORDER_COLOR=BLACK）
/// - 支持圆形背景色（默认透明）
/// - 支持占位文字（默认 primaryText 色 #DE000000, 15sp, 非粗体）
/// - 支持禁用圆形变换（isDisableCircularTransformation）
/// - 支持文字粗体（textBold）
library;

import 'package:flutter/material.dart';

/// 圆形图片视图组件
class CircleImageView extends StatelessWidget {
  /// 图片提供者
  final ImageProvider? image;

  /// 边框颜色（对齐原项目 DEFAULT_BORDER_COLOR = Color.BLACK）
  final Color borderColor;

  /// 边框宽度（对齐原项目 DEFAULT_BORDER_WIDTH = 0，默认无边框）
  final double borderWidth;

  /// 圆形背景色（对齐原项目 DEFAULT_CIRCLE_BACKGROUND_COLOR = Color.TRANSPARENT）
  final Color circleBackgroundColor;

  /// 占位文字（对齐原项目 text）
  final String? placeholderText;

  /// 占位文字颜色（对齐原项目 textColor 默认 R.color.primaryText #DE000000）
  final Color placeholderTextColor;

  /// 占位文字大小（对齐原项目 Line 201: 15f.spToPx()，默认 15sp）
  final double placeholderTextSize;

  /// 占位文字是否粗体（对齐原项目 textBold 默认 false）
  final bool textBold;

  /// 是否禁用圆形变换（对齐原项目 isDisableCircularTransformation）
  /// true 时图片按原比例显示，不做圆形裁剪
  final bool isDisableCircularTransformation;

  /// 宽度
  final double? width;

  /// 高度
  final double? height;

  const CircleImageView({
    super.key,
    this.image,
    this.borderColor = Colors.black, // DEFAULT_BORDER_COLOR
    this.borderWidth = 0, // DEFAULT_BORDER_WIDTH
    this.circleBackgroundColor = Colors.transparent,
    this.placeholderText,
    this.placeholderTextColor = const Color(0xDE000000), // primaryText
    this.placeholderTextSize = 15, // 15sp
    this.textBold = false,
    this.isDisableCircularTransformation = false,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final size = width ?? height ?? 48; // 默认 48dp

    final content = _buildContent(size);

    if (isDisableCircularTransformation) {
      // 对齐原项目 Line 164-167: 禁用圆形变换时直接绘制原图
      return SizedBox(
        width: size,
        height: size,
        child: content,
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: circleBackgroundColor,
        shape: BoxShape.circle,
        // 对齐原项目 Line 186-193: 仅在 borderWidth > 0 时绘制边框
        border: borderWidth > 0
            ? Border.all(color: borderColor, width: borderWidth)
            : null,
      ),
      child: ClipOval(child: content),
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
          textBold: textBold,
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
  final bool textBold;
  final double width;
  final double height;

  /// 缓存 TextPainter（text/textColor/textSize/textBold 为构造参数，可预计算）
  final TextPainter _textPainter;

  /// 缓存居中偏移（lazy 计算以复用 _textPainter，避免重复构造）
  late final Offset _offset = _computeOffset(width, height, _textPainter);

  _CircleTextPainter({
    required this.text,
    required this.textColor,
    required this.textSize,
    required this.textBold,
    required this.width,
    required this.height,
  }) : _textPainter = _createAndLayoutTextPainter(
          text,
          textColor,
          textSize,
          textBold,
        );

  static TextPainter _createAndLayoutTextPainter(
    String text,
    Color textColor,
    double textSize,
    bool textBold,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: textColor,
          fontSize: textSize,
          // 对应原项目 Line 200: textPaint.isFakeBoldText = textBold
          fontWeight: textBold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      // 对应原项目 Line 42: textPaint.textAlign = Paint.Align.CENTER
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    return tp;
  }

  static Offset _computeOffset(
      double width, double height, TextPainter textPainter) {
    // 计算居中位置（对齐原项目 Line 203-208）
    // 原项目使用 (height * 0.5 + (fm.bottom - fm.top) * 0.5 - fm.bottom) 作为 y
    // 等价于：垂直居中基线偏移 = height/2 + (textHeight/2 - descent)
    // Flutter 中 TextPainter.paint 接受左上角坐标，所以用 height/2 - textHeight/2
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
        oldDelegate.textBold != textBold ||
        oldDelegate.width != width ||
        oldDelegate.height != height;
  }
}
