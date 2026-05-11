/// 非对称加密工具类（RSA）
/// 
/// 对应原项目: io.legado.app.help.crypto.AsymmetricCrypto
/// 
/// 支持RSA公钥/私钥加密解密
library;

import 'dart:convert';
import 'dart:typed_data';
import 'package:pointycastle/asymmetric/api.dart' as asymmetric;
import 'package:pointycastle/export.dart';
import 'rsa_key_parser.dart';

/// 密钥类型枚举
enum KeyType {
  /// 公钥
  publicKey,
  
  /// 私钥
  privateKey,
}

/// RSA非对称加密类
class AsymmetricCrypto {
  final String algorithm;
  RSAPublicKey? _publicKey;
  RSAPrivateKey? _privateKey;
  
  /// 构造函数
  /// 
  /// [algorithm] 算法名称，如 "RSA"
  AsymmetricCrypto(this.algorithm);
  
  /// 设置私钥（PEM格式字符串）
  /// 
  /// 支持PKCS#1和PKCS#8格式
  AsymmetricCrypto setPrivateKey(String key) {
    try {
      _privateKey = RsaKeyParser.parsePrivateKeyPem(key);
    } catch (e) {
      throw ArgumentError('Invalid private key format: $e');
    }
    return this;
  }
  
  /// 设置公钥（PEM格式字符串）
  /// 
  /// 支持X.509 SubjectPublicKeyInfo格式
  AsymmetricCrypto setPublicKey(String key) {
    try {
      _publicKey = RsaKeyParser.parsePublicKeyPem(key);
    } catch (e) {
      throw ArgumentError('Invalid public key format: $e');
    }
    return this;
  }
  
  /// 获取密钥类型
  KeyType _getKeyType(bool? usePublicKey) {
    return (usePublicKey ?? true) ? KeyType.publicKey : KeyType.privateKey;
  }
  
  /// 解密数据
  /// 
  /// [data] 待解密数据（字符串或字节数组）
  /// [usePublicKey] 是否使用公钥解密（默认true）
  Uint8List decrypt(dynamic data, {bool? usePublicKey}) {
    final keyType = _getKeyType(usePublicKey);
    
    if (data is String) {
      data = base64Decode(data);
    }
    
    if (data is! Uint8List && data is! List<int>) {
      throw ArgumentError('Unsupported input type: ${data.runtimeType}');
    }
    
    final inputData = data is Uint8List ? data : Uint8List.fromList(data);
    
    if (keyType == KeyType.publicKey) {
      if (_publicKey == null) {
        throw StateError('Public key not set');
      }
      return _decryptWithPublicKey(inputData);
    } else {
      if (_privateKey == null) {
        throw StateError('Private key not set');
      }
      return _decryptWithPrivateKey(inputData);
    }
  }
  
  /// 解密为字符串
  String decryptStr(dynamic data, {bool? usePublicKey}) {
    final bytes = decrypt(data, usePublicKey: usePublicKey);
    return utf8.decode(bytes);
  }
  
  /// 加密数据
  /// 
  /// [data] 待加密数据（字符串或字节数组）
  /// [usePublicKey] 是否使用公钥加密（默认true）
  Uint8List encrypt(dynamic data, {bool? usePublicKey}) {
    final keyType = _getKeyType(usePublicKey);
    
    if (data is String) {
      data = utf8.encode(data);
    }
    
    if (data is! Uint8List && data is! List<int>) {
      throw ArgumentError('Unsupported input type: ${data.runtimeType}');
    }
    
    final inputData = data is Uint8List ? data : Uint8List.fromList(data);
    
    if (keyType == KeyType.publicKey) {
      if (_publicKey == null) {
        throw StateError('Public key not set');
      }
      return _encryptWithPublicKey(inputData);
    } else {
      if (_privateKey == null) {
        throw StateError('Private key not set');
      }
      return _encryptWithPrivateKey(inputData);
    }
  }
  
  /// 加密为十六进制字符串
  String encryptHex(dynamic data, {bool? usePublicKey}) {
    final bytes = encrypt(data, usePublicKey: usePublicKey);
    return _bytesToHex(bytes);
  }
  
  /// 加密为Base64字符串
  String encryptBase64(dynamic data, {bool? usePublicKey}) {
    final bytes = encrypt(data, usePublicKey: usePublicKey);
    return base64Encode(bytes);
  }
  
  // ==================== 内部方法 ====================
  
  /// 使用公钥解密
  Uint8List _decryptWithPublicKey(Uint8List data) {
    // RSA公钥解密（较少使用，通常用于签名验证）
    final cipher = PKCS1Encoding(RSAEngine());
    cipher.init(false, PublicKeyParameter<asymmetric.RSAPublicKey>(_publicKey!));
    return cipher.process(data);
  }
  
  /// 使用私钥解密
  Uint8List _decryptWithPrivateKey(Uint8List data) {
    final cipher = PKCS1Encoding(RSAEngine());
    cipher.init(false, PrivateKeyParameter<asymmetric.RSAPrivateKey>(_privateKey!));
    return cipher.process(data);
  }
  
  /// 使用公钥加密
  Uint8List _encryptWithPublicKey(Uint8List data) {
    final cipher = PKCS1Encoding(RSAEngine());
    cipher.init(true, PublicKeyParameter<asymmetric.RSAPublicKey>(_publicKey!));
    return cipher.process(data);
  }
  
  /// 使用私钥加密（签名）
  Uint8List _encryptWithPrivateKey(Uint8List data) {
    final cipher = PKCS1Encoding(RSAEngine());
    cipher.init(true, PrivateKeyParameter<asymmetric.RSAPrivateKey>(_privateKey!));
    return cipher.process(data);
  }
  
  /// 字节数组转十六进制字符串
  String _bytesToHex(Uint8List bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
