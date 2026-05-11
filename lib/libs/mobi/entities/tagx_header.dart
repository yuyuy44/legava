/// TAGX标签表头
///
/// 对应原项目: lib/mobi/entities/TagxHeader.kt
///
/// 存储TAGX标签表的头部信息
class TagxHeader {
  /// 魔术字（标识符）
  final String magic;

  /// 头部长度
  final int length;

  /// 控制字节数量
  final int numControlBytes;

  const TagxHeader({
    required this.magic,
    required this.length,
    required this.numControlBytes,
  });

  @override
  String toString() {
    return 'TagxHeader(magic: $magic, numControlBytes: $numControlBytes)';
  }
}
