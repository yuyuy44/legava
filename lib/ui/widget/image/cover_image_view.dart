/// 封面图片视图 - 对应原项目的 CoverImageView.kt (255行)
///
/// 功能：
/// - 显示书籍封面
/// - 支持圆角
/// - 支持占位图（使用 BookCover.defaultDrawable）
/// - 支持加载失败显示（使用 R.drawable.image_loading_error）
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
    // 实现 BookCover.defaultDrawable（对齐原项目 Line 26, 78）
    // 原项目默认使用 R.drawable.image_cover_default
    if (placeholder != null) {
      return Image(image: placeholder!, fit: fit);
    }
    // 使用 assets 中的默认封面图片
    return Image.asset(
      'assets/image_cover_default.jpg',
      fit: fit,
      errorBuilder: (context, error, stackTrace) {
        // 如果图片加载失败，回退到灰色背景 + 图标
        return Container(
          color: Colors.grey[200],
          child: const Icon(Icons.book, size: 48, color: Colors.grey),
        );
      },
    );
  }

  Widget _buildError() {
    // 实现 R.drawable.image_loading_error（对齐原项目 Line 54）
    if (errorImage != null) {
      return Image(image: errorImage!, fit: fit);
    }
    // 使用 assets 中的错误图片
    return Image.asset(
      'assets/image_loading_error.png',
      fit: fit,
      errorBuilder: (context, error, stackTrace) {
        // 如果图片加载失败，回退到灰色背景 + 图标
        return Container(
          color: Colors.grey[300],
          child: const Icon(Icons.error_outline, size: 48, color: Colors.grey),
        );
      },
    );
  }
}
