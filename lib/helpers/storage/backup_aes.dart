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
import '../config/local_config.dart';

/// 备份 AES 加密类（对应原项目: io.legado.app.help.storage.BackupAES）
///
/// 对应原项目 BackupAES.kt Line 7-8:
///   class BackupAES : AES(
///       MD5Utils.md5Encode(LocalConfig.password ?: "").encodeToByteArray(0, 16)
///   )
///
/// 构造时自动从 LocalConfig 读取密码（与原项目行为一致）；
/// 可通过 [password] 参数显式覆盖（用于测试）。
class BackupAES {
  /// 密钥长度（字节）
  static const int keyLength = 16;

  /// 密码（默认从 LocalConfig.password 读取；为 null 时取 LocalConfig.password，否则空字符串）
  final String _password;

  /// AES 引擎
  late final BlockCipher _aesEngine;

  /// 构造函数
  ///
  /// [password] 显式指定密码；不传时从 LocalConfig.password 读取（对应原项目默认行为）
  BackupAES({String? password})
      : _password = password ?? _readLocalPassword() {
    _initCipher();
  }

  /// 读取 LocalConfig.password（对应原项目 LocalConfig.password ?: ""）
  ///
  /// 在 LocalConfig 未初始化时（如单元测试）返回空字符串，避免抛出异常。
  static String _readLocalPassword() {
    try {
      return LocalConfig.password ?? '';
    } catch (e) {
      return '';
    }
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
  ///
  /// 对应原项目 Hutool AES.encryptBase64：加密失败时抛出异常，由调用方决定回退策略。
  String encryptBase64(String data) {
    final dataBytes = utf8.encode(data);
    final encrypted = _encrypt(dataBytes);
    return base64Encode(encrypted);
  }

  /// 解密 Base64 字符串并返回明文（对应原项目的 decryptStr）
  ///
  /// 对应原项目 Hutool AES.decryptStr：解密失败时抛出异常，由调用方决定回退策略。
  String decryptStr(String encryptedData) {
    final encryptedBytes = base64Decode(encryptedData);
    final decrypted = _decrypt(encryptedBytes);
    return utf8.decode(decrypted);
  }

  /// 解密 Base64 字符串（旧接口，保留以向后兼容）
  ///
  /// @deprecated 请使用 [decryptStr] 以对齐原项目命名。
  String decryptBase64(String encryptedData) => decryptStr(encryptedData);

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
