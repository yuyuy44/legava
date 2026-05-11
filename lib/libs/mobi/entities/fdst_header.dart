/// FDST文件分布表头
///
/// 对应原项目: lib/mobi/entities/FdstHeader.kt
///
/// 存储文件分布表的头部信息
class FdstHeader {
  /// 魔术字（标识符）
  final String magic;

  /// 表项数量
  final int numEntries;

  const FdstHeader({required this.magic, required this.numEntries});

  @override
  String toString() {
    return 'FdstHeader(magic: $magic, numEntries: $numEntries)';
  }
}
