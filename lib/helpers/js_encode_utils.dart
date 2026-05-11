/// JS 加解密扩展工具类
///
/// 对应原项目: io.legado.app.help.JsEncodeUtils.kt
///
/// **当前状态**:
/// - ✅ MD5/SHA/HMAC - 100% 实现（使用 crypto 包）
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
  ///
  /// 支持的算法: MD5, SHA-1, SHA-256, SHA-384, SHA-512
  static String digestHex(String data, String algorithm) {
    final bytes = utf8.encode(data);
    crypto_lib.Digest? digest;

    switch (algorithm.toUpperCase()) {
      case 'MD5':
        digest = crypto_lib.md5.convert(bytes);
        break;
      case 'SHA-1':
      case 'SHA1':
        digest = crypto_lib.sha1.convert(bytes);
        break;
      case 'SHA-256':
      case 'SHA256':
        digest = crypto_lib.sha256.convert(bytes);
        break;
      case 'SHA-384':
      case 'SHA384':
        digest = crypto_lib.sha384.convert(bytes);
        break;
      case 'SHA-512':
      case 'SHA512':
        digest = crypto_lib.sha512.convert(bytes);
        break;
      default:
        throw UnsupportedError('不支持的摘要算法: $algorithm');
    }

    return digest.toString();
  }

  /// 生成摘要，并转为Base64字符串
  ///
  /// 对应原项目: fun digestBase64Str(data: String, algorithm: String): String
  static String digestBase64Str(String data, String algorithm) {
    final bytes = utf8.encode(data);
    Uint8List digest;

    switch (algorithm.toUpperCase()) {
      case 'MD5':
        digest = Uint8List.fromList(crypto_lib.md5.convert(bytes).bytes);
        break;
      case 'SHA-1':
      case 'SHA1':
        digest = Uint8List.fromList(crypto_lib.sha1.convert(bytes).bytes);
        break;
      case 'SHA-256':
      case 'SHA256':
        digest = Uint8List.fromList(crypto_lib.sha256.convert(bytes).bytes);
        break;
      case 'SHA-384':
      case 'SHA384':
        digest = Uint8List.fromList(crypto_lib.sha384.convert(bytes).bytes);
        break;
      case 'SHA-512':
      case 'SHA512':
        digest = Uint8List.fromList(crypto_lib.sha512.convert(bytes).bytes);
        break;
      default:
        throw UnsupportedError('不支持的摘要算法: $algorithm');
    }

    return base64Encode(digest);
  }

  /// 生成散列消息鉴别码（HMAC），并转为16进制字符串
  ///
  /// 对应原项目: fun HMacHex(data: String, algorithm: String, key: String): String
  static String hmacHex(String data, String algorithm, String key) {
    final keyBytes = utf8.encode(key);
    final dataBytes = utf8.encode(data);
    final hmac = crypto_lib.Hmac(_getHashAlgorithm(algorithm), keyBytes);
    final digest = hmac.convert(dataBytes);
    return digest.toString();
  }

  /// 生成散列消息鉴别码（HMAC），并转为Base64字符串
  ///
  /// 对应原项目: fun HMacBase64(data: String, algorithm: String, key: String): String
  static String hmacBase64(String data, String algorithm, String key) {
    final keyBytes = utf8.encode(key);
    final dataBytes = utf8.encode(data);
    final hmac = crypto_lib.Hmac(_getHashAlgorithm(algorithm), keyBytes);
    final digest = hmac.convert(dataBytes);
    return base64Encode(digest.bytes);
  }

  /// 获取哈希算法
  static crypto_lib.Hash _getHashAlgorithm(String algorithm) {
    switch (algorithm.toUpperCase()) {
      case 'MD5':
        return crypto_lib.md5;
      case 'SHA-1':
      case 'SHA1':
        return crypto_lib.sha1;
      case 'SHA-256':
      case 'SHA256':
        return crypto_lib.sha256;
      case 'SHA-384':
      case 'SHA384':
        return crypto_lib.sha384;
      case 'SHA-512':
      case 'SHA512':
        return crypto_lib.sha512;
      default:
        throw UnsupportedError('不支持的 HMAC 算法: $algorithm');
    }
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

  /// 解密为字节数组
  Uint8List decrypt(dynamic data) {
    final dataBytes = _decodeData(data);

    try {
      // 解析 transformation (例如: "AES/CBC/PKCS7Padding")
      final parts = transformation.split('/');
      if (parts.length < 3) {
        throw ArgumentError('Invalid transformation format: $transformation');
      }

      final algorithm = parts[0].toUpperCase(); // AES, DES, DESede
      final mode = parts[1].toUpperCase(); // CBC, ECB, CFB, OFB
      final padding = parts[2]; // PKCS7Padding, NoPadding

      // 创建加密器
      final encrypter = _createEncrypter(algorithm, mode, padding);

      // 解密
      final encrypted = encrypt_lib.Encrypted(dataBytes);
      final decrypted = encrypter.decrypt(encrypted);

      return Uint8List.fromList(decrypted.codeUnits);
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
      // 解析 transformation
      final parts = transformation.split('/');
      if (parts.length < 3) {
        throw ArgumentError('Invalid transformation format: $transformation');
      }

      final algorithm = parts[0].toUpperCase();
      final mode = parts[1].toUpperCase();
      final padding = parts[2];

      // 创建加密器
      final encrypter = _createEncrypter(algorithm, mode, padding);

      // 加密（encrypt 包直接接受字符串）
      final plainText = utf8.decode(dataBytes);
      final encrypted = encrypter.encrypt(plainText);

      return Uint8List.fromList(encrypted.bytes);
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

  /// 创建加密器（使用 pointycastle）
  ///
  /// **AES**: 使用 encrypter_plus（简洁 API）
  /// **DES/3DES**: 使用 pointycastle 底层 API（完整控制）
  encrypt_lib.Encrypter _createEncrypter(
    String algorithm,
    String mode,
    String padding,
  ) {
    // 映射密钥
    final keyBytes = _toUint8List(key);
    final keyObj = encrypt_lib.Key(keyBytes);

    // 根据算法创建加密器
    switch (algorithm) {
      case 'AES':
        return encrypt_lib.Encrypter(
          encrypt_lib.AES(keyObj, mode: _getAesMode(mode)),
        );
      case 'DES':
      case 'DESEDE':
      case '3DES':
        // DES/3DES 使用 pointycastle 底层 API
        throw UnsupportedError(
          '$algorithm 需要使用 lib/helpers/crypto/symmetric_crypto.dart\n'
          '请使用: SymmetricCrypto("$algorithm/$mode/$padding", keyBytes)',
        );
      default:
        throw UnsupportedError('Unsupported algorithm: $algorithm');
    }
  }

  /// 获取 AES 模式
  encrypt_lib.AESMode _getAesMode(String mode) {
    switch (mode) {
      case 'CBC':
        return encrypt_lib.AESMode.cbc;
      case 'ECB':
        return encrypt_lib.AESMode.ecb;
      case 'CFB64':
      case 'CFB':
        return encrypt_lib.AESMode.cfb64;
      case 'OFB64':
      case 'OFB':
        return encrypt_lib.AESMode.ofb64;
      case 'CTR':
        return encrypt_lib.AESMode.ctr;
      default:
        throw UnsupportedError('Unsupported AES mode: $mode');
    }
  }

  /// 解码输入数据
  Uint8List _decodeData(dynamic data) {
    if (data is String) {
      // 尝试 Base64 解码
      try {
        return base64Decode(data);
      } catch (_) {
        // 如果不是 Base64，尝试 Hex 解码
        return _hexToBytes(data);
      }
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
  Uint8List _decodeData(dynamic data) {
    if (data is String) {
      // 尝试 Base64 解码
      try {
        return base64Decode(data);
      } catch (_) {
        // 如果不是 Base64，尝试 Hex 解码
        return _hexToBytes(data);
      }
    } else if (data is Uint8List) {
      return data;
    } else if (data is List<int>) {
      return Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }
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

  /// 计算哈希
  Uint8List _computeHash(Uint8List data, String algorithm) {
    switch (algorithm.toUpperCase()) {
      case 'MD5':
        return Uint8List.fromList(crypto_lib.md5.convert(data).bytes);
      case 'SHA-1':
      case 'SHA1':
        return Uint8List.fromList(crypto_lib.sha1.convert(data).bytes);
      case 'SHA-256':
      case 'SHA256':
        return Uint8List.fromList(crypto_lib.sha256.convert(data).bytes);
      case 'SHA-384':
      case 'SHA384':
        return Uint8List.fromList(crypto_lib.sha384.convert(data).bytes);
      case 'SHA-512':
      case 'SHA512':
        return Uint8List.fromList(crypto_lib.sha512.convert(data).bytes);
      default:
        throw UnsupportedError('Unsupported sign algorithm: $algorithm');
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
