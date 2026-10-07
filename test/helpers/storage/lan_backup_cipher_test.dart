import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/storage/lan_backup_cipher.dart';

void main() {
  // 32 字节密钥 / 12 字节 IV / 32 位十六进制令牌
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  final iv = Uint8List.fromList(List.generate(12, (i) => i + 100));
  const token = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'; // 32 位

  Uint8List plain(String s) => Uint8List.fromList(utf8.encode(s));

  group('AES-GCM 往返', () {
    test('加解密还原原文', () {
      final enc = LanBackupCipher.encrypt(plain('hello 备份'), key, iv, token);
      final dec = LanBackupCipher.decrypt(enc, key, iv, token);
      expect(utf8.decode(dec), 'hello 备份');
    });

    test('密文与明文不同', () {
      final enc = LanBackupCipher.encrypt(plain('hello'), key, iv, token);
      expect(enc, isNot(equals(plain('hello'))));
    });

    test('空内容也能往返', () {
      final enc = LanBackupCipher.encrypt(Uint8List(0), key, iv, token);
      // 空明文加密后只剩 16 字节的 GCM 认证标签
      expect(enc.length, 16);
      final dec = LanBackupCipher.decrypt(enc, key, iv, token);
      expect(dec.length, 0);
    });
  });

  group('认证失败（GCM 的关键性质）', () {
    test('令牌不同则解密失败', () {
      final enc = LanBackupCipher.encrypt(plain('x'), key, iv, token);
      expect(
        () => LanBackupCipher.decrypt(enc, key, iv, 'b' * 32),
        throwsA(isA<Exception>()),
      );
    });

    test('密钥不同则解密失败', () {
      final enc = LanBackupCipher.encrypt(plain('x'), key, iv, token);
      final badKey = Uint8List.fromList(List.generate(32, (i) => i + 1));
      expect(
        () => LanBackupCipher.decrypt(enc, badKey, iv, token),
        throwsA(isA<Exception>()),
      );
    });

    test('IV 不同则解密失败', () {
      final enc = LanBackupCipher.encrypt(plain('x'), key, iv, token);
      final badIv = Uint8List.fromList(List.generate(12, (i) => i + 200));
      expect(
        () => LanBackupCipher.decrypt(enc, key, badIv, token),
        throwsA(isA<Exception>()),
      );
    });

    test('密文被篡改则解密失败', () {
      final enc = LanBackupCipher.encrypt(plain('hello'), key, iv, token);
      enc[0] = enc[0] ^ 0xFF;
      expect(
        () => LanBackupCipher.decrypt(enc, key, iv, token),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('参数校验', () {
    test('密钥长度不符抛错', () {
      expect(
        () => LanBackupCipher.encrypt(plain('x'), Uint8List(16), iv, token),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('IV 长度不符抛错', () {
      expect(
        () => LanBackupCipher.encrypt(plain('x'), key, Uint8List(8), token),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('AAD 构造', () {
    test('包含协议名、版本与令牌', () {
      final aad = utf8.decode(LanBackupCipher.aad(token));
      expect(aad, 'legado-lan-backup:1:${'a' * 32}');
    });
  });

  group('十六进制工具', () {
    test('编解码往返', () {
      final bytes = Uint8List.fromList([0x00, 0x0f, 0xff, 0x80]);
      final hex = LanBackupHex.encode(bytes);
      expect(hex, '000fff80');
      expect(LanBackupHex.decode(hex), bytes);
    });

    test('长度不符抛错', () {
      expect(
        () => LanBackupHex.decode('abc', expectedLength: 4),
        throwsA(isA<FormatException>()),
      );
    });

    test('非法字符抛错', () {
      expect(
        () => LanBackupHex.decode('zz'),
        throwsA(isA<FormatException>()),
      );
    });

    test('奇数长度抛错', () {
      expect(
        () => LanBackupHex.decode('abc'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('SHA-256', () {
    test('空串摘要为已知值', () {
      expect(
        LanBackupHex.sha256Hex(Uint8List(0)),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
    });

    test('abc 摘要为已知值', () {
      expect(
        LanBackupHex.sha256Hex(plain('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });
  });

  group('随机字节', () {
    test('长度正确且两次不同', () {
      final a = LanBackupHex.randomBytes(32);
      final b = LanBackupHex.randomBytes(32);
      expect(a.length, 32);
      expect(b.length, 32);
      expect(a, isNot(equals(b)));
    });
  });
}
