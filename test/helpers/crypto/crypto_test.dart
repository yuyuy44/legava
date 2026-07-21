import 'dart:convert';
import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:legava_flutter/helpers/crypto/rsa_key_parser.dart';
import 'package:legava_flutter/helpers/crypto/asymmetric_crypto.dart';
import 'package:legava_flutter/helpers/crypto/sign.dart';

void main() {
  group('RsaKeyParser', () {
    test('detectPemType identifies PKCS1 private key', () {
      const pem = '-----BEGIN RSA PRIVATE KEY-----\nabc\n-----END RSA PRIVATE KEY-----';
      expect(RsaKeyParser.detectPemType(pem), 'PKCS1');
    });

    test('detectPemType identifies PKCS8 private key', () {
      const pem = '-----BEGIN PRIVATE KEY-----\nabc\n-----END PRIVATE KEY-----';
      expect(RsaKeyParser.detectPemType(pem), 'PKCS8');
    });

    test('detectPemType identifies X509 public key', () {
      const pem = '-----BEGIN PUBLIC KEY-----\nabc\n-----END PUBLIC KEY-----';
      expect(RsaKeyParser.detectPemType(pem), 'X509');
    });

    test('detectPemType identifies PKCS1 public key', () {
      const pem = '-----BEGIN RSA PUBLIC KEY-----\nabc\n-----END RSA PUBLIC KEY-----';
      expect(RsaKeyParser.detectPemType(pem), 'PKCS1_PUBLIC');
    });

    test('detectPemType throws on unknown format', () {
      expect(
        () => RsaKeyParser.detectPemType('-----BEGIN UNKNOWN KEY-----\nabc\n-----END UNKNOWN KEY-----'),
        throwsArgumentError,
      );
    });

    test('detectPemType throws on no header', () {
      expect(
        () => RsaKeyParser.detectPemType('just some text'),
        throwsArgumentError,
      );
    });

    test('decodePem strips headers and whitespace', () {
      const pem = '-----BEGIN PUBLIC KEY-----\nSGVsbG8=\n-----END PUBLIC KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.type, 'X509');
      expect(result.bytes, isNotEmpty);
    });

    test('decodePem returns correct bytes', () {
      const pem = '-----BEGIN PUBLIC KEY-----\nSGVsbG8=\n-----END PUBLIC KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      // "SGVsbG8=" decodes to "Hello"
      expect(result.bytes, equals(Uint8List.fromList(utf8.encode('Hello'))));
    });
  });

  group('AsymmetricCrypto', () {
    test('constructor sets algorithm', () {
      final crypto = AsymmetricCrypto('RSA');
      expect(crypto.algorithm, 'RSA');
    });

    test('setPublicKey throws on invalid key', () {
      final crypto = AsymmetricCrypto('RSA');
      expect(() => crypto.setPublicKey('invalid key'), throwsArgumentError);
    });

    test('setPrivateKey throws on invalid key', () {
      final crypto = AsymmetricCrypto('RSA');
      expect(() => crypto.setPrivateKey('invalid key'), throwsArgumentError);
    });

    test('encrypt throws when public key not set', () {
      final crypto = AsymmetricCrypto('RSA');
      expect(() => crypto.encrypt('test'), throwsStateError);
    });

    test('decrypt throws when private key not set', () {
      final crypto = AsymmetricCrypto('RSA');
      expect(
        () => crypto.decrypt(Uint8List.fromList([1, 2, 3]), usePublicKey: false),
        throwsStateError,
      );
    });

    test('decrypt throws when public key not set', () {
      final crypto = AsymmetricCrypto('RSA');
      expect(
        () => crypto.decrypt(Uint8List.fromList([1, 2, 3]), usePublicKey: true),
        throwsStateError,
      );
    });

    test('encrypt throws on unsupported input type', () {
      final crypto = AsymmetricCrypto('RSA');
      expect(() => crypto.encrypt(12345), throwsArgumentError);
    });

    test('decrypt throws on unsupported input type', () {
      final crypto = AsymmetricCrypto('RSA');
      expect(() => crypto.decrypt(12345), throwsArgumentError);
    });

    test('KeyType enum values', () {
      expect(KeyType.publicKey.index, 0);
      expect(KeyType.privateKey.index, 1);
    });
  });

  group('Sign', () {
    test('constructor sets algorithm', () {
      final sign = Sign('SHA256withRSA');
      expect(sign.algorithm, 'SHA256withRSA');
    });

    test('setPrivateKey throws on invalid key', () {
      final sign = Sign('SHA256withRSA');
      expect(() => sign.setPrivateKey('invalid'), throwsArgumentError);
    });

    test('setPublicKey throws on invalid key', () {
      final sign = Sign('SHA256withRSA');
      expect(() => sign.setPublicKey('invalid'), throwsArgumentError);
    });

    test('sign throws when private key not set', () {
      final sign = Sign('SHA256withRSA');
      expect(
        () => sign.sign(Uint8List.fromList([1, 2, 3])),
        throwsStateError,
      );
    });

    test('verify throws when public key not set', () {
      final sign = Sign('SHA256withRSA');
      expect(
        () => sign.verify(Uint8List.fromList([1, 2, 3]), Uint8List.fromList([4, 5, 6])),
        throwsStateError,
      );
    });

    test('signBase64 throws on unsupported type', () {
      final sign = Sign('SHA256withRSA');
      expect(() => sign.signBase64(12345), throwsArgumentError);
    });

    test('signHex throws on unsupported type', () {
      final sign = Sign('SHA256withRSA');
      expect(() => sign.signHex(12345), throwsArgumentError);
    });

    test('verifyBase64 throws on unsupported type', () {
      final sign = Sign('SHA256withRSA');
      expect(() => sign.verifyBase64(12345, 'sig'), throwsArgumentError);
    });
  });
}
