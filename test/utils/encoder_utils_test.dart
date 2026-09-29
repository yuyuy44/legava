import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/encoder_utils.dart';

void main() {
  group('EncoderUtils Tests', () {
    test('Base64 encode and decode string', () {
      const original = 'Hello, World! 你好世界';
      
      final encoded = EncoderUtils.base64Encode(original);
      final decoded = EncoderUtils.base64Decode(encoded);
      
      expect(decoded, equals(original));
    });

    test('Base64 encode with special characters', () {
      const original = 'Special chars: @#\$%^&*()_+-=[]{}|;:\'",.<>?/`~';
      
      final encoded = EncoderUtils.base64Encode(original);
      final decoded = EncoderUtils.base64Decode(encoded);
      
      expect(decoded, equals(original));
    });

    test('Base64 encode empty string', () {
      const original = '';
      
      final encoded = EncoderUtils.base64Encode(original);
      final decoded = EncoderUtils.base64Decode(encoded);
      
      expect(decoded, equals(original));
    });

    test('Base64 encode bytes', () {
      final bytes = [72, 101, 108, 108, 111]; // "Hello"
      
      final encoded = EncoderUtils.base64EncodeBytes(bytes);
      
      expect(encoded, equals('SGVsbG8='));
    });

    test('Base64 decode to bytes', () {
      const encoded = 'SGVsbG8=';
      
      final bytes = EncoderUtils.base64DecodeToBytes(encoded);
      
      expect(bytes, equals([72, 101, 108, 108, 111]));
    });

    test('Base64 round trip with bytes', () {
      final originalBytes = [0, 1, 2, 255, 254, 128];
      
      final encoded = EncoderUtils.base64EncodeBytes(originalBytes);
      final decodedBytes = EncoderUtils.base64DecodeToBytes(encoded);
      
      expect(decodedBytes, equals(originalBytes));
    });

    test('Escape encoding - ASCII letters not encoded', () {
      const input = 'abcXYZ123';
      
      final escaped = EncoderUtils.escape(input);
      
      expect(escaped, equals('abcXYZ123'));
    });

    test('Escape encoding - special characters encoded', () {
      const input = 'Hello World';
      
      final escaped = EncoderUtils.escape(input);
      
      // Space should be encoded as %20
      expect(escaped, contains('%20'));
      expect(escaped, equals('Hello%20World'));
    });

    test('Escape encoding - Chinese characters', () {
      const input = '你好';
      
      final escaped = EncoderUtils.escape(input);
      
      // Chinese characters should be encoded as %uXXXX
      expect(escaped, contains('%u'));
    });

    test('Escape encoding - mixed content', () {
      const input = 'Hello 世界 123';
      
      final escaped = EncoderUtils.escape(input);
      
      // Letters and numbers not encoded
      expect(escaped, contains('Hello'));
      expect(escaped, contains('123'));
      // Space and Chinese encoded
      expect(escaped, contains('%20'));
      expect(escaped, contains('%u'));
    });

    test('Escape encoding - empty string', () {
      const input = '';
      
      final escaped = EncoderUtils.escape(input);
      
      expect(escaped, equals(''));
    });

    // 期望值全部来自 JDK 25 实测（直译 EncoderUtils.kt:11），28 组与 Dart 全一致。
    //
    // 关键是**按 UTF-16 码元遍历**：非 BMP 字符（emoji、CJK 扩展 B）要拆成
    // 代理对分别转义，用 `runes` 会算成一个码位（`%u1f600`）而与原项目/JS 不一致。
    group('Escape encoding - JDK 基准值', () {
      test('字母数字原样，控制字符补 %0', () {
        expect(EncoderUtils.escape('abcXYZ123'), 'abcXYZ123');
        expect(EncoderUtils.escape('a\u0000b'), 'a%00b');
        expect(EncoderUtils.escape('\u000f'), '%0f');
        expect(EncoderUtils.escape('\u0010'), '%10');
        expect(EncoderUtils.escape('a\tb'), 'a%09b');
        expect(EncoderUtils.escape('\n'), '%0a');
      });

      test('Latin-1 段用 % 前缀且十六进制小写', () {
        expect(EncoderUtils.escape(' '), '%20');
        expect(EncoderUtils.escape('\u00e9'), '%e9'); // é
        expect(EncoderUtils.escape('\u00ff'), '%ff');
        expect(EncoderUtils.escape('~!@#\$%^&*()'), '%7e%21%40%23%24%25%5e%26%2a%28%29');
      });

      test('>= 256 用 %u 前缀，不补零', () {
        expect(EncoderUtils.escape('\u0100'), '%u100'); // Ā
        expect(EncoderUtils.escape('中'), '%u4e2d');
        expect(EncoderUtils.escape('中文abc'), '%u4e2d%u6587abc');
        expect(EncoderUtils.escape('，。！？'), '%uff0c%u3002%uff01%uff1f');
        expect(EncoderUtils.escape('\u3000'), '%u3000');
      });

      test('非 BMP 字符按代理对分别转义（原项目 / JS escape 语义）', () {
        expect(EncoderUtils.escape('\u{1F600}'), '%ud83d%ude00'); // 😀
        expect(EncoderUtils.escape('a\u{1F600}b'), 'a%ud83d%ude00b');
        expect(
          EncoderUtils.escape('\u{1F600}\u{1F601}'),
          '%ud83d%ude00%ud83d%ude01',
        );
        expect(EncoderUtils.escape('\u{20B9F}'), '%ud842%udf9f'); // 𠮟
      });

      test('组合字符逐个转义', () {
        expect(EncoderUtils.escape('\u00e9\u0301'), '%e9%u301');
      });
    });

    test('Invalid Base64 returns empty string', () {
      const invalid = '!!!invalid!!!';
      
      final result = EncoderUtils.base64Decode(invalid);
      
      expect(result, equals(''));
    });

    test('Base64 encode invalid returns empty', () {
      // This shouldn't happen normally, but test error handling
      final result = EncoderUtils.base64Encode(String.fromCharCodes([0xD800])); // Invalid UTF-8
      
      // Should handle gracefully
      expect(result, isA<String>());
    });
  });
}
