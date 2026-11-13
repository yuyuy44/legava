/// 照片查看器 - 对应原项目的 PhotoView.kt (约1200行)
///
/// 功能：
/// - 图片缩放和拖拽
/// - 双击缩放
/// - 手势支持
/// - 多图浏览
/// - 图片缓存
/// - 边界回弹
///
/// 使用 extended_image: ^10.0.1 实现（替代老旧的 photo_view）
library;

import 'package:material_ui/material_ui.dart';
import 'package:extended_image/extended_image.dart';
import 'package:legava/utils/app_i18n.dart';

/// 照片查看器组件
class PhotoView extends StatelessWidget {
  /// 图片 URL
  final String imageUrl;

  /// 直接传入的 ImageProvider（支持 file/data/network 等所有来源）
  ///
  /// 传入时优先使用，[imageUrl] 仅作占位。
  final ImageProvider? image;

  /// 单击回调（对应上游 07/27 单击关闭）
  final VoidCallback? onTap;

  /// 最小缩放比例
  final double minScale;

  /// 最大缩放比例
  final double maxScale;

  /// 是否启用拖拽
  final bool panEnabled;

  /// 边界边距
  final EdgeInsets boundaryMargin;

  const PhotoView({
    super.key,
    required this.imageUrl,
    this.image,
    this.onTap,
    // 对齐原项目 PhotoView.kt: mScale 默认 1.0f（最小为 1），MAX_SCALE = 2.5f
    this.minScale = 1.0,
    this.maxScale = 2.5,
    this.panEnabled = true,
    this.boundaryMargin = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    final content = _buildWithExtendedImage();
    // 单击关闭：extended_image 只接管双击/缩放/拖拽，单击由外层手势处理。
    if (onTap == null) return content;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: content,
    );
  }

  /// 使用 extended_image 构建（完整实现）
  Widget _buildWithExtendedImage() {
    final provider = image;
    if (provider != null) {
      return ExtendedImage(
        image: provider,
        fit: BoxFit.contain,
        mode: ExtendedImageMode.gesture, // 启用手势模式
        initGestureConfigHandler: (state) {
          return GestureConfig(
            minScale: minScale,
            maxScale: maxScale,
            animationMinScale: minScale * 0.8,
            animationMaxScale: maxScale * 1.2,
          );
        },
        loadStateChanged: _buildLoadState,
      );
    }
    return ExtendedImage.network(
      imageUrl,
      mode: ExtendedImageMode.gesture, // 启用手势模式
      initGestureConfigHandler: (state) {
        return GestureConfig(
          minScale: minScale,
          maxScale: maxScale,
          animationMinScale: minScale * 0.8,
          animationMaxScale: maxScale * 1.2,
        );
      },
      loadStateChanged: _buildLoadState,
    );
  }

  Widget? _buildLoadState(ExtendedImageState state) {
    switch (state.extendedImageLoadState) {
      case LoadState.loading:
        return const Center(child: CircularProgressIndicator());
      case LoadState.completed:
        return state.completedWidget;
      case LoadState.failed:
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text(AppI18n.t('load_failed')),
            ],
          ),
        );
    }
  }
}
