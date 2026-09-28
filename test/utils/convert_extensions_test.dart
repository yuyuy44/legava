import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:legava/utils/convert_extensions.dart';

void main() {
  group('ConvertUtils', () {
    group('toInt', () {
      test('null returns -1', () {
        expect(ConvertUtils.toInt(null), -1);
      });

      test('int returns int', () {
        expect(ConvertUtils.toInt(42), 42);
      });

      test('double truncates to int', () {
        expect(ConvertUtils.toInt(3.7), 3);
      });

      test('string parses to int', () {
        expect(ConvertUtils.toInt('123'), 123);
      });

      test('invalid string returns -1', () {
        expect(ConvertUtils.toInt('abc'), -1);
      });
    });

    group('toIntFromBytes', () {
      test('converts bytes to int (little-endian)', () {
        final bytes = Uint8List.fromList([0x01, 0x00, 0x00, 0x00]);
        expect(ConvertUtils.toIntFromBytes(bytes), 1);
      });

      test('converts larger value', () {
        final bytes = Uint8List.fromList([0xE8, 0x03, 0x00, 0x00]); // 1000
        expect(ConvertUtils.toIntFromBytes(bytes), 1000);
      });
    });

    group('toFloat', () {
      test('null returns -1.0', () {
        expect(ConvertUtils.toFloat(null), -1.0);
      });

      test('double returns double', () {
        expect(ConvertUtils.toFloat(3.14), 3.14);
      });

      test('int converts to double', () {
        expect(ConvertUtils.toFloat(42), 42.0);
      });

      test('string parses to double', () {
        expect(ConvertUtils.toFloat('3.14'), 3.14);
      });
    });

    // 期望值全部来自 JDK 25 实测（直译 ConvertExtensions.kt:87），
    // 226 组（定向 25 + 随机 200）与 Dart 输出全一致。
    //
    // 单位是原项目原文的 `b / kb / M / G / T`（大小写不一致是原文如此），
    // 数字走 DecimalFormat("#,##0.##")：带千位分隔、最多两位小数、末尾 0 不输出。
    group('formatFileSize', () {
      test('非正数返回 0', () {
        expect(ConvertUtils.formatFileSize(0), '0');
        expect(ConvertUtils.formatFileSize(-1), '0');
      });

      test('b：千位分隔 + 无小数', () {
        expect(ConvertUtils.formatFileSize(1), '1 b');
        expect(ConvertUtils.formatFileSize(512), '512 b');
        expect(ConvertUtils.formatFileSize(1023), '1,023 b');
      });

      test('kb：1024 起算，两位小数', () {
        expect(ConvertUtils.formatFileSize(1024), '1 kb');
        expect(ConvertUtils.formatFileSize(1025), '1 kb');
        expect(ConvertUtils.formatFileSize(1500), '1.46 kb');
        expect(ConvertUtils.formatFileSize(10000), '9.77 kb');
        // 1048575 仍落在 kb 档（log10 分档），且超过 1000 有千位分隔
        expect(ConvertUtils.formatFileSize(1048575), '1,024 kb');
      });

      test('M', () {
        expect(ConvertUtils.formatFileSize(1048576), '1 M');
        expect(ConvertUtils.formatFileSize(1500000), '1.43 M');
        expect(ConvertUtils.formatFileSize(123456789), '117.74 M');
        expect(ConvertUtils.formatFileSize(1072693248), '1,023 M');
        expect(ConvertUtils.formatFileSize(1073741823), '1,024 M');
      });

      test('G / T', () {
        expect(ConvertUtils.formatFileSize(1073741824), '1 G');
        expect(ConvertUtils.formatFileSize(1610612736), '1.5 G');
        expect(ConvertUtils.formatFileSize(1099511627776), '1 T');
        expect(ConvertUtils.formatFileSize(3298534883328), '3 T');
      });
    });
  });

  group('IntConvertExtensions', () {
    test('hexString converts to hex', () {
      expect(255.hexString, 'ff');
    });

    test('zero hexString', () {
      expect(0.hexString, '0');
    });
  });
}
