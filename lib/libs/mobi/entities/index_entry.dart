import 'index_tag.dart';

/// 索引条目
///
/// 对应原项目: lib/mobi/entities/IndexEntry.kt
///
/// 存储单个索引条目的信息
///
/// 注意：原项目使用Android的SparseArray，Flutter中使用`Map<int, IndexTag>`替代
class IndexEntry {
  /// 标签
  final String label;

  /// 标签列表
  final List<IndexTag> tags;

  /// 标签映射（原项目为`SparseArray<IndexTag>`，Flutter使用`Map<int, IndexTag>`）
  final Map<int, IndexTag> tagMap;

  const IndexEntry({
    required this.label,
    required this.tags,
    required this.tagMap,
  });

  @override
  String toString() {
    return 'IndexEntry(label: $label, tags: ${tags.length})';
  }
}
