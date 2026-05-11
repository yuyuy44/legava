import 'dart:convert';

/// MOBI字节缓冲区扩展工具类
///
/// 对应原项目: lib/mobi/utils/ByteBufferExtensions.kt
///
/// 提供ByteBuffer的读取扩展方法，用于解析MOBI文件格式
class ByteBufferExtensions {
  /// 从指定偏移量读取字节数组
  static List<int> readByteArray(List<int> buffer, int offset, int len) {
    if (offset < 0 || offset + len > buffer.length) {
      throw RangeError(
        'Offset $offset and length $len out of bounds for buffer of length ${buffer.length}',
      );
    }
    return buffer.sublist(offset, offset + len);
  }

  /// 从当前位置读取字节数组
  static List<int> readByteArrayFromPosition(
    List<int> buffer,
    int position,
    int len,
  ) {
    return readByteArray(buffer, position, len);
  }

  /// 从指定偏移量读取Int数组（每个Int占4字节）
  static List<int> readIntArray(List<int> buffer, int offset, int len) {
    final result = <int>[];
    for (int i = 0; i < len; i++) {
      result.add(readInt32(buffer, offset + i * 4));
    }
    return result;
  }

  /// 从指定偏移量读取UInt16数组（每个UInt16占2字节）
  static List<int> readUInt16Array(List<int> buffer, int offset, int len) {
    final result = <int>[];
    for (int i = 0; i < len; i++) {
      result.add(readUInt16(buffer, offset + i * 2));
    }
    return result;
  }

  /// 从指定偏移量读取字符串
  static String readString(List<int> buffer, int offset, int len) {
    final bytes = readByteArray(buffer, offset, len);
    // 移除末尾的空字符
    final endIndex = bytes.indexOf(0);
    final actualBytes = endIndex >= 0 ? bytes.sublist(0, endIndex) : bytes;
    return String.fromCharCodes(actualBytes);
  }

  /// 从指定偏移量读取字符串（指定编码）
  static String readStringWithEncoding(
    List<int> buffer,
    int offset,
    int len,
    Encoding encoding,
  ) {
    final bytes = readByteArray(buffer, offset, len);
    final endIndex = bytes.indexOf(0);
    final actualBytes = endIndex >= 0 ? bytes.sublist(0, endIndex) : bytes;
    return encoding.decode(actualBytes);
  }

  /// 从指定偏移量读取UInt8
  static int readUInt8(List<int> buffer, int offset) {
    if (offset < 0 || offset >= buffer.length) {
      throw RangeError('Offset $offset out of bounds');
    }
    return buffer[offset] & 0xFF;
  }

  /// 从指定偏移量读取UInt16（大端序）
  static int readUInt16(List<int> buffer, int offset) {
    if (offset < 0 || offset + 1 >= buffer.length) {
      throw RangeError('Offset $offset out of bounds for reading UInt16');
    }
    return ((buffer[offset] & 0xFF) << 8) | (buffer[offset + 1] & 0xFF);
  }

  /// 从指定偏移量读取UInt32（大端序）
  static int readUInt32(List<int> buffer, int offset) {
    if (offset < 0 || offset + 3 >= buffer.length) {
      throw RangeError('Offset $offset out of bounds for reading UInt32');
    }
    return ((buffer[offset] & 0xFF) << 24) |
        ((buffer[offset + 1] & 0xFF) << 16) |
        ((buffer[offset + 2] & 0xFF) << 8) |
        (buffer[offset + 3] & 0xFF);
  }

  /// 从指定偏移量读取UInt64（大端序）
  static int readUInt64(List<int> buffer, int offset) {
    if (offset < 0 || offset + 7 >= buffer.length) {
      throw RangeError('Offset $offset out of bounds for reading UInt64');
    }
    // Dart int可以表示64位整数
    return ((buffer[offset] & 0xFF) << 56) |
        ((buffer[offset + 1] & 0xFF) << 48) |
        ((buffer[offset + 2] & 0xFF) << 40) |
        ((buffer[offset + 3] & 0xFF) << 32) |
        ((buffer[offset + 4] & 0xFF) << 24) |
        ((buffer[offset + 5] & 0xFF) << 16) |
        ((buffer[offset + 6] & 0xFF) << 8) |
        (buffer[offset + 7] & 0xFF);
  }

  /// 读取Int32（有符号，大端序）
  static int readInt32(List<int> buffer, int offset) {
    if (offset < 0 || offset + 3 >= buffer.length) {
      throw RangeError('Offset $offset out of bounds for reading Int32');
    }
    final value =
        ((buffer[offset] & 0xFF) << 24) |
        ((buffer[offset + 1] & 0xFF) << 16) |
        ((buffer[offset + 2] & 0xFF) << 8) |
        (buffer[offset + 3] & 0xFF);
    // 转换为有符号整数
    return value >= 0x80000000 ? value - 0x100000000 : value;
  }
}
