/// PalmDoc文件头
///
/// 对应原项目: lib/mobi/entities/PalmDocHeader.kt
///
/// 存储PalmDoc格式的头部信息
class PalmDocHeader {
  /// 压缩类型
  final int compression;

  /// 文本记录数量
  final int numTextRecords;

  /// 记录大小
  final int recordSize;

  /// 加密类型
  final int encryption;

  const PalmDocHeader({
    required this.compression,
    required this.numTextRecords,
    required this.recordSize,
    required this.encryption,
  });

  @override
  String toString() {
    return 'PalmDocHeader(compression: $compression, numTextRecords: $numTextRecords)';
  }
}
