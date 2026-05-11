import 'dart:convert';
import 'package:crypto/crypto.dart';

/// MD5 工具类 - 对应原 Android 项目的 MD5Utils.kt
class MD5Utils {
  /// MD5 加密
  static String md5Encode(String input) {
    final bytes = utf8.encode(input);
    final digest = md5.convert(bytes);
    return digest.toString();
  }

  /// MD5 加密（字节数组）
  static String md5EncodeBytes(List<int> bytes) {
    final digest = md5.convert(bytes);
    return digest.toString();
  }

  /// 文件 MD5（需要传入文件字节）
  static String md5EncodeFile(List<int> fileBytes) {
    return md5EncodeBytes(fileBytes);
  }

  /// MD5 加密（16位，取中间16字符）- 对应原项目 md5Encode16
  ///
  /// 原项目实现：reStr.substring(8, 24)
  static String md5Encode16(String input) {
    final fullMd5 = md5Encode(input);
    // 取中间16个字符（索引 8-23）
    return fullMd5.substring(8, 24);
  }
}
