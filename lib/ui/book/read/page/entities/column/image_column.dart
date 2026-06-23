import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'base_column.dart';

/// 图片列实体 - 对应原 Android 项目的 ImageColumn.kt
class ImageColumn extends BaseColumn {
  final String imageUrl;
  final double? aspectRatio;

  /// 缓存的图片（对应原项目 ImageProvider.getImage 返回的 Bitmap）
  /// Flutter 中图片加载是异步的，需要预加载后才能在 draw 中使用
  ui.Image? _cachedImage;

  ImageColumn({
    super.start = 0.0,
    super.end = 0.0,
    required this.imageUrl,
    this.aspectRatio,
  });

  /// 对应原项目的 src 字段
  String get src => imageUrl;

  /// 设置缓存的图片（供外部预加载后调用）
  set cachedImage(ui.Image? image) => _cachedImage = image;

  /// 预加载图片（异步）
  /// 在排版完成后、绘制前调用
  // TODO: [ImageProvider] 实现异步图片加载并缓存到 _cachedImage
  // 对应原项目: val bitmap = ImageProvider.getImage(book, src, width, height)
  // Flutter 中 ImageProviderManager.getImage 返回 Future<ImageProvider>
  // 需要解析 ImageProvider 获取 ui.Image 并缓存到 _cachedImage
  Future<void> loadImage() async {
    // TODO: [ImageProvider] 调用 ImageProviderManager.getImage 获取图片
    // 解析 ImageProvider 获取 ui.Image 并赋值给 _cachedImage
  }

  /// 绘制图片（对应原项目 ImageColumn.draw Line 25-50）
  ///
  /// 获取书籍、计算高度、加载图片、计算绘制区域、绘制图片、异常处理
  @override
  void draw(dynamic view, dynamic canvas) {
    if (canvas is! Canvas) return;

    // 对应原项目: val book = ReadBook.book ?: return
    // TODO: [ReadBook] 获取当前书籍，用于图片加载
    // 在 Flutter 中图片加载是异步的，已在 loadImage 中处理

    // 对应原项目: val height = textLine.height
    final height = textLine.height;

    // 对应原项目: val bitmap = ImageProvider.getImage(...)
    final bitmap = _cachedImage;
    if (bitmap == null) {
      // TODO: [ImageProvider] 图片未加载，触发异步加载
      return;
    }

    // 对应原项目: 计算绘制区域
    // 如果是图片行，使用完整区域；否则按图片比例居中
    final rectF = textLine.isImage
        ? Rect.fromLTWH(start, 0.0, end - start, height)
        : (() {
            // 以宽度为基准保持图片的原始比例叠加
            // 当 div 为负数时，允许高度比字符更高
            final h = (end - start) / bitmap.width * bitmap.height;
            final div = (height - h) / 2;
            return Rect.fromLTWH(start, div, end - start, height - div);
          })();

    // 对应原项目: canvas.drawBitmap(bitmap, null, rectF, view.imagePaint)
    try {
      canvas.drawImageRect(
        bitmap,
        Rect.fromLTWH(
          0.0,
          0.0,
          bitmap.width.toDouble(),
          bitmap.height.toDouble(),
        ),
        rectF,
        Paint(),
      );
    } catch (e) {
      // 对应原项目: appCtx.toastOnUi(e.localizedMessage)
      // TODO: [toastOnUi] 错误提示
    }
  }
}
