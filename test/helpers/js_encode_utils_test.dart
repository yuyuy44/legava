import 'dart:convert';
import 'package:test/test.dart';
import 'package:legava/helpers/js_encode_utils.dart';

void main() {
  // ==================== Known test vectors ====================
  // MD5
  // ""  -> d41d8cd98f00b204e9800998ecf8427e
  // "a" -> 0cc175b9c0f1b6a831c399e269772661
  // "abc" -> 900150983cd24fb0d6963f7d28e17f72
  // "message digest" -> f96b697d7cb7938d525a2f31aaf161d0
  // "abcdefghijklmnopqrstuvwxyz" -> c3fcd3d76192e4007dfb496cca67e13b

  // SHA-1
  // ""  -> da39a3ee5e6b4b0d3255bfef95601890afd80709
  // "abc" -> a9993e364706816aba3e25717850c26c9cd0d89d

  // SHA-256
  // ""  -> e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855
  // "abc" -> ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad

  // SHA-384
  // ""  -> 38b060a751ac96384cd9327eb1b1e36a21fdb71114be07434c0cc7bf63f6e1da274edebfe76f65fbd51ad2f14898b95b
  // "abc" -> cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed8086072ba1e7cc2358baeca134c825a7

  // SHA-512
  // ""  -> cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e
  // "abc" -> ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f

  group('JsEncodeUtils', () {
    // ==================== md5Encode ====================
    group('md5Encode', () {
      test('empty string', () {
        expect(
          JsEncodeUtils.md5Encode(''),
          'd41d8cd98f00b204e9800998ecf8427e',
        );
      });

      test('single character "a"', () {
        expect(
          JsEncodeUtils.md5Encode('a'),
          '0cc175b9c0f1b6a831c399e269772661',
        );
      });

      test('"abc"', () {
        expect(
          JsEncodeUtils.md5Encode('abc'),
          '900150983cd24fb0d6963f7d28e17f72',
        );
      });

      test('"message digest"', () {
        expect(
          JsEncodeUtils.md5Encode('message digest'),
          'f96b697d7cb7938d525a2f31aaf161d0',
        );
      });

      test('alphabet "abcdefghijklmnopqrstuvwxyz"', () {
        expect(
          JsEncodeUtils.md5Encode('abcdefghijklmnopqrstuvwxyz'),
          'c3fcd3d76192e4007dfb496cca67e13b',
        );
      });

      test('result is always 32 hex characters', () {
        expect(JsEncodeUtils.md5Encode('').length, 32);
        expect(JsEncodeUtils.md5Encode('hello').length, 32);
        expect(JsEncodeUtils.md5Encode('a' * 1000).length, 32);
      });

      test('consistent results for same input', () {
        final r1 = JsEncodeUtils.md5Encode('test');
        final r2 = JsEncodeUtils.md5Encode('test');
        expect(r1, r2);
      });

      test('different inputs produce different hashes', () {
        final r1 = JsEncodeUtils.md5Encode('test1');
        final r2 = JsEncodeUtils.md5Encode('test2');
        expect(r1, isNot(equals(r2)));
      });

      test('Chinese characters', () {
        // MD5 of UTF-8 encoded "中文"
        final result = JsEncodeUtils.md5Encode('中文');
        expect(result.length, 32);
        expect(result, isNot(equals(JsEncodeUtils.md5Encode(''))));
      });

      test('special characters', () {
        final result = JsEncodeUtils.md5Encode('!@#\$%^&*()');
        expect(result.length, 32);
      });

      test('long string', () {
        final longStr = 'a' * 10000;
        final result = JsEncodeUtils.md5Encode(longStr);
        expect(result.length, 32);
      });
    });

    // ==================== md5Encode16 ====================
    group('md5Encode16', () {
      test('empty string - 16-char substring of MD5("")', () {
        // MD5("") = d41d8cd98f00b204e9800998ecf8427e
        // substring(8,24) = 8f00b204e9800998
        expect(
          JsEncodeUtils.md5Encode16(''),
          '8f00b204e9800998',
        );
      });

      test('"abc" - 16-char substring of MD5("abc")', () {
        // MD5("abc") = 900150983cd24fb0d6963f7d28e17f72
        // substring(8,24) = 3cd24fb0d6963f7d
        expect(
          JsEncodeUtils.md5Encode16('abc'),
          '3cd24fb0d6963f7d',
        );
      });

      test('result is always 16 characters', () {
        expect(JsEncodeUtils.md5Encode16('').length, 16);
        expect(JsEncodeUtils.md5Encode16('hello').length, 16);
        expect(JsEncodeUtils.md5Encode16('a' * 1000).length, 16);
      });

      test('md5Encode16 is substring of md5Encode', () {
        const input = 'test input';
        final full = JsEncodeUtils.md5Encode(input);
        final short = JsEncodeUtils.md5Encode16(input);
        expect(short, full.substring(8, 24));
      });

      test('Chinese characters', () {
        final result = JsEncodeUtils.md5Encode16('中文');
        expect(result.length, 16);
      });
    });

    // ==================== digestHex ====================
    group('digestHex', () {
      // --- MD5 ---
      group('MD5', () {
        test('empty string', () {
          expect(
            JsEncodeUtils.digestHex('', 'MD5'),
            'd41d8cd98f00b204e9800998ecf8427e',
          );
        });

        test('"abc"', () {
          expect(
            JsEncodeUtils.digestHex('abc', 'MD5'),
            '900150983cd24fb0d6963f7d28e17f72',
          );
        });

        test('matches md5Encode', () {
          const input = 'hello world';
          expect(
            JsEncodeUtils.digestHex(input, 'MD5'),
            JsEncodeUtils.md5Encode(input),
          );
        });

        test('case-insensitive algorithm name', () {
          const input = 'test';
          expect(
            JsEncodeUtils.digestHex(input, 'md5'),
            JsEncodeUtils.digestHex(input, 'MD5'),
          );
        });
      });

      // --- SHA-1 ---
      group('SHA-1', () {
        test('empty string', () {
          expect(
            JsEncodeUtils.digestHex('', 'SHA-1'),
            'da39a3ee5e6b4b0d3255bfef95601890afd80709',
          );
        });

        test('"abc"', () {
          expect(
            JsEncodeUtils.digestHex('abc', 'SHA-1'),
            'a9993e364706816aba3e25717850c26c9cd0d89d',
          );
        });

        test('SHA1 alias', () {
          const input = 'test';
          expect(
            JsEncodeUtils.digestHex(input, 'SHA1'),
            JsEncodeUtils.digestHex(input, 'SHA-1'),
          );
        });

        test('result length is 40 hex characters', () {
          expect(JsEncodeUtils.digestHex('data', 'SHA-1').length, 40);
        });
      });

      // --- SHA-256 ---
      group('SHA-256', () {
        test('empty string', () {
          expect(
            JsEncodeUtils.digestHex('', 'SHA-256'),
            'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
          );
        });

        test('"abc"', () {
          expect(
            JsEncodeUtils.digestHex('abc', 'SHA-256'),
            'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
          );
        });

        test('SHA256 alias', () {
          const input = 'test';
          expect(
            JsEncodeUtils.digestHex(input, 'SHA256'),
            JsEncodeUtils.digestHex(input, 'SHA-256'),
          );
        });

        test('result length is 64 hex characters', () {
          expect(JsEncodeUtils.digestHex('data', 'SHA-256').length, 64);
        });
      });

      // --- SHA-384 ---
      group('SHA-384', () {
        test('empty string', () {
          expect(
            JsEncodeUtils.digestHex('', 'SHA-384'),
            '38b060a751ac96384cd9327eb1b1e36a21fdb71114be07434c0cc7bf63f6e1da'
                '274edebfe76f65fbd51ad2f14898b95b',
          );
        });

        test('"abc"', () {
          expect(
            JsEncodeUtils.digestHex('abc', 'SHA-384'),
            'cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed'
                '8086072ba1e7cc2358baeca134c825a7',
          );
        });

        test('SHA384 alias', () {
          const input = 'test';
          expect(
            JsEncodeUtils.digestHex(input, 'SHA384'),
            JsEncodeUtils.digestHex(input, 'SHA-384'),
          );
        });

        test('result length is 96 hex characters', () {
          expect(JsEncodeUtils.digestHex('data', 'SHA-384').length, 96);
        });
      });

      // --- SHA-512 ---
      group('SHA-512', () {
        test('empty string', () {
          expect(
            JsEncodeUtils.digestHex('', 'SHA-512'),
            'cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce'
                '47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e',
          );
        });

        test('"abc"', () {
          expect(
            JsEncodeUtils.digestHex('abc', 'SHA-512'),
            'ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a'
                '2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f',
          );
        });

        test('SHA512 alias', () {
          const input = 'test';
          expect(
            JsEncodeUtils.digestHex(input, 'SHA512'),
            JsEncodeUtils.digestHex(input, 'SHA-512'),
          );
        });

        test('result length is 128 hex characters', () {
          expect(JsEncodeUtils.digestHex('data', 'SHA-512').length, 128);
        });
      });

      // --- Unsupported algorithm ---
      group('unsupported algorithm', () {
        test('throws UnsupportedError for unknown algorithm', () {
          expect(
            () => JsEncodeUtils.digestHex('data', 'UNKNOWN'),
            throwsA(isA<UnsupportedError>()),
          );
        });
      });

      // --- Edge cases across algorithms ---
      group('edge cases', () {
        test('Chinese characters with SHA-256', () {
          final result = JsEncodeUtils.digestHex('中文', 'SHA-256');
          expect(result.length, 64);
          // Verify it's different from empty string hash
          expect(
            result,
            isNot(equals(JsEncodeUtils.digestHex('', 'SHA-256'))),
          );
        });

        test('special characters with SHA-256', () {
          final result = JsEncodeUtils.digestHex('!@#\$%^&*()\n\t', 'SHA-256');
          expect(result.length, 64);
        });

        test('long string with SHA-256', () {
          final longStr = 'Hello, World! ' * 1000;
          final result = JsEncodeUtils.digestHex(longStr, 'SHA-256');
          expect(result.length, 64);
        });
      });
    });

    // ==================== digestBase64Str ====================
    group('digestBase64Str', () {
      test('MD5 of empty string', () {
        // MD5("") hex = d41d8cd98f00b204e9800998ecf8427e
        // bytes = [0xd4, 0x1d, 0x8c, 0xd9, 0x8f, 0x00, 0xb2, 0x04,
        //          0xe9, 0x80, 0x09, 0x98, 0xec, 0xf8, 0x42, 0x7e]
        final result = JsEncodeUtils.digestBase64Str('', 'MD5');
        // Verify by decoding base64 and comparing to known hex
        final decoded = base64Decode(result);
        final hexStr = decoded
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(hexStr, 'd41d8cd98f00b204e9800998ecf8427e');
      });

      test('MD5 of "abc"', () {
        final result = JsEncodeUtils.digestBase64Str('abc', 'MD5');
        final decoded = base64Decode(result);
        final hexStr = decoded
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(hexStr, '900150983cd24fb0d6963f7d28e17f72');
      });

      test('SHA-256 of empty string', () {
        final result = JsEncodeUtils.digestBase64Str('', 'SHA-256');
        final decoded = base64Decode(result);
        final hexStr = decoded
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(
          hexStr,
          'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
        );
      });

      test('SHA-256 of "abc"', () {
        final result = JsEncodeUtils.digestBase64Str('abc', 'SHA-256');
        final decoded = base64Decode(result);
        final hexStr = decoded
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(
          hexStr,
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
        );
      });

      test('SHA-1 of "abc"', () {
        final result = JsEncodeUtils.digestBase64Str('abc', 'SHA-1');
        final decoded = base64Decode(result);
        expect(decoded.length, 20); // SHA-1 = 20 bytes
      });

      test('SHA-384 of "abc"', () {
        final result = JsEncodeUtils.digestBase64Str('abc', 'SHA-384');
        final decoded = base64Decode(result);
        expect(decoded.length, 48); // SHA-384 = 48 bytes
      });

      test('SHA-512 of "abc"', () {
        final result = JsEncodeUtils.digestBase64Str('abc', 'SHA-512');
        final decoded = base64Decode(result);
        expect(decoded.length, 64); // SHA-512 = 64 bytes
      });

      test('SHA1 alias', () {
        const input = 'test';
        expect(
          JsEncodeUtils.digestBase64Str(input, 'SHA1'),
          JsEncodeUtils.digestBase64Str(input, 'SHA-1'),
        );
      });

      test('SHA256 alias', () {
        const input = 'test';
        expect(
          JsEncodeUtils.digestBase64Str(input, 'SHA256'),
          JsEncodeUtils.digestBase64Str(input, 'SHA-256'),
        );
      });

      test('SHA384 alias', () {
        const input = 'test';
        expect(
          JsEncodeUtils.digestBase64Str(input, 'SHA384'),
          JsEncodeUtils.digestBase64Str(input, 'SHA-384'),
        );
      });

      test('SHA512 alias', () {
        const input = 'test';
        expect(
          JsEncodeUtils.digestBase64Str(input, 'SHA512'),
          JsEncodeUtils.digestBase64Str(input, 'SHA-512'),
        );
      });

      test('consistent with digestHex for MD5', () {
        const input = 'hello world';
        final hexResult = JsEncodeUtils.digestHex(input, 'MD5');
        final base64Result = JsEncodeUtils.digestBase64Str(input, 'MD5');
        final decoded = base64Decode(base64Result);
        final hexFromBase64 = decoded
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(hexFromBase64, hexResult);
      });

      test('consistent with digestHex for SHA-256', () {
        const input = 'hello world';
        final hexResult = JsEncodeUtils.digestHex(input, 'SHA-256');
        final base64Result = JsEncodeUtils.digestBase64Str(input, 'SHA-256');
        final decoded = base64Decode(base64Result);
        final hexFromBase64 = decoded
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(hexFromBase64, hexResult);
      });

      test('throws UnsupportedError for unknown algorithm', () {
        expect(
          () => JsEncodeUtils.digestBase64Str('data', 'UNKNOWN'),
          throwsA(isA<UnsupportedError>()),
        );
      });

      test('Chinese characters', () {
        final result = JsEncodeUtils.digestBase64Str('中文', 'SHA-256');
        // Should be valid Base64
        expect(() => base64Decode(result), returnsNormally);
      });
    });

    // ==================== hmacHex ====================
    group('hmacHex', () {
      // Known HMAC-MD5 test vectors (RFC 2202)
      // Key: 0x0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b (16 bytes of 0x0b)
      // Data: "Hi There"
      // HMAC-MD5 = 9294727a3638bb1c13f48ef8158bfc9d

      test('HMAC-MD5 with known test vector', () {
        // Using key "key" and data "The quick brown fox jumps over the lazy dog"
        // We'll verify consistency and format instead
        const key = 'key';
        const data = 'data';
        final result = JsEncodeUtils.hmacHex(data, 'MD5', key);
        expect(result.length, 32); // MD5 = 16 bytes = 32 hex chars
      });

      test('HMAC-SHA256 result length', () {
        final result = JsEncodeUtils.hmacHex('data', 'SHA-256', 'key');
        expect(result.length, 64); // SHA-256 = 32 bytes = 64 hex chars
      });

      test('HMAC-SHA1 result length', () {
        final result = JsEncodeUtils.hmacHex('data', 'SHA-1', 'key');
        expect(result.length, 40); // SHA-1 = 20 bytes = 40 hex chars
      });

      test('HMAC-SHA384 result length', () {
        final result = JsEncodeUtils.hmacHex('data', 'SHA-384', 'key');
        expect(result.length, 96); // SHA-384 = 48 bytes = 96 hex chars
      });

      test('HMAC-SHA512 result length', () {
        final result = JsEncodeUtils.hmacHex('data', 'SHA-512', 'key');
        expect(result.length, 128); // SHA-512 = 64 bytes = 128 hex chars
      });

      test('HMAC-MD5 with RFC 2202 test vector', () {
        // RFC 2202 Test Case 1:
        // Key = 0x0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b (16 bytes)
        // Data = "Hi There"
        // HMAC-MD5 = 9294727a3638bb1c13f48ef8158bfc9d
        final keyBytes = List<int>.filled(16, 0x0b);
        final key = String.fromCharCodes(keyBytes);
        final result = JsEncodeUtils.hmacHex('Hi There', 'MD5', key);
        expect(result, '9294727a3638bb1c13f48ef8158bfc9d');
      });

      test('HMAC-SHA256 with RFC 4231 test vector 2', () {
        // RFC 4231 Test Case 2:
        // Key = "Jefe"
        // Data = "what do ya want for nothing?"
        // HMAC-SHA-256 = 5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843
        final result = JsEncodeUtils.hmacHex(
          'what do ya want for nothing?',
          'SHA-256',
          'Jefe',
        );
        expect(
          result,
          '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843',
        );
      });

      test('HMAC-SHA1 alias SHA1', () {
        const input = 'test';
        const key = 'key';
        expect(
          JsEncodeUtils.hmacHex(input, 'SHA1', key),
          JsEncodeUtils.hmacHex(input, 'SHA-1', key),
        );
      });

      test('HMAC-SHA256 alias SHA256', () {
        const input = 'test';
        const key = 'key';
        expect(
          JsEncodeUtils.hmacHex(input, 'SHA256', key),
          JsEncodeUtils.hmacHex(input, 'SHA-256', key),
        );
      });

      test('HMAC-SHA384 alias SHA384', () {
        const input = 'test';
        const key = 'key';
        expect(
          JsEncodeUtils.hmacHex(input, 'SHA384', key),
          JsEncodeUtils.hmacHex(input, 'SHA-384', key),
        );
      });

      test('HMAC-SHA512 alias SHA512', () {
        const input = 'test';
        const key = 'key';
        expect(
          JsEncodeUtils.hmacHex(input, 'SHA512', key),
          JsEncodeUtils.hmacHex(input, 'SHA-512', key),
        );
      });

      test('different keys produce different HMACs', () {
        const data = 'same data';
        final r1 = JsEncodeUtils.hmacHex(data, 'SHA-256', 'key1');
        final r2 = JsEncodeUtils.hmacHex(data, 'SHA-256', 'key2');
        expect(r1, isNot(equals(r2)));
      });

      test('different data produces different HMACs', () {
        const key = 'same key';
        final r1 = JsEncodeUtils.hmacHex('data1', 'SHA-256', key);
        final r2 = JsEncodeUtils.hmacHex('data2', 'SHA-256', key);
        expect(r1, isNot(equals(r2)));
      });

      test('consistent results for same input', () {
        final r1 = JsEncodeUtils.hmacHex('data', 'SHA-256', 'key');
        final r2 = JsEncodeUtils.hmacHex('data', 'SHA-256', 'key');
        expect(r1, r2);
      });

      test('empty data', () {
        final result = JsEncodeUtils.hmacHex('', 'SHA-256', 'key');
        expect(result.length, 64);
      });

      test('empty key throws（对齐 SecretKeySpec 的 "Empty key"）', () {
        // 原项目 HMac(algorithm, key.toByteArray()) -> new SecretKeySpec(key, algorithm)，
        // 空密钥抛 IllegalArgumentException（JDK 25 + hutool 5.8.22 实测
        // `HmacSHA256` 等全部算法都是 <err:IllegalArgumentException>）。
        // legava 早期版本会拿空密钥算出一个 HMAC（且算法还可能回落成 SHA-256），
        // 与原项目不一致，这里按原项目抛异常。
        expect(
          () => JsEncodeUtils.hmacHex('data', 'SHA-256', ''),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('Chinese characters in data and key', () {
        final result = JsEncodeUtils.hmacHex('中文数据', 'SHA-256', '密钥');
        expect(result.length, 64);
      });

      test('throws UnsupportedError for unknown algorithm', () {
        expect(
          () => JsEncodeUtils.hmacHex('data', 'UNKNOWN', 'key'),
          throwsA(isA<UnsupportedError>()),
        );
      });
    });

    // ==================== hmacBase64 ====================
    group('hmacBase64', () {
      test('HMAC-MD5 result is valid Base64', () {
        final result = JsEncodeUtils.hmacBase64('data', 'MD5', 'key');
        expect(() => base64Decode(result), returnsNormally);
      });

      test('HMAC-SHA256 result is valid Base64', () {
        final result = JsEncodeUtils.hmacBase64('data', 'SHA-256', 'key');
        expect(() => base64Decode(result), returnsNormally);
      });

      test('HMAC-SHA256 decoded length is 32 bytes', () {
        final result = JsEncodeUtils.hmacBase64('data', 'SHA-256', 'key');
        final decoded = base64Decode(result);
        expect(decoded.length, 32);
      });

      test('HMAC-MD5 decoded length is 16 bytes', () {
        final result = JsEncodeUtils.hmacBase64('data', 'MD5', 'key');
        final decoded = base64Decode(result);
        expect(decoded.length, 16);
      });

      test('HMAC-SHA1 decoded length is 20 bytes', () {
        final result = JsEncodeUtils.hmacBase64('data', 'SHA-1', 'key');
        final decoded = base64Decode(result);
        expect(decoded.length, 20);
      });

      test('HMAC-SHA384 decoded length is 48 bytes', () {
        final result = JsEncodeUtils.hmacBase64('data', 'SHA-384', 'key');
        final decoded = base64Decode(result);
        expect(decoded.length, 48);
      });

      test('HMAC-SHA512 decoded length is 64 bytes', () {
        final result = JsEncodeUtils.hmacBase64('data', 'SHA-512', 'key');
        final decoded = base64Decode(result);
        expect(decoded.length, 64);
      });

      test('consistent with hmacHex for SHA-256', () {
        const data = 'hello world';
        const key = 'secret key';
        final hexResult = JsEncodeUtils.hmacHex(data, 'SHA-256', key);
        final base64Result = JsEncodeUtils.hmacBase64(data, 'SHA-256', key);
        final decoded = base64Decode(base64Result);
        final hexFromBase64 = decoded
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(hexFromBase64, hexResult);
      });

      test('consistent with hmacHex for MD5', () {
        const data = 'hello world';
        const key = 'secret key';
        final hexResult = JsEncodeUtils.hmacHex(data, 'MD5', key);
        final base64Result = JsEncodeUtils.hmacBase64(data, 'MD5', key);
        final decoded = base64Decode(base64Result);
        final hexFromBase64 = decoded
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(hexFromBase64, hexResult);
      });

      test('HMAC-SHA256 with RFC 4231 test vector 2 (Base64)', () {
        // RFC 4231 Test Case 2:
        // Key = "Jefe"
        // Data = "what do ya want for nothing?"
        // HMAC-SHA-256 hex = 5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843
        final result = JsEncodeUtils.hmacBase64(
          'what do ya want for nothing?',
          'SHA-256',
          'Jefe',
        );
        final decoded = base64Decode(result);
        final hexStr = decoded
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(
          hexStr,
          '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843',
        );
      });

      test('SHA1 alias', () {
        const data = 'test';
        const key = 'key';
        expect(
          JsEncodeUtils.hmacBase64(data, 'SHA1', key),
          JsEncodeUtils.hmacBase64(data, 'SHA-1', key),
        );
      });

      test('SHA256 alias', () {
        const data = 'test';
        const key = 'key';
        expect(
          JsEncodeUtils.hmacBase64(data, 'SHA256', key),
          JsEncodeUtils.hmacBase64(data, 'SHA-256', key),
        );
      });

      test('SHA384 alias', () {
        const data = 'test';
        const key = 'key';
        expect(
          JsEncodeUtils.hmacBase64(data, 'SHA384', key),
          JsEncodeUtils.hmacBase64(data, 'SHA-384', key),
        );
      });

      test('SHA512 alias', () {
        const data = 'test';
        const key = 'key';
        expect(
          JsEncodeUtils.hmacBase64(data, 'SHA512', key),
          JsEncodeUtils.hmacBase64(data, 'SHA-512', key),
        );
      });

      test('throws UnsupportedError for unknown algorithm', () {
        expect(
          () => JsEncodeUtils.hmacBase64('data', 'UNKNOWN', 'key'),
          throwsA(isA<UnsupportedError>()),
        );
      });

      test('Chinese characters', () {
        final result = JsEncodeUtils.hmacBase64('中文数据', 'SHA-256', '密钥');
        expect(() => base64Decode(result), returnsNormally);
      });

      test('empty data and key throws（对齐 SecretKeySpec 的 "Empty key"）', () {
        // 同上：空密钥在原项目里就是抛 IllegalArgumentException。
        expect(
          () => JsEncodeUtils.hmacBase64('', 'SHA-256', ''),
          throwsA(isA<ArgumentError>()),
        );
      });

      test('empty data with non-empty key', () {
        final result = JsEncodeUtils.hmacBase64('', 'SHA-256', 'key');
        expect(() => base64Decode(result), returnsNormally);
      });
    });
  });
}
