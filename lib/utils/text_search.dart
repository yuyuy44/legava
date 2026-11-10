/// 文本内查找（对应上游 help/HelpTextSearch.kt 的 findTextRanges）
///
/// 供 TextDialog 页内查找与目录搜索高亮共用。
///
/// 忽略大小写、非正则、不重叠；返回所有命中区间，供 TextDialog 高亮与
/// 上一个/下一个导航使用。抽成纯函数便于单测。
library;

List<({int start, int end})> findTextRanges(String text, String query) {
  if (text.isEmpty || query.isEmpty) return const [];
  final lowerText = text.toLowerCase();
  final lowerQuery = query.toLowerCase();
  final ranges = <({int start, int end})>[];
  var from = 0;
  while (from < lowerText.length) {
    final index = lowerText.indexOf(lowerQuery, from);
    if (index < 0) break;
    ranges.add((start: index, end: index + query.length));
    from = index + query.length;
  }
  return ranges;
}

/// 循环切换匹配下标（对应上游 cycleContentMatchIndex）
int cycleTextMatchIndex(int index, int direction, int count) {
  if (count == 0) return -1;
  return ((index + direction) % count + count) % count;
}
