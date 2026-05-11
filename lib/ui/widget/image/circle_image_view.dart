/// 圆形图片视图 - 对应原项目的 CircleImageView.kt (450行)
///
/// 功能：
/// - 显示圆形图片
/// - 支持边框
/// - 支持背景色
/// - 支持占位文字
///
/// TODO：完整实现需要 450 行代码，当前为框架版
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
      child: ClipOval(child: _buildContent()),
    );
  }

  Widget _buildContent() {
    if (image != null) {
      return Image(image: image!, fit: BoxFit.cover);
    } else if (placeholderText != null) {
      // TODO: 实现文字绘制逻辑（原项目 Line 39-44, 200-250）
      return Center(
        child: Text(
          placeholderText!,
          style: TextStyle(
            color: placeholderTextColor,
            fontSize: placeholderTextSize,
          ),
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
  }
}
