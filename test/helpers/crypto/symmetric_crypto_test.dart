// 由 JDK 25 + hutool-crypto 5.8.22 对拍生成的夹具（见
// legava_architecture_review.md「待办 34」）。
//
// 原项目把书源传的 transformation **原样**交给 `Cipher.getInstance`，
// 所以书源写的是 JCE 名（`AES/ECB/PKCS7Padding` 等），不是 pointycastle 名。
// 本文件覆盖两轮原文：块长整数倍的 `0123456789abcdef` 与不整除的 `hello`。
//
// 说明：这里用 `package:test` 而不是 `flutter_test`，因为本机 `flutter test`
// 常因环境故障（OS error 231）跑不起来，纯 dart 才能验证。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:legava/helpers/crypto/symmetric_crypto.dart';

/// 与 Java 侧 SymProbe.mk() 一致：`a`, `b`, `c` ... 循环
Uint8List mk(int n) {
  final b = Uint8List(n);
  for (var i = 0; i < n; i++) {
    b[i] = 'a'.codeUnitAt(0) + (i % 26);
  }
  return b;
}

SymmetricCrypto crypto(String t, int keyLen, int ivLen) =>
    SymmetricCrypto(t, mk(keyLen), ivLen > 0 ? mk(ivLen) : null);

String hexOf(Uint8List bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Uint8List unhex(String hex) {
  final out = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < hex.length; i += 2) {
    out[i ~/ 2] = int.parse(hex.substring(i, i + 2), radix: 16);
  }
  return out;
}

void main() {
  group('transformation 对拍：''块长整数倍 0123456789abcdef', () {
    test('AES/ECB/PKCS7Padding', () {
      final c = crypto('AES/ECB/PKCS7Padding', 16, 0);
      expect(hexOf(c.encrypt('0123456789abcdef')), '747f22502381a3fb7eb0cb42cb5f66128e64ce873f174dbb2423fcd814580e15');
      expect(c.decrypt(unhex('747f22502381a3fb7eb0cb42cb5f66128e64ce873f174dbb2423fcd814580e15')), '0123456789abcdef');
    });

    test('AES/ECB/PKCS5Padding', () {
      final c = crypto('AES/ECB/PKCS5Padding', 16, 0);
      expect(hexOf(c.encrypt('0123456789abcdef')), '747f22502381a3fb7eb0cb42cb5f66128e64ce873f174dbb2423fcd814580e15');
      expect(c.decrypt(unhex('747f22502381a3fb7eb0cb42cb5f66128e64ce873f174dbb2423fcd814580e15')), '0123456789abcdef');
    });

    test('AES/ECB/NoPadding', () {
      final c = crypto('AES/ECB/NoPadding', 16, 0);
      expect(hexOf(c.encrypt('0123456789abcdef')), '747f22502381a3fb7eb0cb42cb5f6612');
      expect(c.decrypt(unhex('747f22502381a3fb7eb0cb42cb5f6612')), '0123456789abcdef');
    });

    test('AES/ECB/ZeroPadding', () {
      final c = crypto('AES/ECB/ZeroPadding', 16, 0);
      expect(hexOf(c.encrypt('0123456789abcdef')), '747f22502381a3fb7eb0cb42cb5f6612');
      expect(c.decrypt(unhex('747f22502381a3fb7eb0cb42cb5f6612')), '0123456789abcdef');
    });

    test('AES/CBC/PKCS7Padding', () {
      final c = crypto('AES/CBC/PKCS7Padding', 16, 16);
      expect(hexOf(c.encrypt('0123456789abcdef')), '21323566aa3dc8dcae7eb46a3ada0af7cc83bd1ea2bc74c3001e21fab504dce9');
      expect(c.decrypt(unhex('21323566aa3dc8dcae7eb46a3ada0af7cc83bd1ea2bc74c3001e21fab504dce9')), '0123456789abcdef');
    });

    test('AES/CBC/PKCS5Padding', () {
      final c = crypto('AES/CBC/PKCS5Padding', 16, 16);
      expect(hexOf(c.encrypt('0123456789abcdef')), '21323566aa3dc8dcae7eb46a3ada0af7cc83bd1ea2bc74c3001e21fab504dce9');
      expect(c.decrypt(unhex('21323566aa3dc8dcae7eb46a3ada0af7cc83bd1ea2bc74c3001e21fab504dce9')), '0123456789abcdef');
    });

    test('AES/CBC/NoPadding', () {
      final c = crypto('AES/CBC/NoPadding', 16, 16);
      expect(hexOf(c.encrypt('0123456789abcdef')), '21323566aa3dc8dcae7eb46a3ada0af7');
      expect(c.decrypt(unhex('21323566aa3dc8dcae7eb46a3ada0af7')), '0123456789abcdef');
    });

    test('AES/CFB/NoPadding', () {
      final c = crypto('AES/CFB/NoPadding', 16, 16);
      expect(hexOf(c.encrypt('0123456789abcdef')), '99221b9cad92bb3596f81d321433cf89');
      expect(c.decrypt(unhex('99221b9cad92bb3596f81d321433cf89')), '0123456789abcdef');
    });

    test('AES/OFB/NoPadding', () {
      final c = crypto('AES/OFB/NoPadding', 16, 16);
      expect(hexOf(c.encrypt('0123456789abcdef')), '99221b9cad92bb3596f81d321433cf89');
      expect(c.decrypt(unhex('99221b9cad92bb3596f81d321433cf89')), '0123456789abcdef');
    });

    test('AES/CTR/NoPadding', () {
      final c = crypto('AES/CTR/NoPadding', 16, 16);
      expect(hexOf(c.encrypt('0123456789abcdef')), '99221b9cad92bb3596f81d321433cf89');
      expect(c.decrypt(unhex('99221b9cad92bb3596f81d321433cf89')), '0123456789abcdef');
    });

    test('DES/ECB/PKCS5Padding', () {
      final c = crypto('DES/ECB/PKCS5Padding', 8, 0);
      expect(hexOf(c.encrypt('0123456789abcdef')), 'b39fbd94c4e7c2aabed668dcdb75da14241bc91e5e55b3d6');
      expect(c.decrypt(unhex('b39fbd94c4e7c2aabed668dcdb75da14241bc91e5e55b3d6')), '0123456789abcdef');
    });

    test('DES/CBC/PKCS5Padding', () {
      final c = crypto('DES/CBC/PKCS5Padding', 8, 8);
      expect(hexOf(c.encrypt('0123456789abcdef')), '9577ea1c831c2ac577870a1fcca8bd76f73f0020b404345a');
      expect(c.decrypt(unhex('9577ea1c831c2ac577870a1fcca8bd76f73f0020b404345a')), '0123456789abcdef');
    });

    test('DESede/ECB/PKCS5Padding', () {
      final c = crypto('DESede/ECB/PKCS5Padding', 24, 0);
      expect(hexOf(c.encrypt('0123456789abcdef')), '96bd1a9e8d93a6f8fc129edc5b75973015408d6fe15805a3');
      expect(c.decrypt(unhex('96bd1a9e8d93a6f8fc129edc5b75973015408d6fe15805a3')), '0123456789abcdef');
    });

    test('DESede/CBC/PKCS5Padding', () {
      final c = crypto('DESede/CBC/PKCS5Padding', 24, 8);
      expect(hexOf(c.encrypt('0123456789abcdef')), '8123d8768cbfc75c480fd304f32b1b9a2140006bd3fee89c');
      expect(c.decrypt(unhex('8123d8768cbfc75c480fd304f32b1b9a2140006bd3fee89c')), '0123456789abcdef');
    });

    test('AES', () {
      final c = crypto('AES', 16, 0);
      expect(hexOf(c.encrypt('0123456789abcdef')), '747f22502381a3fb7eb0cb42cb5f66128e64ce873f174dbb2423fcd814580e15');
      expect(c.decrypt(unhex('747f22502381a3fb7eb0cb42cb5f66128e64ce873f174dbb2423fcd814580e15')), '0123456789abcdef');
    });

  });

  group('transformation 对拍：''不整除 hello', () {
    test('AES/ECB/PKCS7Padding', () {
      final c = crypto('AES/ECB/PKCS7Padding', 16, 0);
      expect(hexOf(c.encrypt('hello')), '0805ffcc36ff55dbbfd3addaedf13ea9');
      expect(c.decrypt(unhex('0805ffcc36ff55dbbfd3addaedf13ea9')), 'hello');
    });

    test('AES/ECB/PKCS5Padding', () {
      final c = crypto('AES/ECB/PKCS5Padding', 16, 0);
      expect(hexOf(c.encrypt('hello')), '0805ffcc36ff55dbbfd3addaedf13ea9');
      expect(c.decrypt(unhex('0805ffcc36ff55dbbfd3addaedf13ea9')), 'hello');
    });

    test('AES/ECB/NoPadding —— 原项目同样失败', () {
      final c = crypto('AES/ECB/NoPadding', 16, 0);
      expect(() => c.encrypt('hello'), throwsA(isA<ArgumentError>()));
    });

    test('AES/ECB/ZeroPadding', () {
      final c = crypto('AES/ECB/ZeroPadding', 16, 0);
      expect(hexOf(c.encrypt('hello')), '351ee5a5e69bc8b594f1cba76ab0b5a3');
      expect(c.decrypt(unhex('351ee5a5e69bc8b594f1cba76ab0b5a3')), 'hello');
    });

    test('AES/CBC/PKCS7Padding', () {
      final c = crypto('AES/CBC/PKCS7Padding', 16, 16);
      expect(hexOf(c.encrypt('hello')), 'cddbbd0761a5c69b5c363e0ea6e3bc8e');
      expect(c.decrypt(unhex('cddbbd0761a5c69b5c363e0ea6e3bc8e')), 'hello');
    });

    test('AES/CBC/PKCS5Padding', () {
      final c = crypto('AES/CBC/PKCS5Padding', 16, 16);
      expect(hexOf(c.encrypt('hello')), 'cddbbd0761a5c69b5c363e0ea6e3bc8e');
      expect(c.decrypt(unhex('cddbbd0761a5c69b5c363e0ea6e3bc8e')), 'hello');
    });

    test('AES/CBC/NoPadding —— 原项目同样失败', () {
      final c = crypto('AES/CBC/NoPadding', 16, 16);
      expect(() => c.encrypt('hello'), throwsA(isA<ArgumentError>()));
    });

    test('AES/CFB/NoPadding', () {
      final c = crypto('AES/CFB/NoPadding', 16, 16);
      expect(hexOf(c.encrypt('hello')), 'c17645c3f6');
      expect(c.decrypt(unhex('c17645c3f6')), 'hello');
    });

    test('AES/OFB/NoPadding', () {
      final c = crypto('AES/OFB/NoPadding', 16, 16);
      expect(hexOf(c.encrypt('hello')), 'c17645c3f6');
      expect(c.decrypt(unhex('c17645c3f6')), 'hello');
    });

    test('AES/CTR/NoPadding', () {
      final c = crypto('AES/CTR/NoPadding', 16, 16);
      expect(hexOf(c.encrypt('hello')), 'c17645c3f6');
      expect(c.decrypt(unhex('c17645c3f6')), 'hello');
    });

    test('DES/ECB/PKCS5Padding', () {
      final c = crypto('DES/ECB/PKCS5Padding', 8, 0);
      expect(hexOf(c.encrypt('hello')), '48f8ddac080a0698');
      expect(c.decrypt(unhex('48f8ddac080a0698')), 'hello');
    });

    test('DES/CBC/PKCS5Padding', () {
      final c = crypto('DES/CBC/PKCS5Padding', 8, 8);
      expect(hexOf(c.encrypt('hello')), '0c639a1c336e466f');
      expect(c.decrypt(unhex('0c639a1c336e466f')), 'hello');
    });

    test('DESede/ECB/PKCS5Padding', () {
      final c = crypto('DESede/ECB/PKCS5Padding', 24, 0);
      expect(hexOf(c.encrypt('hello')), 'dda16d7f41f063a0');
      expect(c.decrypt(unhex('dda16d7f41f063a0')), 'hello');
    });

    test('DESede/CBC/PKCS5Padding', () {
      final c = crypto('DESede/CBC/PKCS5Padding', 24, 8);
      expect(hexOf(c.encrypt('hello')), '96d9f876c7a6239c');
      expect(c.decrypt(unhex('96d9f876c7a6239c')), 'hello');
    });

    test('AES', () {
      final c = crypto('AES', 16, 0);
      expect(hexOf(c.encrypt('hello')), '0805ffcc36ff55dbbfd3addaedf13ea9');
      expect(c.decrypt(unhex('0805ffcc36ff55dbbfd3addaedf13ea9')), 'hello');
    });

  });

  group('JCE transformation 的缺省与大小写', () {
    test('只写算法时默认 ECB + PKCS5Padding（Cipher.getInstance 规则）', () {
      expect(
        hexOf(crypto('AES', 16, 0).encrypt('0123456789abcdef')),
        hexOf(crypto('AES/ECB/PKCS5Padding', 16, 0).encrypt('0123456789abcdef')),
      );
    });

    test('只写两段时 padding 默认 PKCS5Padding', () {
      expect(
        hexOf(crypto('AES/CBC', 16, 16).encrypt('0123456789abcdef')),
        hexOf(
            crypto('AES/CBC/PKCS5Padding', 16, 16).encrypt('0123456789abcdef')),
      );
    });

    test('大小写不敏感', () {
      final x = hexOf(
          crypto('AES/ECB/PKCS7Padding', 16, 0).encrypt('0123456789abcdef'));
      expect(hexOf(crypto('aes/ecb/pkcs7padding', 16, 0)
          .encrypt('0123456789abcdef')), x);
      expect(hexOf(crypto('Aes/Ecb/Pkcs7Padding', 16, 0)
          .encrypt('0123456789abcdef')), x);
    });

    test('PKCS7Padding 与 PKCS5Padding 等价', () {
      expect(
        hexOf(
            crypto('AES/ECB/PKCS7Padding', 16, 0).encrypt('0123456789abcdef')),
        hexOf(
            crypto('AES/ECB/PKCS5Padding', 16, 0).encrypt('0123456789abcdef')),
      );
    });

    test('3DES 与 DESede 等价', () {
      expect(
        hexOf(crypto('3DES/ECB/PKCS5Padding', 24, 0)
            .encrypt('0123456789abcdef')),
        hexOf(crypto('DESede/ECB/PKCS5Padding', 24, 0)
            .encrypt('0123456789abcdef')),
      );
    });
  });

  group('ZeroPadding（对齐 hutool 的 isZeroPadding 特判）', () {
    test('已整除时不再补一整块', () {
      // 16 字节明文对 AES 已整除：ZeroPadding 不补，密文长度 == 16
      final c = crypto('AES/ECB/ZeroPadding', 16, 0);
      expect(c.encrypt('0123456789abcdef').length, 16);
    });

    test('未整除时补 0 到块倍数', () {
      final c = crypto('AES/ECB/ZeroPadding', 16, 0);
      expect(c.encrypt('hello').length, 16);
    });

    test('解密去掉末尾所有的 0', () {
      final c = crypto('AES/ECB/ZeroPadding', 16, 0);
      // 明文以 '0' 结尾时，hutool 会把它一并去掉（这是原项目的行为）
      expect(c.decrypt(c.encrypt('hello')), 'hello');
    });
  });

  group('解密输入：Hex 与 Base64', () {
    test('Hex 密文', () {
      final c = crypto('AES/ECB/PKCS7Padding', 16, 0);
      final hex = hexOf(c.encrypt('0123456789abcdef'));
      expect(c.decrypt(hex), '0123456789abcdef');
    });

    test('Base64 密文', () {
      final c = crypto('AES/ECB/PKCS7Padding', 16, 0);
      final b64 = base64Encode(c.encrypt('0123456789abcdef'));
      expect(c.decrypt(b64), '0123456789abcdef');
    });

    test('两种写法解出同一份字节', () {
      final c = crypto('AES/ECB/PKCS7Padding', 16, 0);
      final enc = c.encrypt('0123456789abcdef');
      expect(c.decrypt(hexOf(enc)), c.decrypt(base64Encode(enc)));
    });
  });

  group('不支持的组合（明确抛 UnsupportedError，不静默）', () {
    for (final t in [
      'AES/ECB/ISO10126Padding',
      'AES/GCM/NoPadding',
      'AES/ECB/PKCS1Padding',
      'Blowfish/ECB/PKCS5Padding',
      'SM4/ECB/PKCS5Padding',
      'RC4',
      'AES/XYZ/PKCS5Padding',
    ]) {
      test(t, () {
        expect(() => SymmetricCrypto(t, mk(16)), throwsA(isA<UnsupportedError>()));
      });
    }

    test('DES 不支持 CTR（dart_des 仅 ECB/CBC）', () {
      expect(() => crypto('DES/CTR/NoPadding', 8, 8).encrypt('0123456789abcdef'),
          throwsA(isA<UnsupportedError>()));
    });
  });
}
