/// 目录项
///
/// 对应原项目: lib/mobi/entities/TOC.kt
///
/// 存储书籍的目录结构，支持嵌套子项
class TOC {
  /// 标签（章节标题）
  final String label;

  /// 链接（href）
  final String href;

  /// 子项列表（可选，支持嵌套目录）
  final List<TOC>? subitems;

  const TOC({required this.label, required this.href, this.subitems});

  @override
  String toString() {
    return 'TOC(label: $label, href: $href, subitems: ${subitems?.length ?? 0})';
  }
}
