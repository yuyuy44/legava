import 'package:flutter/widgets.dart';

/// 灰度图片转换器 - 对应原 Android 项目的 GrayscaleTransformation
///
/// 实现功能：
/// - 提供 ColorFilter 用于灰度显示
/// - 使用 ColorMatrix 实现灰度公式：Gray = 0.299*R + 0.587*G + 0.114*B
///   对齐原项目 GrayscaleTransformation.kt:29-34 的 NTSC 标准系数
///
/// 使用方式：
/// ```dart
/// ColorFiltered(
///   colorFilter: GrayscaleTransformation.colorFilter,
///   child: Image.network(url),
/// )
/// ```
class GrayscaleTransformation {
  const GrayscaleTransformation();

  /// 获取灰度颜色滤镜（对应原项目 ColorMatrix 实现）
  /// 对齐原项目 NTSC 标准: 0.299/0.587/0.114
  static const ColorFilter colorFilter = ColorFilter.matrix([
    0.299, 0.587, 0.114, 0, 0, // R
    0.299, 0.587, 0.114, 0, 0, // G
    0.299, 0.587, 0.114, 0, 0, // B
    0, 0, 0, 1, 0, // A
  ]);
}
