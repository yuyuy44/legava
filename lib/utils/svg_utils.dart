/// SVG 工具类 - 对应原项目的 utils/SvgUtils.kt
///
/// 原项目使用 com.caverock.androidsvg.SVG 库解析和渲染 SVG。
/// Flutter 中使用 flutter_svg 解析 SVG 并配合 PictureRecorder + Canvas 渲染到图片。
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:xml/xml.dart';

/// SVG 尺寸信息（对应原项目 android.util.Size）
class SvgSize {
  /// 宽度
  final int width;

  /// 高度
  final int height;

  const SvgSize(this.width, this.height);

  @override
  String toString() => 'SvgSize($width, $height)';
}

/// SVG 工具类
///
/// 对应原项目: io.legado.app.utils.SvgUtils
class SvgUtils {
  /// 从 SVG 文件创建图片（PNG 字节数据）
  ///
  /// 对应原项目: SvgUtils.createBitmap(filePath, width, height)
  ///
  /// [filePath] SVG 文件路径
  /// [width] 目标宽度
  /// [height] 目标高度（可选，与原项目一致）
  ///
  /// 返回: PNG 格式的字节数据，失败返回 null
  static Future<Uint8List?> createImage(
    String filePath,
    int width, [
    int? height,
  ]) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        return null;
      }
      final bytes = await file.readAsBytes();
      return await createImageFromBytes(Uint8List.fromList(bytes), width, height);
    } catch (e) {
      debugPrint('SvgUtils: 创建图片失败: $e');
      return null;
    }
  }

  /// 从字节数组创建 SVG 图片（PNG 字节数据）
  ///
  /// 对应原项目: SvgUtils.createBitmap(inputStream, width, height)
  ///
  /// [bytes] SVG 文件字节数据
  /// [width] 目标宽度
  /// [height] 目标高度（可选）
  ///
  /// 返回: PNG 格式的字节数据，失败返回 null
  static Future<Uint8List?> createImageFromBytes(
    Uint8List bytes,
    int width, [
    int? height,
  ]) async {
    try {
      final size = getSizeFromBytes(bytes);
      if (size == null) {
        return null;
      }

      // 计算缩放比例（对应原项目 createBitmap 中的 ratio 逻辑）
      // 如果超出指定大小，则缩小相应的比例
      final wRatio = width > 0 ? size.width / width : -1.0;
      final hRatio = (height != null && height > 0) ? size.height / height : -1.0;

      double ratio;
      if (wRatio > 1 && hRatio > 1) {
        ratio = wRatio > hRatio ? wRatio : hRatio;
      } else if (wRatio > 1) {
        ratio = wRatio;
      } else if (hRatio > 1) {
        ratio = hRatio;
      } else {
        ratio = 1;
      }

      final bitmapWidth = (size.width / ratio).round();
      final bitmapHeight = (size.height / ratio).round();

      // 使用 flutter_svg 解析 SVG 并渲染到图片
      // 对应原项目: com.caverock.androidsvg.SVG.renderToCanvas(Canvas(bitmap))
      final pictureInfo = await vg.loadPicture(
        SvgBytesLoader(bytes),
        null,
        onError: (e, stackTrace) =>
            debugPrint('SvgUtils: SVG 解析失败: $e\n$stackTrace'),
      );

      // 使用 PictureRecorder + Canvas 绘制 SVG 到指定尺寸
      final pictureRecorder = ui.PictureRecorder();
      final canvas = ui.Canvas(pictureRecorder);
      canvas.scale(
        bitmapWidth / pictureInfo.size.width,
        bitmapHeight / pictureInfo.size.height,
      );
      canvas.drawPicture(pictureInfo.picture);
      final picture = pictureRecorder.endRecording();

      // 转换为 ui.Image 再编码为 PNG 字节
      final image = await picture.toImage(bitmapWidth, bitmapHeight);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

      // 释放资源
      pictureInfo.picture.dispose();
      picture.dispose();
      image.dispose();

      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('SvgUtils: 从字节数组创建图片失败: $e');
      return null;
    }
  }

  /// 获取 SVG 图片尺寸
  ///
  /// 对应原项目: SvgUtils.getSize(filePath)
  ///
  /// [filePath] SVG 文件路径
  ///
  /// 返回: SVG 尺寸，失败返回 null
  static Future<SvgSize?> getSize(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        return null;
      }
      final bytes = await file.readAsBytes();
      return getSizeFromBytes(Uint8List.fromList(bytes));
    } catch (e) {
      debugPrint('SvgUtils: 获取尺寸失败: $e');
      return null;
    }
  }

  /// 从字节数组获取 SVG 尺寸
  ///
  /// 对应原项目: SvgUtils.getSize(inputStream)
  ///
  /// [bytes] SVG 文件字节数据
  ///
  /// 返回: SVG 尺寸，失败返回 null
  static SvgSize? getSizeFromBytes(Uint8List bytes) {
    try {
      // 过滤空字节（处理 UTF-16 等编码情况，与 book_help.dart 中 _checkSvg 一致）
      final content = String.fromCharCodes(bytes.where((b) => b > 0));
      final document = XmlDocument.parse(content);

      // 查找 svg 元素
      final svgElements = document.findAllElements('svg');
      if (svgElements.isEmpty) {
        return null;
      }
      final svgElement = svgElements.first;

      int? width;
      int? height;

      // 1. 优先从 width/height 属性获取（对应原项目 svg.documentWidth/documentHeight）
      final widthAttr = svgElement.getAttribute('width');
      final heightAttr = svgElement.getAttribute('height');

      if (widthAttr != null) {
        width = _parseSvgDimension(widthAttr);
      }
      if (heightAttr != null) {
        height = _parseSvgDimension(heightAttr);
      }

      // 2. 如果 width/height 无效，从 viewBox 获取
      //    （对应原项目 svg.documentViewBox.right - left / bottom - top）
      if (width == null || width <= 0 || height == null || height <= 0) {
        final viewBoxAttr = svgElement.getAttribute('viewBox');
        if (viewBoxAttr != null) {
          final parts = viewBoxAttr.split(RegExp(r'[\s,]+'));
          if (parts.length >= 4) {
            final vbWidth = double.tryParse(parts[2]);
            final vbHeight = double.tryParse(parts[3]);
            if (width == null || width <= 0) {
              width = vbWidth?.toInt();
            }
            if (height == null || height <= 0) {
              height = vbHeight?.toInt();
            }
          }
        }
      }

      if (width == null || width <= 0 || height == null || height <= 0) {
        return null;
      }

      return SvgSize(width, height);
    } catch (e) {
      debugPrint('SvgUtils: 从字节数组获取尺寸失败: $e');
      return null;
    }
  }

  /// 解析 SVG 尺寸属性值（支持 "100", "100px", "100pt", "100%" 等格式）
  ///
  /// 对应原项目 SVG.getFromInputStream 内部的尺寸解析逻辑
  static int? _parseSvgDimension(String value) {
    // 移除单位后缀（px, pt, em, %, mm, cm, in 等），仅保留数字和小数点
    final cleaned = value.replaceAll(RegExp(r'[^\d.\-]'), '');
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed <= 0) {
      return null;
    }
    return parsed.toInt();
  }
}
