/// CDIC条目数据
///
/// 对应原项目: lib/mobi/decompress/CDICData.kt
///
/// 存储CDIC字典条目的数据和压缩状态
class CDICEntry {
  /// 数据字节数组
  List<int> data;

  /// 是否已解压
  bool decompressed;

  CDICEntry({required this.data, required this.decompressed});

  @override
  String toString() {
    return 'CDICEntry(data: ${data.length} bytes, decompressed: $decompressed)';
  }
}
