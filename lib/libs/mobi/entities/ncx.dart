/// NCX导航控制文件
///
/// 对应原项目: lib/mobi/entities/NCX.kt
///
/// 存储NCX格式的导航信息，支持树形结构
class NCX {
  /// 索引
  final int index;

  /// 偏移量（可选）
  final int? offset;

  /// 大小（可选）
  final int? size;

  /// 标签
  final String label;

  /// 标题级别（可选）
  final int? headingLevel;

  /// 位置列表（可选）
  final List<int>? pos;

  /// 父节点索引（可选）
  final int? parent;

  /// 第一个子节点索引（可选）
  final int? firstChild;

  /// 最后一个子节点索引（可选）
  final int? lastChild;

  /// 子节点列表（可变，用于构建树形结构）
  List<NCX>? children;

  NCX({
    required this.index,
    this.offset,
    this.size,
    required this.label,
    this.headingLevel,
    this.pos,
    this.parent,
    this.firstChild,
    this.lastChild,
    this.children,
  });

  @override
  String toString() {
    return 'NCX(index: $index, label: $label, children: ${children?.length ?? 0})';
  }
}
