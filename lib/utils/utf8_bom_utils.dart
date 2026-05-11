/// UTF-8 BOM 工具类 - 对应原项目的 Utf8BomUtils
///
/// 用于处理 UTF-8 BOM（Byte Order Mark）
library;

import 'dart:typed_data';

/// UTF-8 BOM 工具类
class Utf8BomUtils {
  /// UTF-8 BOM 字节序列
  static final List<int> utf8Bom = [0xEF, 0xBB, 0xBF];

  /// 移除 UTF-8 BOM
  ///
  /// 对应原项目: fun removeUTF8BOM(bytes: ByteArray): ByteArray
  ///
  /// [bytes] 原始字节数据
  /// 返回: 移除BOM后的字节数据
  static Uint8List removeUTF8BOM(Uint8List bytes) {
    if (bytes.length < 3) {
      return bytes;
    }

    // 检查是否有 UTF-8 BOM
    if (bytes[0] == utf8Bom[0] &&
        bytes[1] == utf8Bom[1] &&
        bytes[2] == utf8Bom[2]) {
      // 移除前3个字节
      return bytes.sublist(3);
    }

    return bytes;
  }

  /// 检查是否包含 UTF-8 BOM
  ///
  /// [bytes] 字节数据
  /// 返回: 是否包含BOM
  static bool hasUTF8BOM(Uint8List bytes) {
    if (bytes.length < 3) {
      return false;
    }

    return bytes[0] == utf8Bom[0] &&
        bytes[1] == utf8Bom[1] &&
        bytes[2] == utf8Bom[2];
  }

  /// 添加 UTF-8 BOM
  ///
  /// [bytes] 原始字节数据
  /// 返回: 添加BOM后的字节数据
  static Uint8List addUTF8BOM(Uint8List bytes) {
    final result = Uint8List(bytes.length + 3);
    result[0] = utf8Bom[0];
    result[1] = utf8Bom[1];
    result[2] = utf8Bom[2];
    result.setRange(3, result.length, bytes);
    return result;
  }
}
