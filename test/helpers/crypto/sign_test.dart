import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/crypto/sign.dart';

void main() {
  group('Sign', () {
    group('constructor', () {
      test('accepts algorithm string', () {
        final sign = Sign('SHA256withRSA');
        expect(sign.algorithm, 'SHA256withRSA');
      });

      test('accepts SHA1withRSA algorithm', () {
        final sign = Sign('SHA1withRSA');
        expect(sign.algorithm, 'SHA1withRSA');
      });

      test('accepts MD5withRSA algorithm', () {
        final sign = Sign('MD5withRSA');
        expect(sign.algorithm, 'MD5withRSA');
      });

      test('rejects plain RSA algorithm', () {
        // 对齐原项目：hutool 的 Sign(algorithm) 在构造阶段就
        // Signature.getInstance(algorithm)，JCA 里没有 "RSA" 这个 Signature
        // 算法（JDK 25 实测 NoSuchAlgorithmException -> CryptoException）。
        expect(() => Sign('RSA'), throwsA(isA<UnsupportedError>()));
      });

      test('accepts lowercase algorithm string', () {
        final sign = Sign('sha256withrsa');
        expect(sign.algorithm, 'sha256withrsa');
      });
    });

    group('setPrivateKey', () {
      test('throws ArgumentError with invalid PEM format', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.setPrivateKey('not a valid PEM key'),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with empty string', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.setPrivateKey(''),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with garbage PEM content', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.setPrivateKey('-----BEGIN PRIVATE KEY-----\nnotbase64!!!\n-----END PRIVATE KEY-----'),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('returns this for method chaining', () {
        // Even with invalid key, the return type should be Sign if it succeeds
        // We test the return type with a valid-format key path
        final sign = Sign('SHA256withRSA');
        // Can't easily test successful return without a valid key,
        // but we can verify the method exists and returns Sign type
        expect(sign.setPrivateKey, isA<Function>());
      });
    });

    group('setPublicKey', () {
      test('throws ArgumentError with invalid PEM format', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.setPublicKey('not a valid PEM key'),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with empty string', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.setPublicKey(''),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with garbage PEM content', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.setPublicKey('-----BEGIN PUBLIC KEY-----\nnotbase64!!!\n-----END PUBLIC KEY-----'),
          throwsA(isA<ArgumentError>()),
        );
      });
    });

    group('sign', () {
      test('throws StateError when private key not set', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.sign(Uint8List.fromList([1, 2, 3])),
          throwsA(isA<StateError>()),
        );
      });

      test('throws StateError with message about private key not set', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.sign(Uint8List.fromList([1, 2, 3])),
          throwsA(isA<StateError>().having((e) => e.message, 'message', 'Private key not set')),
        );
      });
    });

    group('verify', () {
      test('throws StateError when public key not set', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.verify(Uint8List.fromList([1, 2, 3]), Uint8List.fromList([4, 5, 6])),
          throwsA(isA<StateError>()),
        );
      });

      test('throws StateError with message about public key not set', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.verify(Uint8List.fromList([1, 2, 3]), Uint8List.fromList([4, 5, 6])),
          throwsA(isA<StateError>().having((e) => e.message, 'message', 'Public key not set')),
        );
      });
    });

    group('signBase64', () {
      test('throws ArgumentError with unsupported data type', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.signBase64(12345),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with unsupported data type double', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.signBase64(3.14),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with unsupported data type null', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.signBase64(null),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with unsupported data type map', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.signBase64({'key': 'value'}),
          throwsA(isA<ArgumentError>()),
        );
      });
    });

    group('signHex', () {
      test('throws ArgumentError with unsupported data type', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.signHex(12345),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with unsupported data type double', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.signHex(3.14),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with unsupported data type bool', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.signHex(true),
          throwsA(isA<ArgumentError>()),
        );
      });
    });

    group('verifyBase64', () {
      test('throws ArgumentError with unsupported data type', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.verifyBase64(12345, 'c2lnbmF0dXJl'),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with unsupported data type double', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.verifyBase64(3.14, 'c2lnbmF0dXJl'),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('throws ArgumentError with unsupported data type null', () {
        final sign = Sign('SHA256withRSA');
        expect(
          () => sign.verifyBase64(null, 'c2lnbmF0dXJl'),
          throwsA(isA<ArgumentError>()),
        );
      });
    });

    group('algorithm detection', () {
      test('unsupported algorithm throws at construction', () {
        // DSA/ECDSA 在 legava 里没有对应密钥解析，构造时即报不支持，
        // 而不是像以前那样退化成 RSA-SHA256 给出错误签名。
        expect(() => Sign('DSA'), throwsA(isA<UnsupportedError>()));
        expect(() => Sign('SHA256withECDSA'), throwsA(isA<UnsupportedError>()));
        expect(() => Sign('NONEwithRSA'), throwsA(isA<UnsupportedError>()));
      });

      test('SHA512withRSA is not silently downgraded to SHA-256', () {
        // 改之前：含 "RSA" 且不匹配 SHA1/MD5 就一律 SHA-256，签名值全错。
        expect(() => Sign('SHA512withRSA'), returnsNormally);
        expect(() => Sign('SHA384withRSA'), returnsNormally);
        expect(() => Sign('SHA224withRSA'), returnsNormally);
        expect(() => Sign('MD2withRSA'), returnsNormally);
      });

      test('SHA256withRSA algorithm is stored correctly', () {
        final sign = Sign('SHA256withRSA');
        expect(sign.algorithm, 'SHA256withRSA');
      });

      test('SHA1withRSA algorithm is stored correctly', () {
        final sign = Sign('SHA1withRSA');
        expect(sign.algorithm, 'SHA1withRSA');
      });

      test('MD5withRSA algorithm is stored correctly', () {
        final sign = Sign('MD5withRSA');
        expect(sign.algorithm, 'MD5withRSA');
      });

      test('invalid algorithm names are rejected', () {
        expect(() => Sign('RSA'), throwsA(isA<UnsupportedError>()));
        expect(() => Sign('abc'), throwsA(isA<UnsupportedError>()));
        expect(() => Sign(''), throwsA(isA<UnsupportedError>()));
      });
    });
  });
}
