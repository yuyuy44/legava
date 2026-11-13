/// 图片信息类 - 对应原项目的 Info.kt (49行)
///
/// 功能：存储图片变换信息（位置、缩放、旋转等）
library;

import 'package:material_ui/material_ui.dart';

/// 图片信息类
class PhotoInfo {
  /// 内部图片在整个界面的位置
  final Rect rect;

  /// 控件在窗口的位置
  final Rect imgRect;

  /// Widget 位置
  final Rect widgetRect;

  /// 基础位置
  final Rect baseRect;

  /// 屏幕中心点
  final Offset screenCenter;

  /// 缩放比例
  final double scale;

  /// 旋转角度
  final double degrees;

  /// 缩放类型
  final BoxFit? scaleType;

  const PhotoInfo({
    required this.rect,
    required this.imgRect,
    required this.widgetRect,
    required this.baseRect,
    required this.screenCenter,
    required this.scale,
    required this.degrees,
    this.scaleType,
  });
}
