import 'base_column.dart';

/// 图片列实体 - 对应原 Android 项目的 ImageColumn.kt
class ImageColumn extends BaseColumn {
  final String imageUrl;
  final double? aspectRatio;

  ImageColumn({
    super.start = 0.0,
    super.end = 0.0,
    required this.imageUrl,
    this.aspectRatio,
  });
}
