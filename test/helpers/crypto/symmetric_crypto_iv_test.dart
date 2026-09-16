import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/helpers/crypto/symmetric_crypto.dart' as crypto;
import 'package:legava_flutter/helpers/js_encode_utils.dart';

/// 对称加密：IV 支持 + 兼容性回归
///
/// 改造点：
/// 1. SymmetricCrypto 新增可选 iv 参数（对齐原项目 setIv）
/// 2. js_encode_utils 的 SymmetricCrypto 改为委托给上述实现，消除重复
///
/// 必须保证：既有 ECB 调用（base_source.dart）行为完全不变。
void main() {
  // 16 字节 AES-128 密钥
  final key = Uint8List.fromList(utf8.encode('0123456789abcdef'));
  final key32 = Uint8List.fromList(utf8.encode('0123456789abcdef0123456789abcdef'));

  group('ECB 兼容性（既有行为必须不变）', () {
    test('AES/ECB/PKCS7 加解密往返', () {
      final c = crypto.SymmetricCrypto('AES/ECB/PKCS7', key);
      final enc = c.encrypt('hello');
      final dec = c.decryptBytes(enc);
      expect(utf8.decode(dec), 'hello');
    });

    test('base_source 使用的算法可正常工作', () {
      // base_source.dart 使用 'AES/ECB/PKCS7' 保存登录信息
      final c = crypto.SymmetricCrypto('AES/ECB/PKCS7', key);
      final enc = c.encryptBase64('userInfo');
      // 仅验证可加密且不抛异常
      expect(enc, isNotEmpty);
    });
  });

  group('IV 支持（对齐原项目 setIv）', () {
    final iv = Uint8List.fromList(List.generate(16, (i) => i));

    test('CBC + 指定 IV 往返一致', () {
      final enc = crypto.SymmetricCrypto('AES/CBC/PKCS7', key, iv);
      final dec = crypto.SymmetricCrypto('AES/CBC/PKCS7', key, iv);
      final cipher = enc.encrypt('legava test');
      expect(utf8.decode(dec.decryptBytes(cipher)), 'legava test');
    });

    test('相同明文+相同IV 产生相同密文（IV 确定性生效）', () {
      final a = crypto.SymmetricCrypto('AES/CBC/PKCS7', key, iv).encrypt('same');
      final b = crypto.SymmetricCrypto('AES/CBC/PKCS7', key, iv).encrypt('same');
      expect(a, equals(b), reason: 'IV 固定时密文应确定');
    });

    test('不同 IV 产生不同密文（证明 IV 真被使用）', () {
      final iv2 = Uint8List.fromList(List.generate(16, (i) => i + 1));
      final a = crypto.SymmetricCrypto('AES/CBC/PKCS7', key, iv).encrypt('same');
      final b = crypto.SymmetricCrypto('AES/CBC/PKCS7', key, iv2).encrypt('same');
      expect(a, isNot(equals(b)), reason: 'IV 不同则密文不同，否则说明 IV 被忽略');
    });

    test('未提供 IV 时回退全零（既有行为）', () {
      // 不传 iv 不应抛异常，且应能自洽解密
      final enc = crypto.SymmetricCrypto('AES/CBC/PKCS7', key);
      final dec = crypto.SymmetricCrypto('AES/CBC/PKCS7', key);
      final cipher = enc.encrypt('no iv');
      expect(utf8.decode(dec.decryptBytes(cipher)), 'no iv');
    });

    test('AES-256 密钥 + CBC', () {
      final enc = crypto.SymmetricCrypto('AES/CBC/PKCS7', key32, iv);
      final dec = crypto.SymmetricCrypto('AES/CBC/PKCS7', key32, iv);
      final cipher = enc.encrypt('aes256');
      expect(utf8.decode(dec.decryptBytes(cipher)), 'aes256');
    });
  });

  group('JsEncodeUtils.SymmetricCrypto 委托（消除重复）', () {
    final iv = Uint8List.fromList(List.generate(16, (i) => i));

    test('Java 风格 transformation 可归一化并加解密', () {
      final c = JsEncodeUtils.createSymmetricCrypto(
        'AES/CBC/PKCS7Padding', key, iv,
      );
      final cipher = c.encrypt('from js');
      expect(utf8.decode(c.decrypt(cipher)), 'from js');
    });

    test('JS 侧传入的 IV 生效（修复前被忽略）', () {
      final iv2 = Uint8List.fromList(List.generate(16, (i) => i + 5));
      final c1 = JsEncodeUtils.createSymmetricCrypto(
        'AES/CBC/PKCS7Padding', key, iv,
      );
      final c2 = JsEncodeUtils.createSymmetricCrypto(
        'AES/CBC/PKCS7Padding', key, iv2,
      );
      expect(
        c1.encrypt('x'),
        isNot(equals(c2.encrypt('x'))),
        reason: '不同 IV 应产生不同密文',
      );
    });

    test('encryptBase64 / decryptStr 可用', () {
      final c = JsEncodeUtils.createSymmetricCrypto(
        'AES/CBC/PKCS7Padding', key, iv,
      );
      final b64 = c.encryptBase64('round trip');
      expect(c.decryptStr(b64), 'round trip');
    });

    test('ECB 经 JS 入口同样可用', () {
      final c = JsEncodeUtils.createSymmetricCrypto('AES/ECB/PKCS7Padding', key);
      final cipher = c.encrypt('ecb via js');
      expect(utf8.decode(c.decrypt(cipher)), 'ecb via js');
    });
  });
}
