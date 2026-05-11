/// 片段
///
/// 对应原项目: lib/mobi/entities/Fragment.kt
///
/// 存储KF8格式的片段信息
class Fragment {
  /// 插入偏移量
  final int insertOffset;

  /// 选择器
  final String selector;

  /// 索引
  final int index;

  /// 偏移量
  final int offset;

  /// 长度
  final int length;

  const Fragment({
    required this.insertOffset,
    required this.selector,
    required this.index,
    required this.offset,
    required this.length,
  });

  @override
  String toString() {
    return 'Fragment(index: $index, offset: $offset, length: $length)';
  }
}
