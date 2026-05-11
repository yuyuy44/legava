/// 备份加密
///
/// 对应原项目: io.legado.app.help.storage.BackupAES
///
/// 使用 AES 加密/解密备份文件
library;

import 'dart:convert';
import 'dart:typed_data';
import 'package:pointycastle/export.dart';
import 'package:crypto/crypto.dart' as crypto;

/// 备份 AES 加密类（对应原项目: io.legado.app.help.storage.BackupAES）
class BackupAES {
  /// 密钥长度（字节）
  static const int keyLength = 16;

  /// 密码（从 LocalConfig 获取，当前使用空字符串作为默认值）
  final String _password;

  /// AES 引擎
  late final BlockCipher _aesEngine;

  /// 构造函数
  BackupAES({String password = ''}) : _password = password {
    _initCipher();
  }

  /// 初始化加密器
  void _initCipher() {
    // 使用 MD5 对密码进行哈希，取前 16 字节作为密钥
    final keyBytes = _generateKey(_password);

    _aesEngine = AESEngine();
    _aesEngine.init(true, KeyParameter(keyBytes));
  }

  /// 生成密钥（MD5 哈希）
  Uint8List _generateKey(String password) {
    final bytes = utf8.encode(password);
    final digest = crypto.md5.convert(bytes);
    return Uint8List.fromList(digest.bytes.sublist(0, keyLength));
  }

  /// 加密并返回 Base64 字符串（对应原项目的 encryptBase64）
  String encryptBase64(String data) {
    try {
      final dataBytes = utf8.encode(data);
      final encrypted = _encrypt(dataBytes);
      return base64Encode(encrypted);
    } catch (e) {
      print('BackupAES.encryptBase64 失败: $e');
      return data; // 加密失败时返回原文
    }
  }

  /// 解密 Base64 字符串
  String decryptBase64(String encryptedData) {
    try {
      final encryptedBytes = base64Decode(encryptedData);
      final decrypted = _decrypt(encryptedBytes);
      return utf8.decode(decrypted);
    } catch (e) {
      print('BackupAES.decryptBase64 失败: $e');
      return encryptedData; // 解密失败时返回原文
    }
  }

  /// 加密数据
  ///
  /// 对应原项目: class BackupAES : AES(...)
  ///
  /// [data] 原始数据
  /// [password] 密码（未使用，使用构造函数的密码）
  /// 返回：加密后的数据
  Uint8List encrypt(Uint8List data, String password) {
    return _encrypt(data);
  }

  /// 内部加密方法
  Uint8List _encrypt(Uint8List data) {
    // PKCS7 填充
    final paddedData = _padData(data);
    final encrypted = Uint8List(paddedData.length);

    // AES-ECB 模式加密
    for (
      var offset = 0;
      offset < paddedData.length;
      offset += _aesEngine.blockSize
    ) {
      _aesEngine.processBlock(paddedData, offset, encrypted, offset);
    }

    return encrypted;
  }

  /// 解密数据
  ///
  /// [data] 加密数据
  /// [password] 密码（未使用，使用构造函数的密码）
  /// 返回：解密后的数据
  Uint8List decrypt(Uint8List data, String password) {
    return _decrypt(data);
  }

  /// 内部解密方法
  Uint8List _decrypt(Uint8List data) {
    // 创建解密器
    final decryptEngine = AESEngine();
    final keyBytes = _generateKey(_password);
    decryptEngine.init(false, KeyParameter(keyBytes));

    final decrypted = Uint8List(data.length);

    // AES-ECB 模式解密
    for (
      var offset = 0;
      offset < data.length;
      offset += decryptEngine.blockSize
    ) {
      decryptEngine.processBlock(data, offset, decrypted, offset);
    }

    // 移除 PKCS7 填充
    return _unpadData(decrypted);
  }

  /// 填充数据（PKCS7）
  Uint8List _padData(Uint8List data) {
    final blockSize = _aesEngine.blockSize;
    final padding = blockSize - (data.length % blockSize);
    final padded = Uint8List(data.length + padding);
    padded.setRange(0, data.length, data);
    padded.fillRange(data.length, padded.length, padding);
    return padded;
  }

  /// 移除填充（PKCS7）
  Uint8List _unpadData(Uint8List data) {
    if (data.isEmpty) {
      throw ArgumentError('数据为空');
    }

    final padding = data[data.length - 1];
    if (padding < 1 || padding > 16) {
      throw ArgumentError('无效的填充: $padding');
    }

    // 验证填充
    for (var i = data.length - padding; i < data.length; i++) {
      if (data[i] != padding) {
        throw ArgumentError('填充验证失败');
      }
    }

    return data.sublist(0, data.length - padding);
  }
}
