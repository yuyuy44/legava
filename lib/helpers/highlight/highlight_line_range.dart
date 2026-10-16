/// 把章节级命中区间映射到**行内**区间
///
/// 对应原项目 ui/book/read/page/HighlightDraw.kt 里的区间裁剪逻辑
/// （上游没有单独成类，散落在绘制过程中）。
///
/// 单独拆出来的理由：这是纯整数运算，可完整单测。绘制时算错一格就会
/// 高亮错位，而错位在真机上很难一眼看出来。
library;

import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight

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

  /// 该行在 [column] 处命中的**规则** id；未命中或命中的是手动标注时返回 null
  ///
  /// 手动标注的 ruleId 为 null（只有规则命中才会带 id），因此天然不会把
  /// 「点手动标注」误判成「点规则」。供阅读页点中正文高亮时决定弹
  /// 「规则操作」还是「标注编辑」。
  static int? ruleIdAtColumn(List<LineHighlightRange> ranges, int column) {
    for (final range in ranges) {
      if (column >= range.start && column < range.end) {
        final ruleId = range.ruleId;
        if (ruleId != null && ruleId >= 0) return ruleId;
      }
    }
    return null;
  }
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

/// 一行内的手动标注（行内字符索引，起点含、终点不含）
///
/// 与 [LineHighlightRange] 的区别是**带标注身份**：渲染只需要样式，但命中测试
/// （点击/长按正文里的标注）必须知道点中的是哪一条，否则无法就地编辑。
class LineManualHighlight {
  const LineManualHighlight({
    required this.highlight,
    required this.start,
    required this.end,
  });

  final BookHighlight highlight;
  final int start;
  final int end;

  bool get isEmpty => end <= start;
}

/// 求手动标注与某一行的重叠部分（下标一一对应的 [matches] / [items]）
///
/// 坐标系同 [rangesForLine]：[chapterPosition] 是整章正文坐标。
/// 跨行的标注会被切成多段——一行一个命中单元。
List<LineManualHighlight> manualRangesForLine(
  List<RuleMatch> matches,
  List<BookHighlight> items,
  int chapterPosition,
  int charSize,
) {
  if (charSize <= 0 || matches.isEmpty) return const <LineManualHighlight>[];
  final lineEnd = chapterPosition + charSize;
  final result = <LineManualHighlight>[];
  for (var i = 0; i < matches.length && i < items.length; i++) {
    final m = matches[i];
    if (m.end <= chapterPosition || m.start >= lineEnd) continue;
    final start = m.start > chapterPosition ? m.start : chapterPosition;
    final end = m.end < lineEnd ? m.end : lineEnd;
    if (end <= start) continue;
    result.add(
      LineManualHighlight(
        highlight: items[i],
        start: start - chapterPosition,
        end: end - chapterPosition,
      ),
    );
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
