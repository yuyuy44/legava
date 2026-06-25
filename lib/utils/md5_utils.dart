import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

/// MD5 工具类 - 对应原 Android 项目的 MD5Utils.kt
class MD5Utils {
  /// MD5 加密
  ///
  /// 对应原项目: MD5Utils.md5Encode(str: String?)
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
  ///
  /// **注意**: 此方法会将所有字节加载到内存。对于大文件,请使用 [md5EncodeFileStream]
  /// 进行流式计算,避免内存溢出。
  static String md5EncodeFile(List<int> fileBytes) {
    return md5EncodeBytes(fileBytes);
  }

  /// 流式计算文件 MD5（对应原项目 md5Encode(inputStream: InputStream) Line 25-27）
  ///
  /// 使用流式处理,避免将大文件全部加载到内存。
  /// 原项目使用 DigestUtil.digester("MD5").digestHex(inputStream),
  /// Flutter 中使用 crypto 包的 md5.bind(stream) 实现等效的流式哈希。
  ///
  /// [file] 文件对象
  ///
  /// 返回: 文件的 MD5 哈希值（32位十六进制字符串）
  static Future<String> md5EncodeFileStream(File file) async {
    final stream = file.openRead();
    final digest = await md5.bind(stream).last;
    return digest.toString();
  }

  /// 流式计算 Stream MD5（对应原项目 md5Encode(inputStream: InputStream)）
  ///
  /// 适用于网络流、文件流等任意数据流。
  ///
  /// [stream] 数据流
  ///
  /// 返回: 数据流的 MD5 哈希值（32位十六进制字符串）
  static Future<String> md5EncodeStream(Stream<List<int>> stream) async {
    final digest = await md5.bind(stream).last;
    return digest.toString();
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
