/// 阅读页 Paint 对象缓存 - 对应原 Android 项目的 PaintPool.kt
///
/// 原项目使用对象池（BaseSafeObjectPool，容量 8）借还模式复用 Paint 对象。
/// Flutter 的 Paint 是轻量级对象且没有 set() 重置方法，对象池的"重置后归还"
/// 模式难以实现且收益有限。这里采用 Flutter 优化方案：
///
/// - 配置固定的 Paint 改用 static final 常量（最简单安全，避免每帧/每字符重新构造）
/// - 配置可变的 Paint（如 shader 依赖 rect）在使用类中作为实例字段缓存
///
/// 注意：static final Paint 对象是 mutable 的，调用方不得修改其属性
/// （如 color/shader/style），否则会污染全局状态。绘制方法
/// canvas.drawRect/canvas.drawLine 等不会修改 Paint，可安全使用。
/// 需要修改属性的场景应创建新实例或使用实例字段。
library;

import 'package:material_ui/material_ui.dart';

/// 阅读页常用 Paint 缓存（对应原项目 PaintPool）
///
/// 集中管理阅读页文本绘制、选择高亮、选择手柄等场景的 Paint 对象，
/// 避免在高频绘制路径（每字符/每行/每帧）中重复构造 Paint。
class PaintPool {
  PaintPool._();

  // ==================== 选中高亮 Paint ====================

  /// 选中背景 Paint（蓝色 0.3 透明度，fill 样式）
  ///
  /// 用于 TextColumn.selected、TextLine.fastDrawTextLine 中的选中背景。
  /// 对应原项目 TextColumn.draw Line 67-69 的 selectedPaint。
  static final Paint selectedPaint = Paint()
    ..color = Colors.blue.withValues(alpha: 0.3)
    ..style = PaintingStyle.fill;

  // ==================== 下划线 Paint ====================

  /// 下划线 Paint（灰色，strokeWidth 1.0）
  ///
  /// 用于 TextLine.drawUnderline 和墨水屏模式下的朗读/搜索下划线。
  /// 对应原项目 TextLine.drawUnderline Line 218-227。
  static final Paint underlinePaint = Paint()
    ..color = const Color(0xFF666666)
    ..strokeWidth = 1.0;

  // ==================== 选择手柄 Paint ====================

  /// 选择手柄连接线 Paint（蓝色，strokeWidth 2.0，stroke 样式）
  ///
  /// 用于 _SelectionHandlePainter 和 _ContentTextViewPainter 的选择手柄连接线。
  static final Paint handleLinePaint = Paint()
    ..color = Colors.blue
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;

  /// 选择手柄圆形 Paint（蓝色，fill 样式）
  ///
  /// 用于 _SelectionHandlePainter 和 _ContentTextViewPainter 的选择手柄圆心。
  static final Paint handleCirclePaint = Paint()
    ..color = Colors.blue
    ..style = PaintingStyle.fill;

  // ==================== 按钮/段评/图片占位 Paint ====================

  /// 按钮背景 Paint（蓝色 0.2 透明度，fill 样式）
  ///
  /// 用于 _ContentTextViewPainter._drawButtonColumn 的按钮背景。
  static final Paint buttonBgPaint = Paint()
    ..color = Colors.blue.withValues(alpha: 0.2)
    ..style = PaintingStyle.fill;

  /// 按钮边框 Paint（蓝色，stroke 样式，strokeWidth 1.0）
  ///
  /// 用于 _ContentTextViewPainter._drawButtonColumn 的按钮边框。
  static final Paint buttonBorderPaint = Paint()
    ..color = Colors.blue
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;

  /// 段评背景 Paint（橙色 0.2 透明度，fill 样式）
  ///
  /// 用于 _ContentTextViewPainter._drawReviewColumn 的段评背景。
  static final Paint reviewBgPaint = Paint()
    ..color = Colors.orange.withValues(alpha: 0.2)
    ..style = PaintingStyle.fill;

  /// 段评边框 Paint（stroke 样式，strokeWidth 1.0）
  ///
  /// 用于 ReviewColumn.drawToCanvas 的路径边框绘制。
  /// color 字段在每次绘制时由调用方更新（依赖 textColor）。
  static final Paint reviewBorderPaint = Paint()
    ..strokeWidth = 1.0
    ..style = PaintingStyle.stroke;

  /// 图片占位符背景 Paint（灰色 0.3 透明度，fill 样式）
  ///
  /// 用于 _ContentTextViewPainter._drawImageColumn 加载失败时的占位符背景。
  static final Paint imagePlaceholderPaint = Paint()
    ..color = Colors.grey.withValues(alpha: 0.3)
    ..style = PaintingStyle.fill;

  /// 图片绘制 Paint（高质量过滤）
  ///
  /// 用于 _ContentTextViewPainter._drawImageColumn 的图片绘制。
  static final Paint imagePaint = Paint()..filterQuality = FilterQuality.high;
}
