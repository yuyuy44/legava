import 'decompressor.dart';

/// 纯文本解压器（无压缩）
///
/// 对应原项目: lib/mobi/decompress/PlainDecompressor.kt
///
/// 对于未压缩的数据，直接返回原始数据
class PlainDecompressor implements Decompressor {
  @override
  List<int> decompress(List<int> data) {
    // 无压缩，直接返回
    return data;
  }

  @override
  String toString() {
    return 'PlainDecompressor()';
  }
}
