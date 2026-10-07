/// 把章节级命中区间映射到**行内**区间
///
/// 对应原项目 ui/book/read/page/HighlightDraw.kt 里的区间裁剪逻辑
/// （上游没有单独成类，散落在绘制过程中）。
///
/// 单独拆出来的理由：这是纯整数运算，可完整单测。绘制时算错一格就会
/// 高亮错位，而错位在真机上很难一眼看出来。
library;

import 'highlight_rule_matcher.dart'; // RuleMatch
import 'highlight_style.dart'; // HighlightStyle

/// 一行内的高亮区间（行内字符索引，起点含、终点不含）
class LineHighlightRange {
  const LineHighlightRange({
    required this.start,
    required this.end,
    required this.style,
    this.ruleId,
  });

  final int start;
  final int end;

  /// 命中命的样式
  final HighlightStyle style;

  /// 来源规则 id（手动标注时为空）
  final int? ruleId;

  bool get isEmpty => end <= start;

  int get length => end - start;
}

/// 求命中区间与某一行的重叠部分
///
/// [matches] 的下标是**整章文本**坐标（与 [TextLine.chapterPosition] 同一
/// 坐标系：标题也在内）。[chapterPosition] / [charSize] 描述该行覆盖的范围。
///
/// 跨行的命中会被**切成多段**，分别在每一行上画——这是必须的：一行一个
/// 绘制单元，没法跨行画一整条。
List<LineHighlightRange> rangesForLine(
  List<RuleMatch> matches,
  int chapterPosition,
  int charSize,
) {
  if (charSize <= 0 || matches.isEmpty) return const <LineHighlightRange>[];
  final lineEnd = chapterPosition + charSize;
  final result = <LineHighlightRange>[];
  for (final m in matches) {
    // 完全在该行之前或之后
    if (m.end <= chapterPosition || m.start >= lineEnd) continue;
    final start = m.start > chapterPosition ? m.start : chapterPosition;
    final end = m.end < lineEnd ? m.end : lineEnd;
    if (end <= start) continue;
    result.add(LineHighlightRange(
      start: start - chapterPosition,
      end: end - chapterPosition,
      style: m.style,
      ruleId: m.ruleId,
    ));
  }
  return result;
}

/// 合并同一行上重叠区间的样式（对应原项目 HighlightStyle.merge 的绘制用法）
///
/// 多个规则命中同一段文字时，样式要叠加：后命中的覆盖先命中的「已开启」
/// 通道，布尔位取或。
HighlightStyle mergeRangeStyles(List<LineHighlightRange> ranges) {
  HighlightStyle? merged;
  for (final range in ranges) {
    merged = HighlightStyle.merge(merged, range.style);
  }
  return merged ?? const HighlightStyle();
}

/// 是否有任何区间需要**逐列绘制**（对应原项目 needsPerColumnDraw）
///
/// 只做背景填充的区间可以整段一次画完；改文字颜色/字重/加下划线等必须
/// 落到具体字符上，绘制路径完全不同。
bool anyNeedsPerColumnDraw(List<LineHighlightRange> ranges) =>
    ranges.any((r) => r.style.needsPerColumnDraw);
