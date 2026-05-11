import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/helpers/crypto/symmetric_crypto.dart';

void main() {
  group('SymmetricCrypto DES/3DES Tests', () {
    // ==================== DES Tests ====================

    test('DES-CBC-PKCS7 encrypt and decrypt', () {
      final key = Uint8List.fromList([
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
      ]); // 8 bytes for DES
      final crypto = SymmetricCrypto('DES/CBC/PKCS7', key);

      final plaintext = 'Hello, DES!';
      final encrypted = crypto.encrypt(plaintext);
      final decrypted = crypto.decrypt(encrypted);

      expect(decrypted, equals(plaintext));
    });

    test('DES-ECB-NoPadding encrypt and decrypt', () {
      final key = Uint8List.fromList([
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
      ]); // 8 bytes for DES
      final crypto = SymmetricCrypto('DES/ECB/NoPadding', key);

      // NoPadding requires data to be multiple of block size (8 bytes)
      final plaintext = '12345678'; // Exactly 8 bytes
      final encrypted = crypto.encrypt(plaintext);
      final decrypted = crypto.decrypt(encrypted);

      expect(decrypted, equals(plaintext));
    });

    test('DES encryptBase64 and decrypt', () {
      final key = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
      final crypto = SymmetricCrypto('DES/CBC/PKCS7', key);

      final plaintext = 'Test Base64';
      final encryptedBase64 = crypto.encryptBase64(plaintext);
      final decrypted = crypto.decrypt(encryptedBase64);

      expect(decrypted, equals(plaintext));
    });

    test('DES encryptHex and decrypt', () {
      final key = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
      final crypto = SymmetricCrypto('DES/CBC/PKCS7', key);

      final plaintext = 'Test Hex';
      final encryptedHex = crypto.encryptHex(plaintext);
      final decrypted = crypto.decrypt(encryptedHex);

      expect(decrypted, equals(plaintext));
    });

    // ==================== 3DES Tests ====================

    test('3DES-CBC-PKCS7 encrypt and decrypt', () {
      // 3DES requires 16 or 24 byte key
      final key = Uint8List.fromList([
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
        16,
        17,
        18,
        19,
        20,
        21,
        22,
        23,
        24,
      ]); // 24 bytes for 3DES
      final crypto = SymmetricCrypto('DESede/CBC/PKCS7', key);

      final plaintext = 'Hello, 3DES!';
      final encrypted = crypto.encrypt(plaintext);
      final decrypted = crypto.decrypt(encrypted);

      expect(decrypted, equals(plaintext));
    });

    test('3DES-ECB-PKCS7 encrypt and decrypt', () {
      final key = Uint8List.fromList([
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
        16,
      ]); // 16 bytes for 3DES
      final crypto = SymmetricCrypto('DESede/ECB/PKCS7', key);

      final plaintext = 'Test 3DES ECB';
      final encrypted = crypto.encrypt(plaintext);
      final decrypted = crypto.decrypt(encrypted);

      expect(decrypted, equals(plaintext));
    });

    test('3DES encryptBase64 and decrypt', () {
      final key = Uint8List.fromList([
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
        16,
        17,
        18,
        19,
        20,
        21,
        22,
        23,
        24,
      ]);
      final crypto = SymmetricCrypto('DESede/CBC/PKCS7', key);

      final plaintext = 'Test 3DES Base64';
      final encryptedBase64 = crypto.encryptBase64(plaintext);
      final decrypted = crypto.decrypt(encryptedBase64);

      expect(decrypted, equals(plaintext));
    });

    test('3DES encryptHex and decrypt', () {
      final key = Uint8List.fromList([
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
        16,
        17,
        18,
        19,
        20,
        21,
        22,
        23,
        24,
      ]);
      final crypto = SymmetricCrypto('DESede/CBC/PKCS7', key);

      final plaintext = 'Test 3DES Hex';
      final encryptedHex = crypto.encryptHex(plaintext);
      final decrypted = crypto.decrypt(encryptedHex);

      expect(decrypted, equals(plaintext));
    });

    // ==================== Cross-algorithm Tests ====================

    test('AES still works after DES/3DES implementation', () {
      final key = Uint8List.fromList([
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
        16,
      ]); // 16 bytes for AES
      final crypto = SymmetricCrypto('AES/CBC/PKCS7', key);

      final plaintext = 'Hello, AES!';
      final encrypted = crypto.encrypt(plaintext);
      final decrypted = crypto.decrypt(encrypted);

      expect(decrypted, equals(plaintext));
    });

    // ==================== Error Handling Tests ====================

    test('DES with wrong key length throws error', () {
      final key = Uint8List.fromList([1, 2, 3, 4]); // Too short (need 8 bytes)
      final crypto = SymmetricCrypto('DES/CBC/PKCS7', key);

      expect(() => crypto.encrypt('test'), throwsA(isA<Exception>()));
    });

    test('3DES with wrong key length throws error', () {
      final key = Uint8List.fromList([
        1,
        2,
        3,
        4,
      ]); // Too short (need 16 or 24 bytes)
      final crypto = SymmetricCrypto('DESede/CBC/PKCS7', key);

      expect(() => crypto.encrypt('test'), throwsA(isA<Exception>()));
    });
  });
}
