import 'decompressor.dart';

/// LZ77解压器
///
/// 对应原项目: lib/mobi/decompress/Lz77Decompressor.kt
///
/// 实现LZ77压缩算法的解压逻辑
class Lz77Decompressor implements Decompressor {
  /// 文本记录大小
  final int textRecordSize;

  /// 字节数组池（用于复用内存，优化性能）
  final List<List<int>> _pool = [];
  int _poolIndex = 0;

  Lz77Decompressor(this.textRecordSize);

  /// 从池中获取或创建字节数组
  List<int> _acquireFromPool() {
    if (_poolIndex < _pool.length) {
      return _pool[_poolIndex++];
    }
    final buffer = List<int>.filled(textRecordSize, 0);
    _pool.add(buffer);
    _poolIndex++;
    return buffer;
  }

  /// 释放字节数组回池
  void _releaseToPool(List<int> buffer) {
    _poolIndex--;
  }

  @override
  List<int> decompress(List<int> data) {
    final out = _acquireFromPool();

    var i = 0;
    var o = 0;

    while (i < data.length) {
      var c = data[i++] & 0x00FF;

      if (c >= 0x01 && c <= 0x08) {
        // 直接复制1-8个字节
        var j = 0;
        while (j < c && i + j < data.length) {
          out[o++] = data[i + j];
          j++;
        }
        i += c;
      } else if (c <= 0x7f) {
        // 单字节直接输出
        out[o++] = c;
      } else if (c >= 0xC0) {
        // 空格 + 转换字节
        out[o++] = 0x20; // 空格
        out[o++] = c ^ 0x80;
      } else {
        // LZ77压缩引用
        if (i < data.length) {
          c = (c << 8) | (data[i++] & 0xFF);
          final length = (c & 0x0007) + 3;
          final location = (c >> 3) & 0x7FF;

          if (location >= 1 && location <= o) {
            for (var j = 0; j < length; j++) {
              final idx = o - location;
              out[o++] = out[idx];
            }
          }
        }
      }
    }

    // 提取实际使用的部分
    final result = out.sublist(0, o);

    _releaseToPool(out);
    return result;
  }

  @override
  String toString() {
    return 'Lz77Decompressor(textRecordSize: $textRecordSize)';
  }
}
