/// TAGX标签
///
/// 对应原项目: lib/mobi/entities/TagxTag.kt
///
/// 存储单个TAGX标签的信息
class TagxTag {
  /// 标签ID
  final int tag;

  /// 值数量
  final int numValues;

  /// 位掩码
  final int bitmask;

  /// 控制字节
  final int controlByte;

  const TagxTag({
    required this.tag,
    required this.numValues,
    required this.bitmask,
    required this.controlByte,
  });

  @override
  String toString() {
    return 'TagxTag(tag: $tag, numValues: $numValues)';
  }
}
