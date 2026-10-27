/// 纯 Dart 二维码解码（三端可用）
///
/// 为什么不用 `mobile_scanner.analyzeImage`：该插件只有 Android / iOS 实现，
/// 桌面端调用直接抛 `MissingPluginException`。这里用 `image`（解码图片）
/// + `zxing2`（纯 Dart 识别）实现，Windows / macOS / Linux / Android / iOS
/// 都能从图片里读二维码，不依赖摄像头与原生插件。
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

/// 从图片字节里识别二维码，识别不到返回 null
///
/// [maxSize] 长边上限：超大图先缩小（识别精度足够，速度更快、内存更省）。
String? decodeQrFromImageBytes(Uint8List bytes, {int maxSize = 1600}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;

  final image = _resizeIfNeeded(decoded, maxSize);
  final source = RGBLuminanceSource(
    image.width,
    image.height,
    _toArgbPixels(image),
  );

  // 先正常识别；失败再试反色（深色底、浅色码的情况）
  for (final luminance in <LuminanceSource>[
    source,
    InvertedLuminanceSource(source),
  ]) {
    try {
      final bitmap = BinaryBitmap(HybridBinarizer(luminance));
      return QRCodeReader().decode(bitmap).text;
    } catch (_) {
      // 换下一种再试
    }
  }
  return null;
}

img.Image _resizeIfNeeded(img.Image image, int maxSize) {
  final longSide = image.width > image.height ? image.width : image.height;
  if (longSide <= maxSize) return image;
  return image.width >= image.height
      ? img.copyResize(image, width: maxSize)
      : img.copyResize(image, height: maxSize);
}

/// `zxing2` 需要 ARGB 整数数组
Int32List _toArgbPixels(img.Image image) {
  final pixels = Int32List(image.width * image.height);
  var i = 0;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final p = image.getPixel(x, y);
      pixels[i++] =
          (p.a.toInt() << 24) |
          (p.r.toInt() << 16) |
          (p.g.toInt() << 8) |
          p.b.toInt();
    }
  }
  return pixels;
}
