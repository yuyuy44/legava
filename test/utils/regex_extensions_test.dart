import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/utils/regex_extensions.dart';

void main() {
  group('RegexExtensions ID Card Validation Tests', () {
    test('Valid ID card with check code X', () {
      // 使用算法计算出的正确身份证号
      // 34052419800101001X 是网上常见的示例
      expect(RegexExtensions.isValidIdCard('34052419800101001X'), isTrue);
      expect(RegexExtensions.isValidIdCard('34052419800101001x'), isTrue); // 小写 x 也应该通过
    });

    test('Invalid ID card with wrong check code', () {
      // 错误的校验位（将 X 改为 1）
      expect(RegexExtensions.isValidIdCard('340524198001010011'), isFalse);
    });

    test('Invalid ID card format (too short)', () {
      expect(RegexExtensions.isValidIdCard('123456'), isFalse);
      expect(RegexExtensions.isValidIdCard('123456789012345'), isFalse); // 15位
    });

    test('Invalid ID card format (too long)', () {
      expect(RegexExtensions.isValidIdCard('1234567890123456789'), isFalse);
    });

    test('Invalid ID card with letters in first 17 digits', () {
      expect(RegexExtensions.isValidIdCard('34052A19800101001X'), isFalse);
    });

    test('String extension isValidIdCard', () {
      expect('34052419800101001X'.isValidIdCard, isTrue);
      expect('340524198001010011'.isValidIdCard, isFalse);
    });

    test('Edge cases', () {
      // 空字符串
      expect(RegexExtensions.isValidIdCard(''), isFalse);
      
      // 全零
      expect(RegexExtensions.isValidIdCard('000000000000000000'), isFalse);
      
      // 包含空格
      expect(RegexExtensions.isValidIdCard('34052419800101001 '), isFalse);
    });
  });

  group('ID Card Checksum Algorithm Verification', () {
    test('Manual verification of checksum calculation', () {
      // 手动验证一个身份证号的校验位计算
      // 身份证号：34052419800101001X
      
      const String idCard = '34052419800101001X';
      const List<int> weights = [7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2];
      const String checkCodes = '10X98765432';
      
      // 计算加权和
      int sum = 0;
      for (int i = 0; i < 17; i++) {
        final digit = int.parse(idCard[i]);
        sum += digit * weights[i];
      }
      
      // 计算余数
      final remainder = sum % 11;
      
      // 获取应该的校验码
      final expectedCheckCode = checkCodes[remainder];
      
      // 验证
      expect(expectedCheckCode, equals('X'));
      expect(RegexExtensions.isValidIdCard(idCard), isTrue);
    });
  });
}
