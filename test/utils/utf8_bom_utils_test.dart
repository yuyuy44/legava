import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/utf8_bom_utils.dart';

void main() {
  Uint8List bytes(List<int> data) => Uint8List.fromList(data);
  const bom = [0xEF, 0xBB, 0xBF];

  group('Utf8BomUtils', () {
    test('BOM 常量为 EF BB BF', () {
      expect(Utf8BomUtils.utf8Bom, bom);
    });

    group('hasUTF8BOM', () {
      test('包含 BOM 时返回 true', () {
        expect(
          Utf8BomUtils.hasUTF8BOM(bytes([...bom, 0x41])),
          isTrue,
        );
      });

      test('不含 BOM 时返回 false', () {
        expect(Utf8BomUtils.hasUTF8BOM(bytes([0x41, 0x42, 0x43])), isFalse);
      });

      test('数据短于 3 字节时返回 false', () {
        expect(Utf8BomUtils.hasUTF8BOM(bytes([0xEF, 0xBB])), isFalse);
        expect(Utf8BomUtils.hasUTF8BOM(bytes([])), isFalse);
      });
    });

    group('removeUTF8BOM', () {
      test('移除头部 3 字节 BOM', () {
        final result = Utf8BomUtils.removeUTF8BOM(bytes([...bom, 0x41, 0x42]));
        expect(result, [0x41, 0x42]);
      });

      test('无 BOM 时原样返回', () {
        final result = Utf8BomUtils.removeUTF8BOM(bytes([0x41, 0x42, 0x43]));
        expect(result, [0x41, 0x42, 0x43]);
      });

      test('数据短于 3 字节时原样返回', () {
        expect(Utf8BomUtils.removeUTF8BOM(bytes([0x41])), [0x41]);
        expect(Utf8BomUtils.removeUTF8BOM(bytes([])), isEmpty);
      });

      test('仅部分匹配 BOM 时不移除', () {
        // 前两字节匹配，第三字节不符——不应被误判为 BOM
        final data = bytes([0xEF, 0xBB, 0x00, 0x41]);
        expect(Utf8BomUtils.removeUTF8BOM(data), [0xEF, 0xBB, 0x00, 0x41]);
      });
    });

    group('addUTF8BOM', () {
      test('在头部加入 BOM 且保留原数据', () {
        final result = Utf8BomUtils.addUTF8BOM(bytes([0x41, 0x42]));
        expect(result.length, 5);
        expect(result.sublist(0, 3), bom);
        expect(result.sublist(3), [0x41, 0x42]);
      });

      test('对空数据也能正确添加', () {
        final result = Utf8BomUtils.addUTF8BOM(bytes([]));
        expect(result.length, 3);
        expect(result, bom);
      });

      test('add 后再 remove 可还原原始数据', () {
        final original = bytes([0x41, 0x42, 0x43]);
        final withBom = Utf8BomUtils.addUTF8BOM(original);
        expect(Utf8BomUtils.hasUTF8BOM(withBom), isTrue);
        expect(Utf8BomUtils.removeUTF8BOM(withBom), original);
      });
    });
  });
}
