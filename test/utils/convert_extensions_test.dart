import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:legado_flutter/utils/convert_extensions.dart';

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

    group('formatFileSize', () {
      test('formats bytes', () {
        expect(ConvertUtils.formatFileSize(500), contains('b'));
      });

      test('formats kilobytes', () {
        expect(ConvertUtils.formatFileSize(1500), contains('kb'));
      });

      test('formats megabytes', () {
        expect(ConvertUtils.formatFileSize(1500000), contains('M'));
      });

      test('formats gigabytes', () {
        expect(ConvertUtils.formatFileSize(1500000000), contains('G'));
      });

      test('zero returns 0', () {
        expect(ConvertUtils.formatFileSize(0), '0');
      });

      test('negative returns 0', () {
        expect(ConvertUtils.formatFileSize(-1), '0');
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
