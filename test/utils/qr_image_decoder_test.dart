import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:legava/utils/qr_image_decoder.dart';
import 'package:zxing2/qrcode.dart';

/// 纯 Dart 二维码解码（三端选图扫码的基础）
///
/// 用 zxing2 自己生成一张二维码图片，再交给解码器还原，
/// 验证「图片 → 文本」这条链路不依赖任何原生插件
/// （mobile_scanner 只有 Android / iOS，桌面端必须走这里）。
void main() {
  /// 把编码矩阵画成图片（每个模块放大 8 像素，四周留 4 模块静区）
  Uint8List encodeQrPng(String content) {
    final qr = Encoder.encode(content, ErrorCorrectionLevel.l);
    final matrix = qr.matrix!;
    const scale = 8;
    const quiet = 4;
    final size = (matrix.width + quiet * 2) * scale;

    final image = img.Image(width: size, height: size);
    img.fill(image, color: img.ColorRgb8(255, 255, 255));
    for (var y = 0; y < matrix.height; y++) {
      for (var x = 0; x < matrix.width; x++) {
        if (matrix.get(x, y) != 1) continue;
        final left = (x + quiet) * scale;
        final top = (y + quiet) * scale;
        img.fillRect(
          image,
          x1: left,
          y1: top,
          x2: left + scale - 1,
          y2: top + scale - 1,
          color: img.ColorRgb8(0, 0, 0),
        );
      }
    }
    return Uint8List.fromList(img.encodePng(image));
  }

  test('图片 → 二维码文本（纯 Dart 往返）', () {
    final png = encodeQrPng('https://example.com/legava');
    expect(decodeQrFromImageBytes(png), 'https://example.com/legava');
  });

  test('带参数的 URL 同样可解码', () {
    // 注：zxing2 的编码器只支持 ISO-8859-1，中文需 ECI，这里用实际会扫到的 URL
    final png = encodeQrPng('https://example.com/s?q=legava&t=1');
    expect(decodeQrFromImageBytes(png), 'https://example.com/s?q=legava&t=1');
  });

  test('不是二维码的图片返回 null（不抛异常）', () {
    final blank = img.Image(width: 64, height: 64);
    img.fill(blank, color: img.ColorRgb8(255, 255, 255));
    final bytes = Uint8List.fromList(img.encodePng(blank));
    expect(decodeQrFromImageBytes(bytes), isNull);
  });

  test('非法字节返回 null', () {
    expect(decodeQrFromImageBytes(Uint8List.fromList([1, 2, 3])), isNull);
  });
}
