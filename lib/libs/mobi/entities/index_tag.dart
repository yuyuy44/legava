/// 索引标签
///
/// 对应原项目: lib/mobi/entities/IndexTag.kt
///
/// 存储单个索引标签的信息
class IndexTag {
  /// 标签ID
  final int tagId;

  /// 标签值列表
  final List<int> tagValues;

  const IndexTag({required this.tagId, required this.tagValues});

  @override
  String toString() {
    return 'IndexTag(tagId: $tagId, values: ${tagValues.length})';
  }
}
