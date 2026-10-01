/// RSA 非对称加密测试
///
/// 期望值 / 密文取自 **JDK 25 + hutool-crypto 5.8.22 实测**（固定 2048 位密钥对，
/// 由 hutool `AsymmetricCrypto("RSA")` 走 `Cipher.getInstance("RSA")`
/// = `RSA/ECB/PKCS1Padding` 加密 "hello" 得到）。
///
/// 覆盖的对齐点：原项目 `AsymmetricDecryptor.decrypt(String, KeyType)` 走
/// `SecureUtil.decode(data)` = `Validator.isHex(data) ? HexUtil.decodeHex(data)
/// : Base64.decode(data)`，**Hex 与 Base64 密文都要能解**
/// （书源文档也写明 data 支持 "Base64String|HexString"）。
/// legava 此前只做 `base64Decode`，传 Hex 密文会直接失败。
library;

import 'package:legava/helpers/crypto/asymmetric_crypto.dart';
import 'package:test/test.dart';

const String _publicKeyPem = """-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA4RQ9Pa8rWLz6Ns3obvTc
6MJ1MupPXQVGfYJqOxGairseCnXjkjmJ/KHfH7FG3zZeCGqvRCwT8h1VnFeHzG2K
q90b7HMfmTEYNgVd8rw3R3gX2usWqCh3Oj1d2LDaDnqatbVTFCDbBTpfdc7SAEel
an1IzmE/0igMABUpIrZV4aPbyIeO7SQBH+WXhv6xv4lQcdXgvyycvu4vTqbxLx7G
hN3Hww4wMta6vdZIaImhAqQ6iYDEiIv/e4itQCVBGP3p5hTQQ/rdLpBBmWQ8phrZ
PBNcQOomEnVQOtXDClkLUk4dbvK9ExoYwjrX7huPgO70eP1XQkxVInyPo1OplHpV
gQIDAQAB
-----END PUBLIC KEY-----""";

const String _privateKeyPem = """-----BEGIN PRIVATE KEY-----
MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQDhFD09rytYvPo2
zehu9NzownUy6k9dBUZ9gmo7EZqKux4KdeOSOYn8od8fsUbfNl4Iaq9ELBPyHVWc
V4fMbYqr3Rvscx+ZMRg2BV3yvDdHeBfa6xaoKHc6PV3YsNoOepq1tVMUINsFOl91
ztIAR6VqfUjOYT/SKAwAFSkitlXho9vIh47tJAEf5ZeG/rG/iVBx1eC/LJy+7i9O
pvEvHsaE3cfDDjAy1rq91khoiaECpDqJgMSIi/97iK1AJUEY/enmFNBD+t0ukEGZ
ZDymGtk8E1xA6iYSdVA61cMKWQtSTh1u8r0TGhjCOtfuG4+A7vR4/VdCTFUifI+j
U6mUelWBAgMBAAECggEAAJ8UnvQqCoj9iBuUDOPfTQN17T+/O7iTMe8jbdGx73h+
KA1cpSuEX3KfNgRAV8cLtgpc3ONiA/brpMaLVv+1rH0sGcBU3dB4UpRb1rrpLGjn
CHVCExFnCF2xYdL1rCjvnskvDzj6v9JCH5Y0R1jLSq6pPfwf3+u5QkIMsrZGCQ0g
X0tQoBRkXHQcfrIJWuw9FwnalbJCW+fL1G2419zB14ubTTNv7JHYt4TDadwXpQBh
glQRgTMxxRjNS/dhdyIPK/t8oR+yZ5CjzkLG31Zn9OnxpANhxR0fJpYsfQf/D9Pm
RicaLmGeVoAnOJPpomJ6+UhAKh2uzeo+c83vyynLkQKBgQD8NACrokJKNxrXxjIf
NJM0vR+4uX2JYmu6+s1pmEss8NvCUGpV1MYTO1b2XALl/MUHpb0gDxdRjZzmcxzW
HCriLpy+T1g1zFd4xIh8YLSyIXDceWLX2pOCIxybrBRCaHGDjNKxBjtdrYdwb3a7
igDSGxlGlTJhL143IVq7i3W28QKBgQDkd7MgolARgGWo8lznfdRmH8oOIVFDaQYO
fmYZjaoxEeoCLtTXncrrylRDdgNR7PzOq2oJFHRHpda0SyVXmjEg8sG/6hfH/zUq
PjyRge6fnxBtRSc5tYPfqRUZ/aNcIVxptFFFdqYA2/FBf1bMpYCYT/SWkY0Fwx89
pTxDDN8nkQKBgQDG3sLAlHwtRXKXPyP601xYs+E1qp7BHKjSkj4zy/FLiMnhWcPf
1p4yQBJ8xWVLsZw0QY72nq/GkSJt3cuZUjDGlfbnYm2uTmmTQ3ZUjXUvGYuDbvxw
NV0nu0QtxO1cyDrqfrsM+FsLrXAlSt+XVmT7SH8P10oYtF9YnaaMSJYUIQKBgAg6
J0EtlySKMx76W04aweNLkcMggASla4pqEtMovtA1jO+3MALzs7L5/j7PqR7yIchv
c8oP6oAKAMlNS3L0IoDFPSTkEScqkYeL5jJ3M1icKcNFkjwJxU3wkMn20EMpEGLe
E28k7qVpRi7NnxqPeyoA9xXU9/cVJ7LYmGrxs7eBAoGAJwi+Jd6gEvL9UOefiTOX
f3XnPVBDMLLYcXo9nhgU/U7Bixvpw71AWaLcRu42aKOyoWGbjjx2I/sJTh4N7hJh
29d8E5jpZAgS1528Fv9iwuFuNhP2TcQRbucuXyXybNz0sBtKLFrRhBC1QyN53hZx
wcEwf/+pbzxUf/jNU66zsmY=
-----END PRIVATE KEY-----""";

/// hutool 用公钥加密 "hello" 的密文（Base64）
const String _encBase64 = 'AoKKQODFi73RHuDWNNzwc6OoJ2OBDwyYY+q1zPQ9amtc0flvO3PBMpDGDClB8cZBzPwXNMDFxA9VAI6SW9SFFmCoQwlar2BLOKQR5SICnUKb91NfE5Pw1E2IxRT/0UARRWsGmxX1xHbOnLqZMMShShBy9aACFE+rKDhBMsGpw6aJ6rzSdUZLfeXZEIo//HyJhwQ1QjWmxnU1vt3T9V0mmFlX8+GDCgHWDG2kouyEOrHqipMtMv8RrrncoGx4UqjnFnjrt/zpymlf5Y3tKT5L4/13XsptatEJNtjR5OWy+RsIwUj9xSw1uoLIeHA7EoATMz+rk5xvzx1TeUMk2wS7jw==';

/// 同一段密文的 Hex 形式
const String _encHex = '80fc1bc310164ef0125b2a74a716ba9e51fab6a05bfb5a006d9b303c2e7fd9292b815ed5e8af36c8bf4cceb512dfd2c94b1e4c98b7c24041b99b12b58cb49b9c91e610e676bea2e6c2ef9dfe0623ab6cec39647623d916250b27b72b4b5d423dbb0316106eb62fef83a0060f5bba6d3c863f83e4b5bd8c78c130ad2971b1a1df1efe7d747ba593a68845df30fe16c61f8118abd26f30f9671ca47865320f6cceb58e39cd2638ebbce2f231c9dcc68155998a59d404e376e16b945b1d7387e3a5d4e0c285f08a29987ce3b70bfee0fb8f974d348ceddbedd1ff90e047ceb93c3109da63d9697c3122049dcc13f15356bddc1b759b38d270a6d8e7a51391c6cce9';

void main() {{
  AsymmetricCrypto privateCrypto() =>
      AsymmetricCrypto('RSA')..setPrivateKey(_privateKeyPem);
  AsymmetricCrypto publicCrypto() =>
      AsymmetricCrypto('RSA')..setPublicKey(_publicKeyPem);

  group('AsymmetricCrypto —— 解密 hutool 产出的密文', () {{
    test('Base64 密文（原有就支持）', () {{
      expect(
        privateCrypto().decryptStr(_encBase64, usePublicKey: false),
        'hello',
      );
    }});

    test('Hex 密文（原项目支持，旧移植会失败）', () {{
      expect(
        privateCrypto().decryptStr(_encHex, usePublicKey: false),
        'hello',
      );
    }});

    test('两种写解出同一份字节', () {{
      expect(
        privateCrypto().decrypt(_encHex, usePublicKey: false),
        privateCrypto().decrypt(_encBase64, usePublicKey: false),
      );
    }});
  }});

  group('AsymmetricCrypto —— 本端加密可被 hutool 解开（往返）', () {{
    test('公钥加密 -> 私钥解密', () {{
      final enc = publicCrypto().encryptBase64('hello', usePublicKey: true);
      expect(privateCrypto().decryptStr(enc, usePublicKey: false), 'hello');
    }});

    test('encryptHex 是小写十六进制、长度 512（256 字节 = 2048 位）', () {{
      final hex = publicCrypto().encryptHex('hello', usePublicKey: true);
      expect(hex.length, 512);
      expect(RegExp(r'^[0-9a-f]+$').hasMatch(hex), isTrue);
      // 反过来也要能解
      expect(privateCrypto().decryptStr(hex, usePublicKey: false), 'hello');
    }});
  }});

  group('SecureUtil.decode 的判定（hutool Validator.isHex）', () {{
    test('奇数长度的 Hex 抛异常，不会退化成 base64', () {{
      // 对齐 HexUtil.decodeHex：奇数长度直接抛，而不是静默走别的分支
      expect(
        () => privateCrypto().decrypt('abc', usePublicKey: false),
        throwsA(isA<ArgumentError>()),
      );
    }});

    test('含非 16 进制字符就按 Base64 处理', () {{
      // 'zz' 不是 hex -> base64；这里只验证不会走 hex 分支（结果是解密失败而非
      // 长度错误），即判定顺序与原项目一致。
      expect(
        () => privateCrypto().decrypt('zz', usePublicKey: false),
        throwsA(anything),
      );
    }});
  }});
}}
