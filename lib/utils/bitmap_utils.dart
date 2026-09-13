import 'dart:convert';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Bitmap/图片处理工具类 - 对应原 Android 项目的 BitmapUtils.kt
///
/// 提供图片转换、缩放、格式转换等功能
class BitmapUtils {
  /// 安全解码图片
  ///
  /// `image` 包对部分畸形数据（如被截断的字节流）会**抛出异常**而不是返回 null
  /// （例如 PSD 解码器在读取文件头时会越界）。这里统一捕获，
  /// 保证损坏或尚未解密的图片字节不会让调用方崩溃。
  static img.Image? _decode(Uint8List imageData) {
    try {
      return img.decodeImage(imageData);
    } catch (_) {
      return null;
    }
  }

  /// 将图片数据转换为 Base64 字符串
  static String toBase64(Uint8List imageData) {
    return base64Encode(imageData);
  }

  /// 从 Base64 字符串解码为图片数据
  static Uint8List? fromBase64(String base64String) {
    try {
      return base64Decode(base64String);
    } catch (e) {
      return null;
    }
  }

  /// 调整图片质量
  static Uint8List adjustQuality(Uint8List imageData, int quality) {
    final image = _decode(imageData);
    if (image == null) return imageData;

    // quality 范围 0-100
    final clampedQuality = quality.clamp(0, 100);
    return Uint8List.fromList(img.encodeJpg(image, quality: clampedQuality));
  }

  /// 转换图片格式（JPEG -> PNG 等）
  static Uint8List convertFormat(Uint8List imageData, {bool toPng = false}) {
    final image = _decode(imageData);
    if (image == null) return imageData;

    if (toPng) {
      return Uint8List.fromList(img.encodePng(image));
    } else {
      return Uint8List.fromList(img.encodeJpg(image));
    }
  }

  /// 计算图片宽高比
  static double? getAspectRatio(Uint8List imageData) {
    final image = _decode(imageData);
    if (image == null) return null;

    return image.width / image.height;
  }

  /// 判断是否为正方形图片
  static bool isSquare(Uint8List imageData) {
    final ratio = getAspectRatio(imageData);
    return ratio != null && (ratio - 1.0).abs() < 0.01;
  }

  /// 判断是否为横向图片（宽 > 高）
  static bool isLandscape(Uint8List imageData) {
    final ratio = getAspectRatio(imageData);
    return ratio != null && ratio > 1.0;
  }

  /// 判断是否为纵向图片（高 > 宽）
  static bool isPortrait(Uint8List imageData) {
    final ratio = getAspectRatio(imageData);
    return ratio != null && ratio < 1.0;
  }

  /// 获取图片主要颜色（完全对齐原项目）
  ///
  /// 原项目逻辑：
  /// - 采样底部 30% 区域的 3000 个像素点（100x30）
  /// - 计算 RGB 平均值
  /// - 每个通道 +3 偏移（避免过暗）
  static int? getDominantColor(Uint8List imageData) {
    final image = _decode(imageData);
    if (image == null) return null;

    final width = image.width;
    final height = image.height;

    var pixelSumRed = 0;
    var pixelSumGreen = 0;
    var pixelSumBlue = 0;

    // 采样底部 30% 区域（与原项目一致：i: 0-99, j: 70-99）
    for (int i = 0; i <= 99; i++) {
      for (int j = 70; j <= 99; j++) {
        final x = (i * width / 100).round();
        final y = (j * height / 100).round();

        final pixel = image.getPixel(x, y);
        pixelSumRed += pixel.r.toInt();
        pixelSumGreen += pixel.g.toInt();
        pixelSumBlue += pixel.b.toInt();
      }
    }

    // 计算平均值（3000个像素点）
    final averagePixelRed = pixelSumRed ~/ 3000;
    final averagePixelGreen = pixelSumGreen ~/ 3000;
    final averagePixelBlue = pixelSumBlue ~/ 3000;

    // 每个通道 +3 偏移（与原项目一致）
    final r = (averagePixelRed + 3).clamp(0, 255);
    final g = (averagePixelGreen + 3).clamp(0, 255);
    final b = (averagePixelBlue + 3).clamp(0, 255);

    return r << 16 | g << 8 | b;
  }
}
