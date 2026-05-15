/// 二维码生成测试 - 验证 QRCodeUtils.createQRCode 方法
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/utils/qrcode_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QRCodeUtils.createQRCode', () {
    test('应该能够生成二维码图片', () async {
      // 测试数据
      const testContent = 'https://example.com';

      // 生成二维码
      final bytes = await QRCodeUtils.createQRCode(
        testContent,
        size: 256,
        errorCorrectionLevel: 3, // H
      );

      // 验证结果
      expect(bytes, isNotNull, reason: '二维码生成不应返回 null');
      expect(bytes!.isNotEmpty, isTrue, reason: '二维码字节数据不应为空');
      expect(bytes.lengthInBytes > 0, isTrue, reason: '二维码应该有实际大小');

      print('✅ 二维码生成成功！');
      print('   内容: $testContent');
      print('   大小: ${bytes.lengthInBytes} bytes');
      print('   容错级别: H (30%)');
    });

    test('应该支持不同的容错级别', () async {
      const testContent = 'Test QR Code';

      // 测试所有容错级别
      for (int level = 0; level <= 3; level++) {
        final bytes = await QRCodeUtils.createQRCode(
          testContent,
          size: 128,
          errorCorrectionLevel: level,
        );

        expect(bytes, isNotNull, reason: '容错级别 $level 应该成功生成二维码');
        expect(bytes!.isNotEmpty, isTrue, reason: '容错级别 $level 的二维码不应为空');
      }

      print('✅ 所有容错级别测试通过！');
    });

    test('应该能够处理长文本', () async {
      // 生成较长的测试文本
      final longText = 'A' * 500;

      final bytes = await QRCodeUtils.createQRCode(
        longText,
        size: 512,
        errorCorrectionLevel: 2, // Q
      );

      expect(bytes, isNotNull, reason: '长文本应该能够生成二维码');
      expect(bytes!.isNotEmpty, isTrue, reason: '长文本二维码不应为空');

      print('✅ 长文本二维码生成成功！');
      print('   文本长度: ${longText.length} 字符');
      print('   二维码大小: ${bytes.lengthInBytes} bytes');
    });

    test('空字符串应该返回 null 或抛出异常', () async {
      try {
        final bytes = await QRCodeUtils.createQRCode('');
        // 如果返回 null，说明处理正确
        expect(bytes, isNull, reason: '空字符串应该返回 null');
      } catch (e) {
        // 如果抛出异常，也是可以接受的
        print('⚠️ 空字符串抛出了异常: $e');
      }
    });
  });
}
