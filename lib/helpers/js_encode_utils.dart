/// JS 加解密扩展工具类
///
/// 对应原项目: io.legado.app.help.JsEncodeUtils.kt
///
/// **当前状态**:
/// - ✅ MD5/SHA/HMAC —— 摘要走 `HutoolDigest`（按 JCA 算法名解析，对应
///   `DigestUtil.digester` / `HMac`），不再是写死的 5 个算法；`md5Encode` 仍用
///   `crypto` 包（结果一致，且 MD5Utils 是原项目自己的实现）
/// - ✅ SymmetricCrypto - 基于 encrypter_plus 5.1.0（支持 pointycastle 4.0.0）
/// - ✅ AsymmetricCrypto - 基于 encrypter_plus 5.1.0（RSA 加密/解密/签名）
/// - ✅ Sign - 基于 encrypter_plus 5.1.0（RSA-SHA256 签名/验签）
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto_lib;
import 'package:encrypter_plus/encrypter_plus.dart' as encrypt_lib;
// AsymmetricCrypto
import 'crypto/sign.dart' as crypto_sign; // Sign
// 对称加密统一委托给 helpers/crypto/symmetric_crypto.dart（原项目只有一个实现类）
import 'crypto/symmetric_crypto.dart' as crypto_sym;
import '../utils/hutool_digest.dart'; // 摘要/HMAC 按 JCA 算法名解析

/// JS 加解密工具类
///
/// 对应原项目: interface JsEncodeUtils
class JsEncodeUtils {
  // ==================== MD5 编码 ====================

  /// MD5 编码
  ///
  /// 对应原项目: fun md5Encode(str: String): String
  static String md5Encode(String str) {
    final bytes = utf8.encode(str);
    final digest = crypto_lib.md5.convert(bytes);
    return digest.toString();
  }

  /// MD5 编码（16位）
  ///
  /// 对应原项目: fun md5Encode16(str: String): String
  static String md5Encode16(String str) {
    final fullMd5 = md5Encode(str);
    // 取中间16位（第9-24位字符）
    return fullMd5.substring(8, 24);
  }

  // ==================== 对称加密解密 ====================

  /// 创建对称加密器
  ///
  /// 对应原项目: fun createSymmetricCrypto(transformation, key, iv): SymmetricCrypto
  ///
  /// [transformation] 加密算法，格式: "算法/模式/填充"，例如: "AES/CBC/PKCS7Padding"
  /// [key] 密钥（字符串或字节数组）
  /// [iv] 初始化向量（可选）
  static SymmetricCrypto createSymmetricCrypto(
    String transformation,
    dynamic key, [
    dynamic iv,
  ]) {
    return SymmetricCrypto(transformation, key, iv);
  }

  // ==================== 非对称加密解密 ====================

  /// 创建非对称加密器
  ///
  /// 对应原项目: fun createAsymmetricCrypto(transformation): AsymmetricCrypto
  static AsymmetricCrypto createAsymmetricCrypto(String transformation) {
    return AsymmetricCrypto(transformation);
  }

  // ==================== 签名 ====================

  /// 创建签名器
  ///
  /// 对应原项目: fun createSign(algorithm): Sign
  static Sign createSign(String algorithm) {
    return Sign(algorithm);
  }

  // ==================== 消息摘要/散列 ====================

  /// 生成摘要，并转为16进制字符串
  ///
  /// 对应原项目: fun digestHex(data: String, algorithm: String): String
  /// 原实现是 `DigestUtil.digester(algorithm).digestHex(data)`，即把算法名
  /// **直接交给 JCA**（`MessageDigest.getInstance`），不是一份固定清单。
  /// 所以这里也按 JCA 名解析，见 [HutoolDigest.digester]。
  static String digestHex(String data, String algorithm) {
    return HutoolDigest.digestHex(algorithm, data);
  }

  /// 生成摘要，并转为Base64字符串
  ///
  /// 对应原项目: fun digestBase64Str(data: String, algorithm: String): String
  static String digestBase64Str(String data, String algorithm) {
    return HutoolDigest.digestBase64(algorithm, data);
  }

  /// 生成散列消息鉴别码（HMAC），并转为16进制字符串
  ///
  /// 对应原项目: fun HMacHex(data: String, algorithm: String, key: String): String
  ///
  /// 注意 JCA 的 Mac 名是 `Hmac<摘要名>`（`HmacSHA256`、`HmacSHA1`…），
  /// 旧实现只认裸名（`SHA256`），`HmacSHA256` 会抛 UnsupportedError。
  static String hmacHex(String data, String algorithm, String key) {
    return HutoolDigest.hmacHex(algorithm, data, key);
  }

  /// 生成散列消息鉴别码（HMAC），并转为Base64字符串
  ///
  /// 对应原项目: fun HMacBase64(data: String, algorithm: String, key: String): String
  static String hmacBase64(String data, String algorithm, String key) {
    return HutoolDigest.hmacBase64(algorithm, data, key);
  }
}

/// 对称加密器
///
/// 对应原项目: class SymmetricCrypto
///
/// **支持算法**: AES, DES, 3DES (DESede)
/// **支持模式**: CBC, ECB, CFB, OFB, CTR
/// **支持填充**: PKCS7Padding, NoPadding
class SymmetricCrypto {
  final String transformation;
  final dynamic key;
  final dynamic iv;

  SymmetricCrypto(this.transformation, this.key, [this.iv]);

  /// 底层实现：统一委托给 helpers/crypto/symmetric_crypto.dart
  ///
  /// 原项目只有 `SymmetricCryptoAndroid` 一个对称加密实现，供 BaseSource 与
  /// JsEncodeUtils 共用。此处不再维护第二份加解密逻辑，避免两份实现行为分歧
  /// （原实现还存在 iv 未透传、仅支持 AES 等问题）。
  /// transformation **原样透传**给底层。
  ///
  /// 这里以前做过一次"Java 填充名 -> pointycastle 名"的归一化
  /// （`PKCS7Padding` → `PKCS7`），但那只覆盖了 PKCS5/PKCS7 两种，
  /// 而且把单段写法（如 `AES`）直接判成非法。现在底层
  /// `helpers/crypto/symmetric_crypto.dart` 已经能解析完整的 JCE
  /// transformation（`PKCS5Padding` / `PKCS7Padding` / `NoPadding` /
  /// `ZeroPadding`、模式与缺省规则都对齐 `Cipher.getInstance`），
  /// 这层再转一次只会重新引入差异，故直接透传。
  crypto_sym.SymmetricCrypto get _impl => crypto_sym.SymmetricCrypto(
        transformation,
        _toUint8List(key),
        iv == null ? null : _toUint8List(iv),
      );

  /// 解密为字节数组
  Uint8List decrypt(dynamic data) {
    final dataBytes = _decodeData(data);

    try {
      return _impl.decryptBytes(dataBytes);
    } catch (e) {
      throw Exception('SymmetricCrypto.decrypt() failed: $e');
    }
  }

  /// 解密为字符串
  String decryptStr(dynamic data) {
    final bytes = decrypt(data);
    return utf8.decode(bytes);
  }

  /// 加密为字节数组
  Uint8List encrypt(dynamic data) {
    final dataBytes = _encodeData(data);

    try {
      return _impl.encryptBytes(dataBytes);
    } catch (e) {
      throw Exception('SymmetricCrypto.encrypt() failed: $e');
    }
  }

  /// 加密为 Base64 字符串
  String encryptBase64(dynamic data) {
    final bytes = encrypt(data);
    return base64Encode(bytes);
  }

  /// 加密为 Hex 字符串
  String encryptHex(dynamic data) {
    final bytes = encrypt(data);
    return _bytesToHex(bytes);
  }

  /// 解码输入数据
  ///
  /// 对应 legado `SymmetricCryptoAndroid.decrypt(String)`：
  ///   `if (data.isHex()) HexUtil.decodeHex(data) else Base64.decode(data)`
  /// —— **hex 优先**。
  ///
  /// 以前这里写成「先试 base64、失败再试 hex」，方向反了：像 `"abcd"`
  /// 既是合法 hex 又是合法 base64，原项目按 hex 解成 2 字节，这里会按
  /// base64 解成 3 字节，静默错位。与
  /// `helpers/crypto/symmetric_crypto.dart` 的 `decrypt` 保持一致。
  Uint8List _decodeData(dynamic data) {
    if (data is String) {
      return _isHex(data) ? _hexToBytes(data) : base64Decode(data);
    } else if (data is Uint8List) {
      return data;
    } else if (data is List<int>) {
      return Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }
  }

  /// 编码输入数据
  Uint8List _encodeData(dynamic data) {
    if (data is String) {
      return utf8.encode(data);
    } else if (data is Uint8List) {
      return data;
    } else if (data is List<int>) {
      return Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }
  }

  /// 对应 legado `String.isHex()`（`StringExtensions.kt`）
  static bool _isHex(String str) => RegExp(r'^[0-9a-fA-F]+$').hasMatch(str);

  /// 字节数组转十六进制字符串
  static String _bytesToHex(Uint8List bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// 十六进制字符串转字节数组
  static Uint8List _hexToBytes(String hex) {
    if (hex.length % 2 != 0) {
      throw ArgumentError('Hex string must have even length');
    }

    final bytes = Uint8List(hex.length ~/ 2);
    for (int i = 0; i < hex.length; i += 2) {
      bytes[i ~/ 2] = int.parse(hex.substring(i, i + 2), radix: 16);
    }
    return bytes;
  }

  /// 转换为 Uint8List
  static Uint8List _toUint8List(dynamic data) {
    if (data is String) {
      return utf8.encode(data);
    } else if (data is Uint8List) {
      return data;
    } else if (data is List<int>) {
      return Uint8List.fromList(data);
    } else {
      throw ArgumentError('Cannot convert ${data.runtimeType} to Uint8List');
    }
  }
}

/// 非对称加密器
///
/// 对应原项目: class AsymmetricCrypto
class AsymmetricCrypto {
  final String transformation;

  AsymmetricCrypto(this.transformation);

  /// 使用公钥加密
  Uint8List encryptByPublicKey(dynamic data, String publicKey) {
    final dataBytes = _encodeData(data);

    try {
      // 创建 RSA 公钥对象（从 PEM 格式）
      final rsaPublicKey = _parseRSAPublicKey(publicKey);

      // 创建 RSA 加密器
      final encrypter = encrypt_lib.Encrypter(
        encrypt_lib.RSA(publicKey: rsaPublicKey),
      );

      // 加密（encrypt 包直接接受字符串）
      final plainText = utf8.decode(dataBytes);
      final encrypted = encrypter.encrypt(plainText);

      return Uint8List.fromList(encrypted.bytes);
    } catch (e) {
      throw Exception('AsymmetricCrypto.encryptByPublicKey() failed: $e');
    }
  }

  /// 使用私钥解密
  Uint8List decryptByPrivateKey(dynamic data, String privateKey) {
    final dataBytes = _decodeData(data);

    try {
      // 创建 RSA 私钥对象（从 PEM 格式）
      final rsaPrivateKey = _parseRSAPrivateKey(privateKey);

      // 创建 RSA 加密器
      final encrypter = encrypt_lib.Encrypter(
        encrypt_lib.RSA(privateKey: rsaPrivateKey),
      );

      // 解密
      final encrypted = encrypt_lib.Encrypted(dataBytes);
      final decrypted = encrypter.decrypt(encrypted);

      return Uint8List.fromList(decrypted.codeUnits);
    } catch (e) {
      throw Exception('AsymmetricCrypto.decryptByPrivateKey() failed: $e');
    }
  }

  /// 使用私钥签名
  Uint8List sign(dynamic data, String privateKey) {
    final dataBytes = _encodeData(data);

    try {
      // 创建 Sign 实例并使用 pointycastle 完整实现（对应原项目 L11-16）
      final signer = crypto_sign.Sign('SHA256withRSA');
      signer.setPrivateKey(privateKey);

      // 签名数据
      return signer.sign(dataBytes);
    } catch (e) {
      throw Exception('AsymmetricCrypto.sign() failed: $e');
    }
  }

  /// 使用公钥验签
  bool verify(dynamic data, Uint8List signature, String publicKey) {
    final dataBytes = _encodeData(data);

    try {
      // 创建 Sign 实例并使用 pointycastle 完整实现（对应原项目 L18-23）
      final verifier = crypto_sign.Sign('SHA256withRSA');
      verifier.setPublicKey(publicKey);

      // 验证签名
      return verifier.verify(dataBytes, signature);
    } catch (e) {
      throw Exception('AsymmetricCrypto.verify() failed: $e');
    }
  }

  /// 解析 RSA 公钥（PEM 格式）
  dynamic _parseRSAPublicKey(String pem) {
    // 此方法已不再使用，由 crypto/asymmetric_crypto.dart 处理
    return pem;
  }

  /// 解析 RSA 私钥（PEM 格式）
  dynamic _parseRSAPrivateKey(String pem) {
    // 此方法已不再使用，由 crypto/asymmetric_crypto.dart 处理
    return pem;
  }

  /// 编码输入数据
  Uint8List _encodeData(dynamic data) {
    if (data is String) {
      return utf8.encode(data);
    } else if (data is Uint8List) {
      return data;
    } else if (data is List<int>) {
      return Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }
  }

  /// 解码输入数据
  ///
  /// 对应 hutool `AsymmetricDecryptor.decrypt(String, KeyType)` 走的
  /// `SecureUtil.decode(data)` =
  /// `Validator.isHex(data) ? HexUtil.decodeHex(data) : Base64.decode(data)`
  /// —— **hex 优先**（判定是 `PatternPool.HEX` = `^[a-fA-F0-9]+$` 全串匹配）。
  ///
  /// 与对称那条链用的是 legado 的 `String.isHex()`，两者只在空串上有差别，
  /// 空串无论走哪支都得到空字节，结果相同。
  Uint8List _decodeData(dynamic data) {
    if (data is String) {
      return _isHex(data) ? _hexToBytes(data) : base64Decode(data);
    } else if (data is Uint8List) {
      return data;
    } else if (data is List<int>) {
      return Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }
  }

  /// 对应 hutool `Validator.isHex`（`PatternPool.HEX` + `matcher.matches()`）
  static bool _isHex(String str) => RegExp(r'^[a-fA-F0-9]+$').hasMatch(str);

  /// 十六进制字符串转字节数组
  static Uint8List _hexToBytes(String hex) {
    if (hex.length % 2 != 0) {
      throw ArgumentError('Hex string must have even length');
    }

    final bytes = Uint8List(hex.length ~/ 2);
    for (int i = 0; i < hex.length; i += 2) {
      bytes[i ~/ 2] = int.parse(hex.substring(i, i + 2), radix: 16);
    }
    return bytes;
  }
}

/// 签名器
///
/// 对应原项目: class Sign
class Sign {
  final String algorithm;

  Sign(this.algorithm);

  /// 签名
  Uint8List sign(dynamic data, String privateKey) {
    final dataBytes = _encodeData(data);

    try {
      // 使用 pointycastle 完整实现签名（对应原项目 Sign.kt）
      final signer = crypto_sign.Sign(algorithm);
      signer.setPrivateKey(privateKey);

      // 签名数据
      return signer.sign(dataBytes);
    } catch (e) {
      throw Exception('Sign.sign() failed: $e');
    }
  }

  /// 验签
  bool verify(dynamic data, Uint8List signature, String publicKey) {
    final dataBytes = _encodeData(data);

    try {
      // 使用 pointycastle 完整实现验签（对应原项目 Sign.kt）
      final verifier = crypto_sign.Sign(algorithm);
      verifier.setPublicKey(publicKey);

      // 验证签名
      return verifier.verify(dataBytes, signature);
    } catch (e) {
      throw Exception('Sign.verify() failed: $e');
    }
  }

  /// 编码输入数据
  Uint8List _encodeData(dynamic data) {
    if (data is String) {
      return utf8.encode(data);
    } else if (data is Uint8List) {
      return data;
    } else if (data is List<int>) {
      return Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }
  }
}
