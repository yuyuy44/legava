import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/highlight/highlight_rule_matcher.dart';
import 'package:legava/helpers/highlight/highlight_line_range.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';

void main() {
  const s1 = HighlightStyle(fill: 0x11111111);
  const s2 = HighlightStyle(textColor: 0xFF222222);

  RuleMatch m(int start, int end, [HighlightStyle style = s1, int id = 1]) =>
      RuleMatch(
        start: start,
        end: end,
        ruleId: id,
        style: style,
        applyToTitle: false,
        applyToBody: true,
      );

  group('rangesForLine', () {
    test('命中完全落在行内', () {
      final r = rangesForLine([m(2, 5)], 0, 10);
      expect(r.length, 1);
      expect(r.single.start, 2);
      expect(r.single.end, 5);
    });

    test('命中部分超出行的左边界会被裁剪', () {
      // 行覆盖 [10,20)，命中 [5,15)
      final r = rangesForLine([m(5, 15)], 10, 10);
      expect(r.single.start, 0);
      expect(r.single.end, 5);
    });

    test('命中部分超出行的右边界会被裁剪', () {
      // 行覆盖 [10,20)，命中 [15,30)
      final r = rangesForLine([m(15, 30)], 10, 10);
      expect(r.single.start, 5);
      expect(r.single.end, 10);
    });

    test('命中完全在行之前则不产生区间', () {
      expect(rangesForLine([m(0, 5)], 10, 10), isEmpty);
    });

    test('命中完全在行之后则不产生区间', () {
      expect(rangesForLine([m(30, 40)], 10, 10), isEmpty);
    });

    test('相邻但不重叠（end == 行起点）不算命中', () {
      expect(rangesForLine([m(5, 10)], 10, 10), isEmpty);
    });

    test('跨行的命中会切成多段', () {
      // 命中 [3,17)，两行各覆盖 [0,10) 与 [10,20)
      final first = rangesForLine([m(3, 17)], 0, 10);
      final second = rangesForLine([m(3, 17)], 10, 10);
      expect(first.single.start, 3);
      expect(first.single.end, 10);
      expect(second.single.start, 0);
      expect(second.single.end, 7);
    });

    test('空行不产生区间', () {
      expect(rangesForLine([m(0, 5)], 0, 0), isEmpty);
    });

    test('无命中不产生区间', () {
      expect(rangesForLine([], 0, 10), isEmpty);
    });

    test('零宽命中被忽略', () {
      expect(rangesForLine([m(5, 5)], 0, 10), isEmpty);
    });

    test('ruleId 与 style 透传', () {
      final r = rangesForLine([m(1, 2, s2, 42)], 0, 10);
      expect(r.single.ruleId, 42);
      expect(r.single.style, s2);
    });
  });

  group('mergeRangeStyles', () {
    test('空列表返回默认样式', () {
      expect(mergeRangeStyles([]), const HighlightStyle());
    });

    test('多个区间样式叠加', () {
      final merged = mergeRangeStyles([
        const LineHighlightRange(start: 0, end: 1, style: s1),
        const LineHighlightRange(start: 1, end: 2, style: s2),
      ]);
      // 背景色来自 s1，文字色来自 s2（各自「已开启」的通道都被保留）
      expect(merged.fill, 0x11111111);
      expect(merged.textColor, 0xFF222222);
    });

    test('布尔位取或', () {
      final merged = mergeRangeStyles([
        const LineHighlightRange(
          start: 0,
          end: 1,
          style: HighlightStyle(bold: true),
        ),
        const LineHighlightRange(
          start: 1,
          end: 2,
          style: HighlightStyle(italic: true),
        ),
      ]);
      expect(merged.bold, isTrue);
      expect(merged.italic, isTrue);
    });
  });

  group('anyNeedsPerColumnDraw', () {
    test('仅背景填充不需要逐列绘制', () {
      expect(
        anyNeedsPerColumnDraw([
          const LineHighlightRange(start: 0, end: 1, style: s1),
        ]),
        isFalse,
      );
    });

    test('有文字色则需要逐列绘制', () {
      expect(
        anyNeedsPerColumnDraw([
          const LineHighlightRange(start: 0, end: 1, style: s2),
        ]),
        isTrue,
      );
    });

    test('空列表为 false', () {
      expect(anyNeedsPerColumnDraw([]), isFalse);
    });
  });
}
