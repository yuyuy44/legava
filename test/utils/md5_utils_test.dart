import 'package:test/test.dart';
import 'package:legava_flutter/utils/md5_utils.dart';

void main() {
  group('MD5Utils', () {
    group('md5Encode', () {
      test('encodes empty string', () {
        final result = MD5Utils.md5Encode('');
        expect(result, 'd41d8cd98f00b204e9800998ecf8427e');
      });

      test('encodes hello', () {
        final result = MD5Utils.md5Encode('hello');
        expect(result, '5d41402abc4b2a76b9719d911017c592');
      });

      test('consistent results', () {
        final r1 = MD5Utils.md5Encode('test');
        final r2 = MD5Utils.md5Encode('test');
        expect(r1, r2);
      });

      test('different inputs produce different hashes', () {
        final r1 = MD5Utils.md5Encode('test1');
        final r2 = MD5Utils.md5Encode('test2');
        expect(r1, isNot(equals(r2)));
      });

      test('result length is 32', () {
        expect(MD5Utils.md5Encode('any input').length, 32);
      });
    });

    group('md5Encode16', () {
      test('returns 16 character substring', () {
        final result = MD5Utils.md5Encode16('hello');
        expect(result.length, 16);
      });

      test('is substring of full MD5', () {
        final full = MD5Utils.md5Encode('hello');
        final short = MD5Utils.md5Encode16('hello');
        expect(full.substring(8, 24), short);
      });
    });

    group('md5EncodeBytes', () {
      test('encodes byte array', () {
        final result = MD5Utils.md5EncodeBytes([72, 101, 108, 108, 111]); // "Hello"
        expect(result, isNotEmpty);
        expect(result.length, 32);
      });
    });
  });
}
