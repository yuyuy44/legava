import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/helpers/crypto/rsa_key_parser.dart';

void main() {
  group('RsaKeyParser.detectPemType', () {
    test('returns PKCS1 for RSA PRIVATE KEY header', () {
      const pem = '-----BEGIN RSA PRIVATE KEY-----\nsomecontent\n-----END RSA PRIVATE KEY-----';
      expect(RsaKeyParser.detectPemType(pem), equals('PKCS1'));
    });

    test('returns PKCS8 for PRIVATE KEY header', () {
      const pem = '-----BEGIN PRIVATE KEY-----\nsomecontent\n-----END PRIVATE KEY-----';
      expect(RsaKeyParser.detectPemType(pem), equals('PKCS8'));
    });

    test('returns PKCS1_PUBLIC for RSA PUBLIC KEY header', () {
      const pem = '-----BEGIN RSA PUBLIC KEY-----\nsomecontent\n-----END RSA PUBLIC KEY-----';
      expect(RsaKeyParser.detectPemType(pem), equals('PKCS1_PUBLIC'));
    });

    test('returns X509 for PUBLIC KEY header', () {
      const pem = '-----BEGIN PUBLIC KEY-----\nsomecontent\n-----END PUBLIC KEY-----';
      expect(RsaKeyParser.detectPemType(pem), equals('X509'));
    });

    test('throws ArgumentError for unknown PEM format', () {
      const pem = '-----BEGIN UNKNOWN KEY-----\nsomecontent\n-----END UNKNOWN KEY-----';
      expect(() => RsaKeyParser.detectPemType(pem), throwsArgumentError);
    });

    test('throws ArgumentError for empty string', () {
      expect(() => RsaKeyParser.detectPemType(''), throwsArgumentError);
    });

    test('throws ArgumentError for non-PEM string', () {
      expect(() => RsaKeyParser.detectPemType('not a pem string'), throwsArgumentError);
    });

    test('detects type correctly when PEM has extra whitespace', () {
      const pem = '  \n  -----BEGIN PRIVATE KEY-----\ncontent\n-----END PRIVATE KEY-----  \n';
      expect(RsaKeyParser.detectPemType(pem), equals('PKCS8'));
    });
  });

  group('RsaKeyParser.decodePem', () {
    test('strips PEM headers and decodes base64 content', () {
      // "Hello" in base64 is "SGVsbG8="
      const pem = '-----BEGIN PRIVATE KEY-----\nSGVsbG8=\n-----END PRIVATE KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.type, equals('PKCS8'));
      expect(result.bytes, equals(Uint8List.fromList([72, 101, 108, 108, 111])));
    });

    test('returns correct type for PKCS1 PEM', () {
      const pem = '-----BEGIN RSA PRIVATE KEY-----\nSGVsbG8=\n-----END RSA PRIVATE KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.type, equals('PKCS1'));
    });

    test('returns correct type for X509 PEM', () {
      const pem = '-----BEGIN PUBLIC KEY-----\nSGVsbG8=\n-----END PUBLIC KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.type, equals('X509'));
    });

    test('returns correct type for PKCS1_PUBLIC PEM', () {
      const pem = '-----BEGIN RSA PUBLIC KEY-----\nSGVsbG8=\n-----END RSA PUBLIC KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.type, equals('PKCS1_PUBLIC'));
    });

    test('handles PEM with newlines and carriage returns', () {
      // "ABCD" in base64 is "QUJDRA=="
      const pem = '-----BEGIN PRIVATE KEY-----\r\nQUJDRA==\r\n-----END PRIVATE KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.type, equals('PKCS8'));
      expect(result.bytes, equals(Uint8List.fromList([65, 66, 67, 68])));
    });

    test('handles PEM with extra whitespace around base64 content', () {
      const pem = '-----BEGIN PRIVATE KEY-----\n  SGVsbG8=  \n-----END PRIVATE KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.type, equals('PKCS8'));
      expect(result.bytes, equals(Uint8List.fromList([72, 101, 108, 108, 111])));
    });

    test('throws ArgumentError for invalid PEM format', () {
      const pem = 'not a valid PEM';
      expect(() => RsaKeyParser.decodePem(pem), throwsArgumentError);
    });

    test('decodes multi-line base64 content correctly', () {
      // "Hello World!" in base64 is "SGVsbG8gV29ybGQh"
      const pem = '-----BEGIN PUBLIC KEY-----\nSGVs\nbG8g\nV29y\nbGQh\n-----END PUBLIC KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.type, equals('X509'));
      expect(result.bytes, equals(Uint8List.fromList([72, 101, 108, 108, 111, 32, 87, 111, 114, 108, 100, 33])));
    });
  });

  group('RsaKeyParser.parsePrivateKeyPem', () {
    test('throws ArgumentError for X509 public key PEM', () {
      const pem = '-----BEGIN PUBLIC KEY-----\nSGVsbG8=\n-----END PUBLIC KEY-----';
      expect(() => RsaKeyParser.parsePrivateKeyPem(pem), throwsArgumentError);
    });

    test('throws ArgumentError for PKCS1_PUBLIC PEM', () {
      const pem = '-----BEGIN RSA PUBLIC KEY-----\nSGVsbG8=\n-----END RSA PUBLIC KEY-----';
      expect(() => RsaKeyParser.parsePrivateKeyPem(pem), throwsArgumentError);
    });

    test('throws on invalid DER content in PKCS8 PEM', () {
      // Valid PEM header but base64 content is not valid DER
      const pem = '-----BEGIN PRIVATE KEY-----\nSGVsbG8=\n-----END PRIVATE KEY-----';
      expect(() => RsaKeyParser.parsePrivateKeyPem(pem), throwsA(anything));
    });

    test('throws on invalid DER content in PKCS1 PEM', () {
      // Valid PEM header but base64 content is not valid DER
      const pem = '-----BEGIN RSA PRIVATE KEY-----\nSGVsbG8=\n-----END RSA PRIVATE KEY-----';
      expect(() => RsaKeyParser.parsePrivateKeyPem(pem), throwsA(anything));
    });
  });

  group('RsaKeyParser.parsePublicKeyPem', () {
    test('throws ArgumentError for PKCS8 private key PEM', () {
      const pem = '-----BEGIN PRIVATE KEY-----\nSGVsbG8=\n-----END PRIVATE KEY-----';
      expect(() => RsaKeyParser.parsePublicKeyPem(pem), throwsArgumentError);
    });

    test('throws ArgumentError for PKCS1 private key PEM', () {
      const pem = '-----BEGIN RSA PRIVATE KEY-----\nSGVsbG8=\n-----END RSA PRIVATE KEY-----';
      expect(() => RsaKeyParser.parsePublicKeyPem(pem), throwsArgumentError);
    });

    test('throws on invalid DER content in X509 PEM', () {
      // Valid PEM header but base64 content is not valid DER
      const pem = '-----BEGIN PUBLIC KEY-----\nSGVsbG8=\n-----END PUBLIC KEY-----';
      expect(() => RsaKeyParser.parsePublicKeyPem(pem), throwsA(anything));
    });

    test('throws on invalid DER content in PKCS1_PUBLIC PEM', () {
      // Valid PEM header but base64 content is not valid DER
      const pem = '-----BEGIN RSA PUBLIC KEY-----\nSGVsbG8=\n-----END RSA PUBLIC KEY-----';
      expect(() => RsaKeyParser.parsePublicKeyPem(pem), throwsA(anything));
    });
  });

  group('RsaKeyParser._base64Decode (indirect via decodePem)', () {
    test('decodes simple base64 string correctly', () {
      // "Test" -> base64: "VGVzdA=="
      const pem = '-----BEGIN PRIVATE KEY-----\nVGVzdA==\n-----END PRIVATE KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.bytes, equals(Uint8List.fromList([84, 101, 115, 116])));
    });

    test('handles base64 without padding', () {
      // "Test" -> base64 without padding: "VGVzdA"
      const pem = '-----BEGIN PRIVATE KEY-----\nVGVzdA\n-----END PRIVATE KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.bytes, equals(Uint8List.fromList([84, 101, 115, 116])));
    });

    test('handles empty base64 content', () {
      const pem = '-----BEGIN PRIVATE KEY-----\n\n-----END PRIVATE KEY-----';
      final result = RsaKeyParser.decodePem(pem);
      expect(result.bytes, isEmpty);
    });
  });
}
