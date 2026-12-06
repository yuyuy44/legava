import 'dart:convert';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/paint_pool.dart';
import 'package:legava/helpers/read/read_image_loader.dart';
import 'package:legava/view_models/read/page/entities/column/base_column.dart';

/// 图片列实体 - 对应原 Android 项目的 ImageColumn.kt
class ImageColumn extends BaseColumn {
  final String imageUrl;
  final String? bookUrl;
  final double? aspectRatio;

  /// 缓存的图片（对应原项目 ImageProvider.getImage 返回的 Bitmap）
  /// Flutter 中图片加载是异步的，需要预加载后才能在 draw 中使用
  ui.Image? _cachedImage;

  ImageColumn({
    super.start = 0.0,
    super.end = 0.0,
    required this.imageUrl,
    this.bookUrl,
    this.aspectRatio,
  });

  /// 真实图片地址：去掉 `{"style":..,"width":..,"click":..}` 参数后缀
  ///
  /// 上游把排版参数拼在 src 后面（`url{"click":"..."}`），加载和预览都要用
  /// 干净地址，否则会把整串当 URL 去请求。
  String get src {
    final index = imageUrl.indexOf('{');
    return index > 0 ? imageUrl.substring(0, index) : imageUrl;
  }

  /// 图片自带的点击链接（对应上游 ImageColumn.click）
  ///
  /// 只在 `clickImgWay == '2'`（兼容处理）时使用。
  String? get click {
    final index = imageUrl.indexOf('{');
    if (index <= 0) return null;
    try {
      final decoded = jsonDecode(imageUrl.substring(index));
      if (decoded is Map && decoded['click'] is String) {
        final value = (decoded['click'] as String).trim();
        return value.isEmpty ? null : value;
      }
    } catch (_) {
      // 后缀不是合法 JSON，当作没有参数
    }
    return null;
  }

  /// 设置缓存的图片（供外部预加载后调用）
  set cachedImage(ui.Image? image) => _cachedImage = image;

  /// 预加载图片（异步）
  ///
  /// Flutter 中图片加载是异步的，实际加载逻辑在 ContentTextView._loadImage 中实现，
  /// 通过 ImageProviderManager.getImage / BookHelp.getImage 获取缓存文件，
  /// 对齐原项目 ImageProvider.getImage 的逻辑。
  /// 此方法保留供外部调用，但实际加载由 ContentTextView 统一管理。
  Future<void> loadImage() async {
    // 图片加载由 ContentTextView._loadImage 统一处理
    // 此处保留方法签名以兼容原项目调用结构
  }

  /// 绘制图片（对应原项目 ImageColumn.draw Line 25-50）
  ///
  /// 原项目同步调用 ImageProvider.getImage 获取 Bitmap 并绘制。
  /// Flutter 中图片加载是异步的，由 ContentTextView._loadImage 预加载到
  /// ContentTextView._imageCache，然后在 _TextPagePainter._drawImageColumn 中绘制。
  /// 此方法保留以兼容 TextLine.draw 的调用链，但实际绘制由 _TextPagePainter 处理。
  @override
  void draw(dynamic view, dynamic canvas) {
    if (canvas is! Canvas) return;

    final height = textLine.height;

    // 优先用外部预加载塞进来的，其次取全局解码缓存
    // （视图层会把当前页的图片预加载进 ReadImageLoader，完成后触发重绘）
    final bitmap =
        _cachedImage ?? ReadImageLoader.cached(src, bookUrl: bookUrl);
    if (bitmap == null) {
      // 还没解码完：这一帧跳过，加载完成后会重绘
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
        PaintPool.imagePaint,
      );
    } catch (e) {
      // 对应原项目: appCtx.toastOnUi(e.localizedMessage)
      // Flutter 中错误处理由 ContentTextView._loadImage 的 onError 回调统一管理
    }
  }
}
