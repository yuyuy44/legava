/// 数字签名工具类
/// 
/// 对应原项目: io.legado.app.help.crypto.Sign
/// 
/// 支持RSA、DSA等签名算法
library;

import 'dart:convert';
import 'dart:typed_data';
import 'package:pointycastle/export.dart';
import 'rsa_key_parser.dart';

/// 数字签名类
class Sign {
  final String algorithm;
  RSAPublicKey? _publicKey;
  RSAPrivateKey? _privateKey;
  
  /// 构造函数
  /// 
  /// [algorithm] 签名算法，如 "SHA256withRSA"
  Sign(this.algorithm);
  
  /// 设置私钥（PEM格式字符串）
  Sign setPrivateKey(String key) {
    try {
      _privateKey = RsaKeyParser.parsePrivateKeyPem(key);
    } catch (e) {
      throw ArgumentError('Invalid private key format: $e');
    }
    return this;
  }
  
  /// 设置公钥（PEM格式字符串）
  Sign setPublicKey(String key) {
    try {
      _publicKey = RsaKeyParser.parsePublicKeyPem(key);
    } catch (e) {
      throw ArgumentError('Invalid public key format: $e');
    }
    return this;
  }
  
  /// 签名数据
  /// 
  /// [data] 待签名数据
  Uint8List sign(Uint8List data) {
    if (_privateKey == null) {
      throw StateError('Private key not set');
    }
    
    final signer = _createSigner();
    signer.init(true, PrivateKeyParameter<RSAPrivateKey>(_privateKey!));
    final signature = signer.generateSignature(data);
    
    // RSASignature类型转换
    if (signature is RSASignature) {
      return signature.bytes;
    }
    
    // 其他类型的Signature需要序列化
    throw UnimplementedError('Unsupported signature type: ${signature.runtimeType}');
  }
  
  /// 签名为Base64字符串
  String signBase64(dynamic data) {
    Uint8List bytes;
    
    if (data is String) {
      bytes = utf8.encode(data);
    } else if (data is Uint8List) {
      bytes = data;
    } else if (data is List<int>) {
      bytes = Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }
    
    final signature = sign(bytes);
    return base64Encode(signature);
  }
  
  /// 签名为十六进制字符串
  String signHex(dynamic data) {
    Uint8List bytes;
    
    if (data is String) {
      bytes = utf8.encode(data);
    } else if (data is Uint8List) {
      bytes = data;
    } else if (data is List<int>) {
      bytes = Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }
    
    final signature = sign(bytes);
    return _bytesToHex(signature);
  }
  
  /// 验证签名
  /// 
  /// [data] 原始数据
  /// [signature] 签名数据
  bool verify(Uint8List data, Uint8List signature) {
    if (_publicKey == null) {
      throw StateError('Public key not set');
    }
    
    final signer = _createSigner();
    signer.init(false, PublicKeyParameter<RSAPublicKey>(_publicKey!));
    
    try {
      final rsaSignature = RSASignature(signature);
      return signer.verifySignature(data, rsaSignature);
    } catch (e) {
      return false;
    }
  }
  
  /// 验证Base64签名
  bool verifyBase64(dynamic data, String signatureBase64) {
    Uint8List bytes;
    
    if (data is String) {
      bytes = utf8.encode(data);
    } else if (data is Uint8List) {
      bytes = data;
    } else if (data is List<int>) {
      bytes = Uint8List.fromList(data);
    } else {
      throw ArgumentError('Unsupported data type: ${data.runtimeType}');
    }
    
    final signature = base64Decode(signatureBase64);
    return verify(bytes, signature);
  }
  
  // ==================== 内部方法 ====================
  
  /// 创建签名器
  Signer _createSigner() {
    final algo = algorithm.toUpperCase();
    
    if (algo.contains('SHA256') && algo.contains('RSA')) {
      return Signer('SHA-256/RSA');
    } else if (algo.contains('SHA1') && algo.contains('RSA')) {
      return Signer('SHA-1/RSA');
    } else if (algo.contains('MD5') && algo.contains('RSA')) {
      return Signer('MD5/RSA');
    } else if (algo.contains('RSA')) {
      // 默认使用SHA256
      return Signer('SHA-256/RSA');
    } else {
      throw ArgumentError('Unsupported signature algorithm: $algorithm');
    }
  }
  
  /// 字节数组转十六进制字符串
  String _bytesToHex(Uint8List bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
