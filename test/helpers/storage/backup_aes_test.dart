import 'dart:convert';
import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:legado_flutter/helpers/storage/backup_aes.dart';

void main() {
  group('BackupAES', () {
    // ==================== encrypt/decrypt round-trip ====================

    group('encrypt/decrypt round-trip', () {
      test('encrypt then decrypt returns original data', () {
        final aes = BackupAES(password: 'testPassword');
        final original = Uint8List.fromList(utf8.encode('Hello, World!'));
        final encrypted = aes.encrypt(original, 'testPassword');
        final decrypted = aes.decrypt(encrypted, 'testPassword');
        expect(decrypted, equals(original));
      });

      test('encrypt then decrypt with empty password', () {
        final aes = BackupAES();
        final original = Uint8List.fromList(utf8.encode('Hello, World!'));
        final encrypted = aes.encrypt(original, '');
        final decrypted = aes.decrypt(encrypted, '');
        expect(decrypted, equals(original));
      });

      test('encrypt then decrypt with empty data', () {
        final aes = BackupAES(password: 'testPassword');
        final original = Uint8List.fromList([]);
        final encrypted = aes.encrypt(original, 'testPassword');
        final decrypted = aes.decrypt(encrypted, 'testPassword');
        expect(decrypted, equals(original));
      });

      test('encrypt then decrypt with data exactly one block size (16 bytes)', () {
        final aes = BackupAES(password: 'testPassword');
        final original = Uint8List.fromList(
          List.generate(16, (i) => i),
        );
        final encrypted = aes.encrypt(original, 'testPassword');
        final decrypted = aes.decrypt(encrypted, 'testPassword');
        expect(decrypted, equals(original));
      });

      test('encrypt then decrypt with data larger than one block', () {
        final aes = BackupAES(password: 'testPassword');
        final original = Uint8List.fromList(
          List.generate(100, (i) => i % 256),
        );
        final encrypted = aes.encrypt(original, 'testPassword');
        final decrypted = aes.decrypt(encrypted, 'testPassword');
        expect(decrypted, equals(original));
      });

      test('encrypted data differs from original', () {
        final aes = BackupAES(password: 'testPassword');
        final original = Uint8List.fromList(utf8.encode('Hello, World!'));
        final encrypted = aes.encrypt(original, 'testPassword');
        expect(encrypted, isNot(equals(original)));
      });

      test('encrypted data length is multiple of block size', () {
        final aes = BackupAES(password: 'testPassword');
        final original = Uint8List.fromList(utf8.encode('Hello'));
        final encrypted = aes.encrypt(original, 'testPassword');
        expect(encrypted.length % 16, equals(0));
      });
    });

    // ==================== encryptBase64/decryptBase64 round-trip ====================

    group('encryptBase64/decryptBase64 round-trip', () {
      test('encryptBase64 then decryptBase64 returns original string', () {
        final aes = BackupAES(password: 'testPassword');
        const original = 'Hello, World!';
        final encrypted = aes.encryptBase64(original);
        final decrypted = aes.decryptBase64(encrypted);
        expect(decrypted, equals(original));
      });

      test('encryptBase64 then decryptBase64 with empty password', () {
        final aes = BackupAES();
        const original = 'Hello, World!';
        final encrypted = aes.encryptBase64(original);
        final decrypted = aes.decryptBase64(encrypted);
        expect(decrypted, equals(original));
      });

      test('encryptBase64 returns a valid Base64 string', () {
        final aes = BackupAES(password: 'testPassword');
        const original = 'Hello, World!';
        final encrypted = aes.encryptBase64(original);
        // Should not throw when decoding as Base64
        expect(() => base64Decode(encrypted), returnsNormally);
      });

      test('encryptBase64 result differs from original', () {
        final aes = BackupAES(password: 'testPassword');
        const original = 'Hello, World!';
        final encrypted = aes.encryptBase64(original);
        expect(encrypted, isNot(equals(original)));
      });
    });

    // ==================== Edge cases ====================

    group('edge cases', () {
      test('empty string round-trip', () {
        final aes = BackupAES(password: 'testPassword');
        const original = '';
        final encrypted = aes.encryptBase64(original);
        final decrypted = aes.decryptBase64(encrypted);
        expect(decrypted, equals(original));
      });

      test('long string round-trip', () {
        final aes = BackupAES(password: 'testPassword');
        final original = 'A' * 10000;
        final encrypted = aes.encryptBase64(original);
        final decrypted = aes.decryptBase64(encrypted);
        expect(decrypted, equals(original));
      });

      test('special characters round-trip', () {
        final aes = BackupAES(password: 'testPassword');
        const original = '!@#\$%^&*()_+-=[]{}|;:",.<>?/~`\\\n\t\r';
        final encrypted = aes.encryptBase64(original);
        final decrypted = aes.decryptBase64(encrypted);
        expect(decrypted, equals(original));
      });

      test('Chinese characters round-trip', () {
        final aes = BackupAES(password: 'testPassword');
        const original = '你好，世界！阅读是一款开源的安卓阅读软件';
        final encrypted = aes.encryptBase64(original);
        final decrypted = aes.decryptBase64(encrypted);
        expect(decrypted, equals(original));
      });

      test('mixed Unicode characters round-trip', () {
        final aes = BackupAES(password: 'testPassword');
        const original = 'Hello 世界 🌍 こんにちは 안녕하세요 مرحبا';
        final encrypted = aes.encryptBase64(original);
        final decrypted = aes.decryptBase64(encrypted);
        expect(decrypted, equals(original));
      });

      test('JSON string round-trip', () {
        final aes = BackupAES(password: 'testPassword');
        const original = '{"key": "value", "number": 42, "nested": {"a": 1}}';
        final encrypted = aes.encryptBase64(original);
        final decrypted = aes.decryptBase64(encrypted);
        expect(decrypted, equals(original));
      });

      test('binary-like data round-trip via encrypt/decrypt', () {
        final aes = BackupAES(password: 'testPassword');
        final original = Uint8List.fromList(
          List.generate(256, (i) => i),
        );
        final encrypted = aes.encrypt(original, 'testPassword');
        final decrypted = aes.decrypt(encrypted, 'testPassword');
        expect(decrypted, equals(original));
      });
    });

    // ==================== Different passwords produce different ciphertexts ====================

    group('different passwords', () {
      test('different passwords produce different ciphertexts', () {
        final aes1 = BackupAES(password: 'password1');
        final aes2 = BackupAES(password: 'password2');
        const original = 'Hello, World!';
        final encrypted1 = aes1.encryptBase64(original);
        final encrypted2 = aes2.encryptBase64(original);
        expect(encrypted1, isNot(equals(encrypted2)));
      });

      test('same password produces same ciphertext', () {
        final aes1 = BackupAES(password: 'samePassword');
        final aes2 = BackupAES(password: 'samePassword');
        const original = 'Hello, World!';
        final encrypted1 = aes1.encryptBase64(original);
        final encrypted2 = aes2.encryptBase64(original);
        expect(encrypted1, equals(encrypted2));
      });

      test('empty password vs non-empty password produce different ciphertexts', () {
        final aes1 = BackupAES();
        final aes2 = BackupAES(password: 'nonEmpty');
        const original = 'Hello, World!';
        final encrypted1 = aes1.encryptBase64(original);
        final encrypted2 = aes2.encryptBase64(original);
        expect(encrypted1, isNot(equals(encrypted2)));
      });
    });

    // ==================== Wrong password fails to decrypt ====================

    group('wrong password decryption', () {
      test('wrong password fails to decrypt correctly', () {
        final encryptAes = BackupAES(password: 'correctPassword');
        final decryptAes = BackupAES(password: 'wrongPassword');
        const original = 'Hello, World!';
        final encrypted = encryptAes.encryptBase64(original);
        // Decrypting with wrong password should either throw or return garbage
        // The decryptBase64 catches exceptions and returns the input, so we test
        // that the result is NOT the original plaintext
        try {
          final decrypted = decryptAes.decryptBase64(encrypted);
          // If it doesn't throw, the result should not match the original
          expect(decrypted, isNot(equals(original)));
        } catch (e) {
          // If it throws, that's also acceptable behavior
          expect(e, isNotNull);
        }
      });

      test('wrong password on raw encrypt/decrypt produces different data', () {
        final encryptAes = BackupAES(password: 'correctPassword');
        final decryptAes = BackupAES(password: 'wrongPassword');
        final original = Uint8List.fromList(utf8.encode('Secret data here'));
        final encrypted = encryptAes.encrypt(original, 'correctPassword');
        // Decrypting with wrong password should produce garbage or throw
        try {
          final decrypted = decryptAes.decrypt(encrypted, 'wrongPassword');
          // The decrypted data should not match the original
          expect(decrypted, isNot(equals(original)));
        } catch (e) {
          // PKCS7 unpadding validation may throw with wrong password
          expect(e, isNotNull);
        }
      });
    });

    // ==================== PKCS7 padding behavior ====================

    group('PKCS7 padding', () {
      test('data shorter than block size gets padded to one block', () {
        final aes = BackupAES(password: 'testPassword');
        // 5 bytes of data -> padded to 16 bytes -> encrypted to 16 bytes
        final original = Uint8List.fromList([1, 2, 3, 4, 5]);
        final encrypted = aes.encrypt(original, 'testPassword');
        expect(encrypted.length, equals(16));
      });

      test('data exactly block size gets padded to two blocks', () {
        final aes = BackupAES(password: 'testPassword');
        // 16 bytes of data -> padded to 32 bytes (full padding block added)
        // -> encrypted to 32 bytes
        final original = Uint8List.fromList(List.generate(16, (i) => i));
        final encrypted = aes.encrypt(original, 'testPassword');
        expect(encrypted.length, equals(32));
      });

      test('data between block sizes gets padded to next block', () {
        final aes = BackupAES(password: 'testPassword');
        // 20 bytes of data -> padded to 32 bytes -> encrypted to 32 bytes
        final original = Uint8List.fromList(List.generate(20, (i) => i));
        final encrypted = aes.encrypt(original, 'testPassword');
        expect(encrypted.length, equals(32));
      });

      test('empty data gets padded to one full block', () {
        final aes = BackupAES(password: 'testPassword');
        // 0 bytes of data -> padded to 16 bytes (all 0x10) -> encrypted to 16 bytes
        final original = Uint8List.fromList([]);
        final encrypted = aes.encrypt(original, 'testPassword');
        expect(encrypted.length, equals(16));
      });

      test('padding is correctly removed after decryption', () {
        final aes = BackupAES(password: 'testPassword');
        // Test various data lengths to ensure padding/unpadding works
        for (final length in [1, 5, 15, 16, 17, 31, 32, 33, 100]) {
          final original = Uint8List.fromList(
            List.generate(length, (i) => i % 256),
          );
          final encrypted = aes.encrypt(original, 'testPassword');
          final decrypted = aes.decrypt(encrypted, 'testPassword');
          expect(decrypted, equals(original), reason: 'Failed for length $length');
        }
      });
    });

    // ==================== Key derivation ====================

    group('key derivation', () {
      test('same password always derives same key', () {
        // Two BackupAES instances with the same password should produce
        // identical ciphertext for the same input
        final aes1 = BackupAES(password: 'myPassword');
        final aes2 = BackupAES(password: 'myPassword');
        const original = 'test data';
        expect(
          aes1.encryptBase64(original),
          equals(aes2.encryptBase64(original)),
        );
      });

      test('different passwords derive different keys', () {
        final aes1 = BackupAES(password: 'passwordA');
        final aes2 = BackupAES(password: 'passwordB');
        const original = 'test data';
        expect(
          aes1.encryptBase64(original),
          isNot(equals(aes2.encryptBase64(original))),
        );
      });

      test('empty password derives a valid key', () {
        final aes = BackupAES();
        // Should not throw and should produce valid encryption
        const original = 'test data';
        final encrypted = aes.encryptBase64(original);
        final decrypted = aes.decryptBase64(encrypted);
        expect(decrypted, equals(original));
      });
    });

    // ==================== encryptBase64 error handling ====================

    group('encryptBase64 error handling', () {
      test('decryptStr with invalid Base64 throws (对应原项目行为)', () {
        // 对齐原项目 Hutool AES.decryptStr：解密失败抛出异常，由调用方决定回退
        final aes = BackupAES(password: 'testPassword');
        const invalidBase64 = 'not-valid-base64!!!';
        expect(
          () => aes.decryptStr(invalidBase64),
          throwsA(anything),
        );
      });

      test('decryptBase64 别名与 decryptStr 行为一致', () {
        final aes = BackupAES(password: 'testPassword');
        const invalidBase64 = 'not-valid-base64!!!';
        expect(
          () => aes.decryptBase64(invalidBase64),
          throwsA(anything),
        );
      });
    });
  });
}
