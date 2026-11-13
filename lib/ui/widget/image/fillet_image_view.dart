/// 圆角图片视图 - 对应原项目的 FilletImageView.kt (100行)
///
/// 功能：支持四个角独立设置圆角半径
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// 圆角图片视图组件
class FilletImageView extends StatelessWidget {
  /// 图片提供者
  final ImageProvider image;

  /// 通用圆角半径（默认 5dp）
  final double radius;

  /// 左上角圆角半径
  final double? leftTopRadius;

  /// 右上角圆角半径
  final double? rightTopRadius;

  /// 右下角圆角半径
  final double? rightBottomRadius;

  /// 左下角圆角半径
  final double? leftBottomRadius;

  /// 宽度
  final double? width;

  /// 高度
  final double? height;

  /// 填充模式
  final BoxFit fit;

  const FilletImageView({
    super.key,
    required this.image,
    this.radius = 5, // 对齐原项目 Line 27: defaultRadius = 5.dpToPx()
    this.leftTopRadius,
    this.rightTopRadius,
    this.rightBottomRadius,
    this.leftBottomRadius,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    // 计算实际圆角值（对齐原项目 Line 49-60）
    final ltRadius = leftTopRadius ?? radius;
    final rtRadius = rightTopRadius ?? radius;
    final rbRadius = rightBottomRadius ?? radius;
    final lbRadius = leftBottomRadius ?? radius;

    return ClipPath(
      clipper: _FilletClipper(
        leftTopRadius: ltRadius,
        rightTopRadius: rtRadius,
        rightBottomRadius: rbRadius,
        leftBottomRadius: lbRadius,
      ),
      child: SizedBox(
        width: width,
        height: height,
        child: Image(image: image, fit: fit),
      ),
    );
  }
}

/// 圆角裁剪器
class _FilletClipper extends CustomClipper<Path> {
  final double leftTopRadius;
  final double rightTopRadius;
  final double rightBottomRadius;
  final double leftBottomRadius;

  _FilletClipper({
    required this.leftTopRadius,
    required this.rightTopRadius,
    required this.rightBottomRadius,
    required this.leftBottomRadius,
  });

  @override
  Path getClip(Size size) {
    final width = size.width;
    final height = size.height;

    // 判断是否需要裁剪（对齐原项目 Line 72-78）
    final maxLeft = max(leftTopRadius, leftBottomRadius);
    final maxRight = max(rightTopRadius, rightBottomRadius);
    final minWidth = maxLeft + maxRight;
    final maxTop = max(leftTopRadius, rightTopRadius);
    final maxBottom = max(leftBottomRadius, rightBottomRadius);
    final minHeight = maxTop + maxBottom;

    if (width < minWidth || height <= minHeight) {
      // 不需要裁剪，返回完整矩形（对齐原项目 Line 78: height 严格大于才裁剪）
      return Path()..addRect(Rect.fromLTWH(0, 0, width, height));
    }

    // 构建圆角路径（对齐原项目 Line 81-92）
    final path = Path();

    // 左上角
    path.moveTo(leftTopRadius, 0);
    // 右上角
    path.lineTo(width - rightTopRadius, 0);
    path.quadraticBezierTo(width, 0, width, rightTopRadius);
    // 右下角
    path.lineTo(width, height - rightBottomRadius);
    path.quadraticBezierTo(width, height, width - rightBottomRadius, height);
    // 左下角
    path.lineTo(leftBottomRadius, height);
    path.quadraticBezierTo(0, height, 0, height - leftBottomRadius);
    // 回到左上角
    path.lineTo(0, leftTopRadius);
    path.quadraticBezierTo(0, 0, leftTopRadius, 0);

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _FilletClipper oldClipper) {
    return oldClipper.leftTopRadius != leftTopRadius ||
        oldClipper.rightTopRadius != rightTopRadius ||
        oldClipper.rightBottomRadius != rightBottomRadius ||
        oldClipper.leftBottomRadius != leftBottomRadius;
  }
}
