/// hutool 摘要 / HMAC 算法解析测试
///
/// 期望值全部取自 **JDK 25 + hutool-crypto 5.8.22 实测**：按
/// `DigestUtil.digester(algo).digest(data)` 与
/// `new HMac(algo, key.getBytes(UTF_8)).digest(data)` 逐条跑出来的
/// （496 组：18 个摘要算法 × 8 条数据 + 11 个 Mac 算法 × 4 个密钥 × 8 条数据，
/// 对齐后 **值差异 0**）。
///
/// 之所以要按 JCA 算法名解析而不是写死几个：原项目把算法名**直接**交给
/// `MessageDigest.getInstance` / `Mac.getInstance`，而 JCA 的 Mac 名是
/// `Hmac<摘要名>`（`HmacSHA256`），legava 旧实现只认裸名 `SHA256`，
/// `java.HMacHex(data, "HmacSHA256", key)` 这种书源写法会直接抛
/// `UnsupportedError`。
library;

import 'package:legava/utils/hutool_digest.dart';
import 'package:test/test.dart';

void main() {
  group('digestHex —— DigestUtil.digester(algorithm).digestHex(data)', () {
    test('MD5', () {
      expect(HutoolDigest.digestHex('MD5', 'abc'),
          '900150983cd24fb0d6963f7d28e17f72');
      expect(HutoolDigest.digestHex('MD5', ''),
          'd41d8cd98f00b204e9800998ecf8427e');
      // JCA 算法名大小写不敏感
      expect(HutoolDigest.digestHex('md5', 'abc'),
          '900150983cd24fb0d6963f7d28e17f72');
    });

    test('SHA / SHA1 / SHA-1 是同一个算法（JCA 别名）', () {
      const expected = 'a9993e364706816aba3e25717850c26c9cd0d89d';
      expect(HutoolDigest.digestHex('SHA', 'abc'), expected);
      expect(HutoolDigest.digestHex('SHA1', 'abc'), expected);
      expect(HutoolDigest.digestHex('SHA-1', 'abc'), expected);
      expect(HutoolDigest.digestHex('SHA-1', ''),
          'da39a3ee5e6b4b0d3255bfef95601890afd80709');
    });

    test('SHA-224 / SHA-256 / SHA-384 / SHA-512', () {
      expect(HutoolDigest.digestHex('SHA-224', 'abc'),
          '23097d223405d8228642a477bda255b32aadbce4bda0b3f7e36c9da7');
      expect(HutoolDigest.digestHex('SHA-256', 'abc'),
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
      expect(HutoolDigest.digestHex('SHA-256', ''),
          'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
      // 连字符可省（书源常写 "sha256"）
      expect(HutoolDigest.digestHex('sha-256', 'abc'),
          HutoolDigest.digestHex('SHA256', 'abc'));
      expect(HutoolDigest.digestHex('SHA-384', 'abc'),
          'cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed'
              '8086072ba1e7cc2358baeca134c825a7');
      expect(HutoolDigest.digestHex('SHA-512', 'abc'),
          'ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a'
              '2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f');
    });

    test('SHA3-256（旧实现的 switch 里没有）', () {
      expect(HutoolDigest.digestHex('SHA3-256', 'abc'),
          '3a985da74fe225b2045c172d6bd390bd855f086e3e9d525b46bfe24511431532');
    });

    test('MD2（旧实现的 switch 里没有）', () {
      expect(HutoolDigest.digestHex('MD2', 'abc'),
          'da853b0d3f88d99b30283a69e6ded6bb');
      expect(HutoolDigest.digestHex('MD2', ''),
          '8350e5a3e24c153df2275c9f80692773');
    });

    test('非 ASCII 按 UTF-8 取字节', () {
      expect(HutoolDigest.digestHex('MD5', '中文'),
          'a7bac2239fcdcb3a067903d8077c4a07');
    });

    test('无法识别的算法抛 UnsupportedError（对齐 NoSuchAlgorithmException）', () {
      expect(() => HutoolDigest.digestHex('UNKNOWN', 'data'),
          throwsA(isA<UnsupportedError>()));
      expect(() => HutoolDigest.digestHex('SHA2-256', 'data'),
          throwsA(isA<UnsupportedError>()));
    });
  });

  group('digestBase64Str —— Base64.encodeToString(digest, NO_WRAP)', () {
    test('标准 base64，带 = 填充、无换行', () {
      expect(HutoolDigest.digestBase64('MD5', ''),
          '1B2M2Y8AsgTpgAmY7PhCfg==');
      expect(HutoolDigest.digestBase64('SHA-256', 'abc'),
          'ungWv48Bz+pBQUDeXa4iI7ADYaOWF3qctBD/YfIAFa0=');
      expect(HutoolDigest.digestBase64('SHA-1', 'abc'),
          'qZk+NkcGgWq6PiVxeFDCbJzQ2J0=');
      expect(HutoolDigest.digestBase64('SHA-512', ''),
          'z4PhNX7vuL3xVChQ1m2AB9Yg5AULVxXcg/SpIdNs6c5H0NE8XYXysP+DGNKHfuwv'
              'Y7kxvUdBeoGlODJ6+SfaPg==');
    });
  });

  group('hmacHex —— HMac(algorithm, key).digestHex(data)', () {
    test('JCA 的 Mac 名是 Hmac<摘要名>', () {
      expect(HutoolDigest.hmacHex('HmacMD5', 'abc', 'key'),
          'd2fe98063f876b03193afb49b4979591');
      expect(HutoolDigest.hmacHex('HmacSHA1', 'abc', 'key'),
          '4fd0b215276ef12f2b3e4c8ecac2811498b656fc');
      expect(HutoolDigest.hmacHex('HmacSHA256', 'abc', 'key'),
          '9c196e32dc0175f86f4b1cb89289d6619de6bee699e4c378e68309ed97a1a6ab');
      expect(HutoolDigest.hmacHex('HmacSHA256', '', 'key'),
          '5d5d139563c95b5967b9bd9a8c9b233a9dedb45072794cd232dc1b74832607d0');
      expect(HutoolDigest.hmacHex('HmacSHA384', 'abc', 'key'),
          '30ddb9c8f347cffbfb44e519d814f074cf4047a55d6f563324f1c6a33920e5ed'
              'fb2a34bac60bdc96cd33a95623d7d638');
      expect(HutoolDigest.hmacHex('HmacSHA512', 'abc', 'secret'),
          '18c4d2edb7dc012d4ade387e587ab7c52f50a384529f3e368392a1b0b16183f4'
              '0a62fe814cba2a049d9b0e72b7aac932006a2f6d77fa7b76aede1bd63d888241');
      expect(HutoolDigest.hmacHex('HmacSHA3-256', 'abc', 'key'),
          '09b6dbab8d11795ca7c8d82f1cf91682013c7cb980abbb25473be4ae7f7b5683');
    });

    test('算法名大小写不敏感', () {
      expect(HutoolDigest.hmacHex('hmacsha256', 'abc', 'key'),
          HutoolDigest.hmacHex('HmacSHA256', 'abc', 'key'));
    });

    test('key 与 data 都按 UTF-8 取字节', () {
      expect(HutoolDigest.hmacHex('HmacSHA256', '中文', '中文密钥'),
          '02bdd5e76357c7277f5223af4b1387bcb9183f01bf0346ce3e89e0061305e592');
      expect(HutoolDigest.hmacHex('HmacSHA256', '中文', 'key'),
          'cca018d4410ee005a70b767ef3660164fa5815b4cc8da1a391af17e338ee1cfe');
    });

    test('空密钥抛异常（对齐 SecretKeySpec 的 IllegalArgumentException）', () {
      expect(() => HutoolDigest.hmacHex('HmacSHA256', 'abc', ''),
          throwsA(isA<ArgumentError>()));
    });

    test('无法识别的算法抛 UnsupportedError', () {
      expect(() => HutoolDigest.hmacHex('UNKNOWN', 'abc', 'key'),
          throwsA(isA<UnsupportedError>()));
    });
  });

  group('hmacBase64 —— Base64.encodeToString(mac, NO_WRAP)', () {
    test('标准 base64', () {
      expect(HutoolDigest.hmacBase64('HmacMD5', 'abc', 'key'),
          '0v6YBj+HawMZOvtJtJeVkQ==');
      expect(HutoolDigest.hmacBase64('HmacSHA256', 'abc', 'key'),
          'nBluMtwBdfhvSxy4konWYZ3mvuaZ5MN45oMJ7Zehpqs=');
    });
  });
}
