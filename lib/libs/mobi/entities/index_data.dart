import 'index_entry.dart';

/// 索引数据
///
/// 对应原项目: lib/mobi/entities/IndexData.kt
///
/// 存储完整的索引数据，包括条目表和CNCX映射
///
/// 注意：原项目使用Android的SparseArray，Flutter中使用`Map<int, String>`替代
class IndexData {
  /// 索引条目表
  final List<IndexEntry> table;

  /// CNCX映射（原项目为`SparseArray<String>`，Flutter使用`Map<int, String>`）
  final Map<int, String> cncx;

  const IndexData({required this.table, required this.cncx});

  @override
  String toString() {
    return 'IndexData(table: ${table.length} entries, cncx: ${cncx.length} items)';
  }
}
