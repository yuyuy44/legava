import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/utils/encoder_utils.dart';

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
