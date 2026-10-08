/// 把一行文本按高亮区间切成带样式的片段
///
/// 对应原项目: ui/book/read/page/HighlightDraw.kt 中"逐字符取样式"的逻辑
/// （上游没有单独成类，散落在绘制循环里）。
///
/// 单独拆出来的理由：这是纯字符串/区间运算，可完整单测。绘制时切错一格
/// 就是高亮错位，而错位在真机上很难一眼看出。
///
/// 用法：把返回的片段拼成 [TextSpan] 树交给单个 [TextPainter]，整行仍然
/// 只有一次 layout + 一次 paint——不需要退回逐列绘制。
library;

import 'highlight_line_range.dart'; // LineHighlightRange
import 'highlight_style.dart'; // HighlightStyle

/// 一行中的一个样式片段
class HighlightSegment {
  const HighlightSegment({
    required this.start,
    required this.end,
    required this.text,
    required this.style,
  });

  /// 行内起始下标（含）
  final int start;

  /// 行内结束下标（不含）
  final int end;

  /// 该片段的文本
  final String text;

  /// 该片段生效的样式（多个规则命中同一段时已合并）
  final HighlightStyle style;

  bool get isPlain => style.isEmpty;
}

/// 按高亮区间切分一整行文本
///
/// 无任何高亮时返回**单个**片段（样式为空），调用方据此走原有的整行绘制，
/// 不必构造 span 树。
List<HighlightSegment> buildSegments(
  String text,
  List<LineHighlightRange> ranges,
) {
  if (text.isEmpty) return const <HighlightSegment>[];

  final usable = ranges.where((r) => !r.isEmpty).toList();
  if (usable.isEmpty) {
    return [HighlightSegment(start: 0, end: text.length, text: text, style: const HighlightStyle())];
  }

  // 收集切点：行的两端 + 每个区间的起止（裁剪到行内）
  final cuts = <int>{0, text.length};
  for (final r in usable) {
    final s = r.start.clamp(0, text.length);
    final e = r.end.clamp(0, text.length);
    if (s < e) {
      cuts.add(s);
      cuts.add(e);
    }
  }
  final points = cuts.toList()..sort();

  final result = <HighlightSegment>[];
  for (var i = 0; i < points.length - 1; i++) {
    final start = points[i];
    final end = points[i + 1];
    if (end <= start) continue;

    // 该片段被哪些区间覆盖 → 合并它们的样式
    HighlightStyle? merged;
    for (final r in usable) {
      if (r.start <= start && r.end >= end) {
        merged = HighlightStyle.merge(merged, r.style);
      }
    }
    result.add(HighlightSegment(
      start: start,
      end: end,
      text: text.substring(start, end),
      style: merged ?? const HighlightStyle(),
    ));
  }
  return result;
}
