/// 封面图片视图 - 对应原项目的 CoverImageView.kt (255行)
///
/// 功能：
/// - 显示书籍封面
/// - 支持圆角
/// - 支持占位图
/// - 支持加载失败显示
///
/// TODO：完整实现需要 255 行代码，当前为框架版
library;

import 'package:flutter/material.dart';

/// 封面图片视图组件
class CoverImageView extends StatelessWidget {
  /// 图片 URL
  final String? imageUrl;

  /// 占位图片
  final ImageProvider? placeholder;

  /// 错误图片
  final ImageProvider? errorImage;

  /// 圆角半径
  final double radius;

  /// 宽度
  final double? width;

  /// 高度
  final double? height;

  /// 填充模式
  final BoxFit fit;

  const CoverImageView({
    super.key,
    this.imageUrl,
    this.placeholder,
    this.errorImage,
    this.radius = 4,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: width, height: height, child: _buildImage()),
    );
  }

  Widget _buildImage() {
    if (imageUrl == null || imageUrl!.isEmpty) {
      return _buildPlaceholder();
    }

    return Image.network(
      imageUrl!,
      fit: fit,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return _buildPlaceholder();
      },
      errorBuilder: (context, error, stackTrace) {
        return _buildError();
      },
    );
  }

  Widget _buildPlaceholder() {
    // TODO: 实现 BookCover.defaultDrawable（原项目 Line 26）
    if (placeholder != null) {
      return Image(image: placeholder!, fit: fit);
    }
    return Container(
      color: Colors.grey[200],
      child: const Icon(Icons.book, size: 48, color: Colors.grey),
    );
  }

  Widget _buildError() {
    // TODO: 实现 R.drawable.image_loading_error（原项目 Line 54）
    if (errorImage != null) {
      return Image(image: errorImage!, fit: fit);
    }
    return Container(
      color: Colors.grey[300],
      child: const Icon(Icons.error_outline, size: 48, color: Colors.grey),
    );
  }
}
