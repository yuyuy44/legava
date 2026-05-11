/// UMD 工具类（对应原项目 UmdUtils）
library;

import 'dart:typed_data';
import 'package:archive/archive_io.dart';

/// UMD 工具类（对应原项目 me.ag2s.umdlib.tool.UmdUtils）
class UmdUtils {
  /// 将字符串编码成Unicode形式的byte[]（UTF-16LE）
  static Uint8List stringToUnicodeBytes(String s) {
    if (s.isEmpty) {
      return Uint8List(0);
    }

    final bytes = <int>[];
    for (final codeUnit in s.codeUnits) {
      bytes.add(codeUnit & 0xFF); // 低字节
      bytes.add((codeUnit >> 8) & 0xFF); // 高字节
    }
    return Uint8List.fromList(bytes);
  }

  /// 将编码成Unicode形式的byte[]解码成原始字符串（UTF-16LE）
  static String unicodeBytesToString(Uint8List? bytes) {
    // 修复一些文件属性空值的问题
    if (bytes == null || bytes.isEmpty) {
      return '';
    }

    final chars = <int>[];
    for (int i = 0; i < bytes.length; i += 2) {
      if (i + 1 < bytes.length) {
        final charCode = bytes[i] | (bytes[i + 1] << 8);
        chars.add(charCode);
      }
    }
    return String.fromCharCodes(chars);
  }

  /// 将byte[]转化成Hex形式
  static String toHex(Uint8List? bArr) {
    if (bArr == null || bArr.isEmpty) {
      return '';
    }

    final sb = StringBuffer();
    for (final b in bArr) {
      final sTmp = b.toRadixString(16).toUpperCase();
      if (sTmp.length < 2) {
        sb.write('0');
      }
      sb.write(sTmp);
    }
    return sb.toString();
  }

  /// 解压缩zip的byte[]（使用 ZLib）
  static Uint8List decompress(Uint8List compress) {
    final decoder = const ZLibDecoder();
    final decompressed = decoder.decodeBytes(compress);
    return Uint8List.fromList(decompressed);
  }
}
