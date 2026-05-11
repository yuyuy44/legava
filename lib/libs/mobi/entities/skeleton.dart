/// 骨架
///
/// 对应原项目: lib/mobi/entities/Skeleton.kt
///
/// 存储KF8格式的骨架信息
class Skeleton {
  /// 索引
  final int index;

  /// 名称
  final String name;

  /// 片段数量
  final int numFrag;

  /// 偏移量
  final int offset;

  /// 长度
  final int length;

  const Skeleton({
    required this.index,
    required this.name,
    required this.numFrag,
    required this.offset,
    required this.length,
  });

  @override
  String toString() {
    return 'Skeleton(index: $index, name: $name, numFrag: $numFrag)';
  }
}
