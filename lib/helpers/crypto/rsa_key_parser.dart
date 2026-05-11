/// ASN.1 DER密钥解析工具
/// 
/// 用于解析PEM/DER格式的RSA公钥和私钥
library;

import 'dart:typed_data';
import 'package:asn1lib/asn1lib.dart';
import 'package:pointycastle/export.dart';

/// RSA密钥解析器
class RsaKeyParser {
  /// 解析PKCS#1格式的RSAPrivateKey（DER编码）
  /// 
  /// 格式：RSAPrivateKey ::= SEQUENCE {
  ///   version           Version,
  ///   modulus           INTEGER,  -- n
  ///   publicExponent    INTEGER,  -- e
  ///   privateExponent   INTEGER,  -- d
  ///   prime1            INTEGER,  -- p
  ///   prime2            INTEGER,  -- q
  ///   exponent1         INTEGER,  -- d mod (p-1)
  ///   exponent2         INTEGER,  -- d mod (q-1)
  ///   coefficient       INTEGER   -- (inverse of q) mod p
  /// }
  static RSAPrivateKey parsePkcs1PrivateKey(Uint8List data) {
    final parser = ASN1Parser(data);
    final sequence = parser.nextObject() as ASN1Sequence;
    
    // 跳过version（第一个元素）
    final modulus = sequence.elements[1] as ASN1Integer;
    // ignore: unused_local_variable
    final publicExponent = sequence.elements[2] as ASN1Integer;
    final privateExponent = sequence.elements[3] as ASN1Integer;
    final prime1 = sequence.elements[4] as ASN1Integer;
    final prime2 = sequence.elements[5] as ASN1Integer;
    // ignore: unused_local_variable
    final exponent1 = sequence.elements[6] as ASN1Integer;
    // ignore: unused_local_variable
    final exponent2 = sequence.elements[7] as ASN1Integer;
    // ignore: unused_local_variable
    final coefficient = sequence.elements[8] as ASN1Integer;
    
    return RSAPrivateKey(
      _bytesToBigInt(modulus.valueBytes()),
      _bytesToBigInt(privateExponent.valueBytes()),
      _bytesToBigInt(prime1.valueBytes()),
      _bytesToBigInt(prime2.valueBytes()),
      // publicExponent是可选参数，PointyCastle会自动计算
    );
  }
  
  /// 解析PKCS#8格式的PrivateKeyInfo（DER编码）
  /// 
  /// 格式：PrivateKeyInfo ::= SEQUENCE {
  ///   version                   Version,
  ///   privateKeyAlgorithm       PrivateKeyAlgorithmIdentifier,
  ///   privateKey                PrivateKey,
  ///   attributes           [0]  IMPLICIT Attributes OPTIONAL
  /// }
  static RSAPrivateKey parsePkcs8PrivateKey(Uint8List data) {
    final parser = ASN1Parser(data);
    final sequence = parser.nextObject() as ASN1Sequence;
    
    // 第二个元素是privateKey（OCTET STRING）
    final privateKeyOctetString = sequence.elements[2] as ASN1OctetString;
    final privateKeyBytes = privateKeyOctetString.valueBytes();
    
    // 内部是PKCS#1格式的RSAPrivateKey
    return parsePkcs1PrivateKey(privateKeyBytes);
  }
  
  /// 解析X.509 SubjectPublicKeyInfo（DER编码）
  /// 
  /// 格式：SubjectPublicKeyInfo ::= SEQUENCE {
  ///   algorithm            AlgorithmIdentifier,
  ///   subjectPublicKey     BIT STRING
  /// }
  static RSAPublicKey parseSubjectPublicKeyInfo(Uint8List data) {
    final parser = ASN1Parser(data);
    final sequence = parser.nextObject() as ASN1Sequence;
    
    // 第二个元素是subjectPublicKey（BIT STRING）
    final publicKeyBitString = sequence.elements[1] as ASN1BitString;
    final publicKeyBytes = publicKeyBitString.valueBytes();
    
    // 内部是PKCS#1格式的RSAPublicKey
    return parsePkcs1PublicKey(publicKeyBytes);
  }
  
  /// 解析PKCS#1格式的RSAPublicKey（DER编码）
  /// 
  /// 格式：RSAPublicKey ::= SEQUENCE {
  ///   modulus           INTEGER,  -- n
  ///   publicExponent    INTEGER   -- e
  /// }
  static RSAPublicKey parsePkcs1PublicKey(Uint8List data) {
    final parser = ASN1Parser(data);
    final sequence = parser.nextObject() as ASN1Sequence;
    
    final modulus = sequence.elements[0] as ASN1Integer;
    final publicExponent = sequence.elements[1] as ASN1Integer;
    
    return RSAPublicKey(
      _bytesToBigInt(modulus.valueBytes()),
      _bytesToBigInt(publicExponent.valueBytes()),
    );
  }
  
  /// 判断PEM格式类型
  static String detectPemType(String pem) {
    if (pem.contains('BEGIN RSA PRIVATE KEY')) {
      return 'PKCS1';
    } else if (pem.contains('BEGIN PRIVATE KEY')) {
      return 'PKCS8';
    } else if (pem.contains('BEGIN RSA PUBLIC KEY')) {
      return 'PKCS1_PUBLIC';
    } else if (pem.contains('BEGIN PUBLIC KEY')) {
      return 'X509';
    }
    throw ArgumentError('Unknown PEM format');
  }
  
  /// 清理PEM格式并返回字节数组和类型
  static ({Uint8List bytes, String type}) decodePem(String pem) {
    final type = detectPemType(pem);
    
    final cleaned = pem
        .replaceAll(RegExp(r'-----BEGIN [^-]+-----'), '')
        .replaceAll(RegExp(r'-----END [^-]+-----'), '')
        .replaceAll('\n', '')
        .replaceAll('\r', '')
        .trim();
    
    final bytes = _base64Decode(cleaned);
    return (bytes: bytes, type: type);
  }
  
  /// 解析PEM格式的私钥
  static RSAPrivateKey parsePrivateKeyPem(String pem) {
    final result = decodePem(pem);
    
    switch (result.type) {
      case 'PKCS1':
        return parsePkcs1PrivateKey(result.bytes);
      case 'PKCS8':
        return parsePkcs8PrivateKey(result.bytes);
      default:
        throw ArgumentError('Invalid private key PEM type: ${result.type}');
    }
  }
  
  /// 解析PEM格式的公钥
  static RSAPublicKey parsePublicKeyPem(String pem) {
    final result = decodePem(pem);
    
    switch (result.type) {
      case 'PKCS1_PUBLIC':
        return parsePkcs1PublicKey(result.bytes);
      case 'X509':
        return parseSubjectPublicKeyInfo(result.bytes);
      default:
        throw ArgumentError('Invalid public key PEM type: ${result.type}');
    }
  }
  
  // ==================== 内部方法 ====================
  
  /// Base64解码（支持标准Base64）
  static Uint8List _base64Decode(String input) {
    const String base64Chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
    
    // 移除填充
    input = input.replaceAll('=', '');
    
    final bytes = <int>[];
    var buffer = 0;
    var bitsLeft = 0;
    
    for (final char in input.runes) {
      final index = base64Chars.indexOf(String.fromCharCode(char));
      if (index == -1) continue;
      
      buffer = (buffer << 6) | index;
      bitsLeft += 6;
      
      if (bitsLeft >= 8) {
        bitsLeft -= 8;
        bytes.add((buffer >> bitsLeft) & 0xFF);
      }
    }
    
    return Uint8List.fromList(bytes);
  }
  
  /// 字节数组转BigInt（大端序）
  static BigInt _bytesToBigInt(Uint8List bytes) {
    // ASN.1 INTEGER可能有一个前导0x00表示正数，需要去除
    var start = 0;
    if (bytes.length > 1 && bytes[0] == 0 && (bytes[1] & 0x80) != 0) {
      start = 1; // 跳过符号位
    }
    
    var result = BigInt.zero;
    for (var i = start; i < bytes.length; i++) {
      result = (result << 8) | BigInt.from(bytes[i]);
    }
    
    return result;
  }
}
