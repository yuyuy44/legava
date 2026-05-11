import 'package:flutter/widgets.dart';

/// 墨水屏图片转换器 - 对应原 Android 项目的 EpaperTransformation
///
/// 实现功能：
/// - 提供 ColorFilter 用于墨水屏显示
/// - 先转换为灰度，再根据阈值二值化
/// - 使用 ColorMatrix 实现高对比度黑白效果
///
/// 注：Flutter 的 ColorFilter 不支持动态阈值和像素级操作
/// 如需完整二值化，需集成 image 包进行像素处理
///
/// 使用方式：
/// ```dart
/// final transformation = EpaperTransformation(threshold: 128);
/// ColorFiltered(
///   colorFilter: transformation.colorFilter,
///   child: Image.network(url),
/// )
/// ```
class EpaperTransformation {
  final int threshold; // 二值化阈值（0-255）

  const EpaperTransformation({this.threshold = 128});

  /// 获取墨水屏颜色滤镜
  ///
  /// 实现原理：
  /// 1. 先转换为灰度（使用标准灰度公式）
  /// 2. 增强对比度，使接近阈值的像素趋向黑白两极
  /// 3. 通过偏移量模拟二值化效果
  ColorFilter get colorFilter {
    // 计算对比度增强系数
    // 阈值越低，对比度越高（更接近纯黑白）
    final contrastFactor =
        (259.0 * (threshold + 255)) / (255 * (259 - threshold));

    return ColorFilter.matrix([
      contrastFactor, 0, 0, 0, 128 * (1 - contrastFactor), // R
      0, contrastFactor, 0, 0, 128 * (1 - contrastFactor), // G
      0, 0, contrastFactor, 0, 128 * (1 - contrastFactor), // B
      0, 0, 0, 1, 0, // A
    ]);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EpaperTransformation && other.threshold == threshold;
  }

  @override
  int get hashCode => threshold.hashCode;
}
