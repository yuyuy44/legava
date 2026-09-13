import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/bitmap_utils.dart';

void main() {
  Uint8List bytes(List<int> data) => Uint8List.fromList(data);

  group('BitmapUtils Base64', () {
    test('toBase64 / fromBase64 往返一致', () {
      final data = bytes([1, 2, 3, 4, 5]);
      final encoded = BitmapUtils.toBase64(data);
      expect(BitmapUtils.fromBase64(encoded), data);
    });

    test('空数据往返一致', () {
      final data = bytes([]);
      expect(BitmapUtils.fromBase64(BitmapUtils.toBase64(data)), data);
    });

    test('fromBase64 对非法输入返回 null', () {
      expect(BitmapUtils.fromBase64('!!!not base64!!!'), isNull);
    });
  });

  group('BitmapUtils 对无法解码的数据应保持健壮', () {
    // 真实场景中图片可能损坏，这些用例确保不会抛异常
    final invalid = bytes([0x00, 0x01, 0x02]);

    test('adjustQuality 解码失败时原样返回', () {
      expect(
        BitmapUtils.adjustQuality(invalid, 50),
        invalid,
        reason: '无法解码时应返回原始数据而非抛异常',
      );
    });

    test('convertFormat 解码失败时原样返回', () {
      expect(BitmapUtils.convertFormat(invalid, toPng: true), invalid);
      expect(BitmapUtils.convertFormat(invalid), invalid);
    });

    test('getAspectRatio 解码失败时返回 null', () {
      expect(BitmapUtils.getAspectRatio(invalid), isNull);
    });
  });
}
