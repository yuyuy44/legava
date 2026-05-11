/// PTAGX标签数据
///
/// 对应原项目: lib/mobi/entities/Ptagx.kt
///
/// 存储PTAGX标签的数据
class Ptagx {
  /// 标签ID
  final int tag;

  /// 标签值计数
  final int tagValueCount;

  /// 值计数（可选）
  final int? valueCount;

  /// 值字节数（可选）
  final int? valueBytes;

  const Ptagx({
    required this.tag,
    required this.tagValueCount,
    this.valueCount,
    this.valueBytes,
  });

  @override
  String toString() {
    return 'Ptagx(tag: $tag, tagValueCount: $tagValueCount)';
  }
}
