/// 斜角标签视图 - 对应原项目的 BevelLabelView.kt (10.9KB)
///
/// 功能：
/// - 在角落显示斜角标签
/// - 支持 8 种模式（4个角落 × 2种填充方式）
/// - 支持自定义位置、样式和圆角
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/color_utils.dart';

/// 斜角标签模式枚举（对齐原项目 Line 26-33）
enum BevelLabelMode {
  /// 左上角
  leftTop,

  /// 右上角
  rightTop,

  /// 左下角
  leftBottom,

  /// 右下角
  rightBottom,

  /// 左上角铺满
  leftTopFill,

  /// 右上角铺满
  rightTopFill,

  /// 左下角铺满
  leftBottomFill,

  /// 右下角铺满
  rightBottomFill,
}

/// 斜角标签视图（对齐原项目 Line 20-347）
class BevelLabelView extends StatefulWidget {
  /// 标签文本
  final String label;

  /// 模式
  final BevelLabelMode mode;

  /// 背景颜色
  final Color? backgroundColor;

  /// 文本颜色
  final Color? textColor;

  /// 文本大小
  final double textSize;

  /// 标签长度（不铺满时使用）
  final double length;

  /// 圆角半径（铺满时使用）
  final double corner;

  const BevelLabelView({
    super.key,
    required this.label,
    this.mode = BevelLabelMode.rightTop,
    this.backgroundColor,
    this.textColor,
    this.textSize = 11.0,
    this.length = 40.0,
    this.corner = 0.0,
  });

  @override
  State<BevelLabelView> createState() => _BevelLabelViewState();
}

class _BevelLabelViewState extends State<BevelLabelView> {
  @override
  Widget build(BuildContext context) {
    // 对齐原项目: backgroundColor 默认为 accentColor
    final bgColor =
        widget.backgroundColor ?? Color(ThemeConfig.getAccentColor());
    // 对齐原项目 Line 128-134: isColorLight(badgeColor) ? BLACK : WHITE
    // 斜角标签文字颜色需根据背景亮度自动选择，避免亮色主题下白字看不清
    final txtColor =
        widget.textColor ??
        (ColorUtils.isColorLight(bgColor) ? Colors.black : Colors.white);

    return LayoutBuilder(
      builder: (context, constraints) {
        // 确保宽高相等（正方形）
        final size = math.min(constraints.maxWidth, constraints.maxHeight);

        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _BevelLabelPainter(
              label: widget.label,
              mode: widget.mode,
              backgroundColor: bgColor,
              textColor: txtColor,
              textSize: widget.textSize,
              length: widget.length,
              corner: widget.corner,
            ),
          ),
        );
      },
    );
  }
}

/// 斜角标签绘制器
class _BevelLabelPainter extends CustomPainter {
  final String label;
  final BevelLabelMode mode;
  final Color backgroundColor;
  final Color textColor;
  final double textSize;
  final double length;
  final double corner;

  /// 缓存背景画笔（对应原项目 bgPaint 复用）
  final Paint _bgPaint;

  /// 缓存 TextPainter（label/textSize/textColor 为构造参数，可预计算）
  final TextPainter _textPainter;

  _BevelLabelPainter({
    required this.label,
    required this.mode,
    required this.backgroundColor,
    required this.textColor,
    required this.textSize,
    required this.length,
    required this.corner,
  }) : _bgPaint = Paint()
         ..color = backgroundColor
         ..style = PaintingStyle.fill
         ..isAntiAlias = true,
       _textPainter = _createAndLayoutTextPainter(label, textSize, textColor);

  static TextPainter _createAndLayoutTextPainter(
    String label,
    double textSize,
    Color textColor,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(fontSize: textSize, color: textColor),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    return tp;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // 绘制背景和文本
    _drawBackgroundText(canvas, width, height);
  }

  void _drawBackgroundText(Canvas canvas, double width, double height) {
    assert(width == height, 'width must equal to height');

    final path = Path();
    double rotate = 45;
    double x = 0;
    double y = 0;

    switch (mode) {
      case BevelLabelMode.leftTop:
        {
          _getLeftTop(path, width, height, length, 0);
          final m = _leftTopMeasure(width, length);
          x = m.dx;
          y = m.dy;
          rotate = -45;
          break;
        }
      case BevelLabelMode.rightTop:
        {
          _getRightTop(path, width, height, length, 0);
          final m = _rightTopMeasure(width, height, length);
          x = m.dx;
          y = m.dy;
          rotate = 45;
          break;
        }
      case BevelLabelMode.leftBottom:
        {
          _getLeftBottom(path, width, height, length, 0);
          final m = _leftBottomMeasure(width, height, length);
          x = m.dx;
          y = m.dy;
          rotate = 45;
          break;
        }
      case BevelLabelMode.rightBottom:
        {
          _getRightBottom(path, width, height, length, 0);
          final m = _rightBottomMeasure(width, length);
          x = m.dx;
          y = m.dy;
          rotate = -45;
          break;
        }
      case BevelLabelMode.leftTopFill:
        {
          _getLeftTopFill(path, width, height, corner);
          if (corner != 0) {
            canvas.drawPath(path, _bgPaint);
          }
          _getLeftTop(path, width, height, length, corner.toInt());
          final m = _leftTopMeasure(width, length);
          x = m.dx;
          y = m.dy;
          rotate = -45;
          break;
        }
      case BevelLabelMode.rightTopFill:
        {
          _getRightTopFill(path, width, height, corner);
          if (corner != 0) {
            canvas.drawPath(path, _bgPaint);
          }
          _getRightTop(path, width, height, length, corner.toInt());
          final m = _rightTopMeasure(width, height, length);
          x = m.dx;
          y = m.dy;
          rotate = 45;
          break;
        }
      case BevelLabelMode.leftBottomFill:
        {
          _getLeftBottomFill(path, width, height, corner);
          if (corner != 0) {
            canvas.drawPath(path, _bgPaint);
          }
          _getLeftBottom(path, width, height, length, corner.toInt());
          final m = _leftBottomMeasure(width, height, length);
          x = m.dx;
          y = m.dy;
          rotate = 45;
          break;
        }
      case BevelLabelMode.rightBottomFill:
        {
          _getRightBottomFill(path, width, height, corner);
          if (corner != 0) {
            canvas.drawPath(path, _bgPaint);
          }
          _getRightBottom(path, width, height, length, corner.toInt());
          final m = _rightBottomMeasure(width, length);
          x = m.dx;
          y = m.dy;
          rotate = -45;
          break;
        }
    }

    // 绘制背景
    canvas.drawPath(path, _bgPaint);

    // 绘制文本
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(rotate * math.pi / 180);

    // 计算基线位置（对齐原项目 baseLineY = (-(descent + ascent)) / 2）
    final metrics = _textPainter.computeLineMetrics().first;
    final baseLineY = (-(metrics.descent + metrics.ascent)) / 2;
    final offsetX = -_textPainter.width / 2;
    final offsetY = baseLineY;

    _textPainter.paint(canvas, Offset(offsetX, offsetY));
    canvas.restore();
  }

  /// 计算左上角文字位置（对齐原项目 mX/mY）
  Offset _leftTopMeasure(double width, double length) {
    final x = width / 2 - length / 4;
    return Offset(x, x);
  }

  /// 计算右上角文字位置
  Offset _rightTopMeasure(double width, double height, double length) {
    return Offset(width / 2 + length / 4, height / 2 - length / 4);
  }

  /// 计算左下角文字位置
  Offset _leftBottomMeasure(double width, double height, double length) {
    return Offset(width / 2 - length / 4, height / 2 + length / 4);
  }

  /// 计算右下角文字位置
  Offset _rightBottomMeasure(double width, double length) {
    final x = width / 2 + length / 4;
    return Offset(x, x);
  }

  // 左上角铺满
  void _getLeftTopFill(Path path, double width, double height, double corner) {
    if (corner != 0) {
      path.addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(0, 0, width / 2, height / 2),
          topLeft: Radius.circular(corner),
        ),
      );
    } else {
      path.moveTo(0, 0);
      path.lineTo(width, 0);
      path.lineTo(0, height);
      path.close();
    }
  }

  // 左上角不铺满
  void _getLeftTop(
    Path path,
    double width,
    double height,
    double length,
    int corner,
  ) {
    path.moveTo(corner != 0 ? corner.toDouble() : (width - length), 0);
    path.lineTo(width, 0);
    path.lineTo(0, height);
    path.lineTo(0, corner != 0 ? corner.toDouble() : (height - length));
    path.close();
  }

  // 左下角铺满
  void _getLeftBottomFill(
    Path path,
    double width,
    double height,
    double corner,
  ) {
    if (corner != 0) {
      path.addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(0, height / 2, width / 2, height / 2),
          bottomLeft: Radius.circular(corner),
        ),
      );
    } else {
      path.moveTo(0, 0);
      path.lineTo(width, height);
      path.lineTo(0, height);
      path.close();
    }
  }

  // 左下角不铺满
  void _getLeftBottom(
    Path path,
    double width,
    double height,
    double length,
    int corner,
  ) {
    path.moveTo(0, 0);
    path.lineTo(width, height);
    path.lineTo(corner != 0 ? corner.toDouble() : (width - length), height);
    path.lineTo(0, corner != 0 ? (height - corner) : length);
    path.close();
  }

  // 右上角铺满
  void _getRightTopFill(Path path, double width, double height, double corner) {
    if (corner != 0) {
      path.addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(width / 2, 0, width / 2, height / 2),
          topRight: Radius.circular(corner),
        ),
      );
    } else {
      path.moveTo(0, 0);
      path.lineTo(width, 0);
      path.lineTo(width, height);
      path.close();
    }
  }

  // 右上角不铺满
  void _getRightTop(
    Path path,
    double width,
    double height,
    double length,
    int corner,
  ) {
    path.moveTo(0, 0);
    path.lineTo(corner != 0 ? (width - corner) : length, 0);
    path.lineTo(width, corner != 0 ? corner.toDouble() : (height - length));
    path.lineTo(width, height);
    path.close();
  }

  // 右下角铺满
  void _getRightBottomFill(
    Path path,
    double width,
    double height,
    double corner,
  ) {
    if (corner != 0) {
      path.addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(width / 2, height / 2, width / 2, height / 2),
          bottomRight: Radius.circular(corner),
        ),
      );
    } else {
      path.moveTo(width, 0);
      path.lineTo(width, height);
      path.lineTo(0, height);
      path.close();
    }
  }

  // 右下角不铺满
  void _getRightBottom(
    Path path,
    double width,
    double height,
    double length,
    int corner,
  ) {
    path.moveTo(width, 0);
    path.lineTo(width, corner != 0 ? (height - corner) : length);
    path.lineTo(corner != 0 ? (width - corner) : length, height);
    path.lineTo(0, height);
    path.close();
  }

  @override
  bool shouldRepaint(covariant _BevelLabelPainter oldDelegate) {
    return oldDelegate.label != label ||
        oldDelegate.mode != mode ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.textColor != textColor ||
        oldDelegate.textSize != textSize ||
        oldDelegate.length != length ||
        oldDelegate.corner != corner;
  }
}
