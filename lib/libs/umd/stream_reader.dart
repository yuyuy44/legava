/// 流读取器（对应原项目 StreamReader）
library;

import 'dart:io';
import 'dart:typed_data';

/// Dart 中的 ShortType 类型别名（16位有符号整数）
typedef ShortType = int;

/// 流读取器 - 对应原项目 me.ag2s.umdlib.tool.StreamReader
class StreamReader {
  final RandomAccessFile _file;
  int offset = 0;
  int size = 0;

  StreamReader(this._file);

  /// 读取无符号 8 位整数
  int readUint8() {
    final buffer = Uint8List(1);
    _file.readIntoSync(buffer);
    _incCount(1);
    return buffer[0] & 0xFF;
  }

  /// 读取有符号 8 位整数
  int readByte() {
    final buffer = Uint8List(1);
    _file.readIntoSync(buffer);
    _incCount(1);
    return buffer[0];
  }

  /// 读取指定长度的字节数组
  Uint8List? readBytes(int len) {
    if (len < 0) {
      throw Exception('Length must > 0: $len');
    }
    if (len == 0) {
      return null;
    }
    final buffer = Uint8List(len);
    _file.readIntoSync(buffer);
    _incCount(len);
    return buffer;
  }

  /// 读取小端序 16 位整数
  ShortType readShortLe() {
    final buffer = Uint8List(2);
    _file.readIntoSync(buffer);
    _incCount(2);
    return (buffer[1] << 8 | buffer[0]) & 0xFFFF;
  }

  /// 读取大端序 16 位整数
  ShortType readShort() {
    final buffer = Uint8List(2);
    _file.readIntoSync(buffer);
    _incCount(2);
    return (buffer[0] << 8 | buffer[1]) & 0xFFFF;
  }

  /// 读取小端序 32 位整数
  int readIntLe() {
    final buffer = Uint8List(4);
    _file.readIntoSync(buffer);
    _incCount(4);
    return (buffer[3] << 24 | buffer[2] << 16 | buffer[1] << 8 | buffer[0]);
  }

  /// 读取大端序 32 位整数
  int readInt() {
    final buffer = Uint8List(4);
    _file.readIntoSync(buffer);
    _incCount(4);
    return (buffer[0] << 24 | buffer[1] << 16 | buffer[2] << 8 | buffer[3]);
  }

  /// 跳过指定长度的字节
  void skip(int len) {
    readBytes(len);
  }

  /// 更新偏移量
  void _incCount(int value) {
    final temp = offset + value;
    if (temp < 0) {
      offset = 0x7FFFFFFF; // Integer.MAX_VALUE
    } else {
      offset = temp;
    }
  }
}
