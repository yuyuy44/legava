import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_highlight.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';
import 'package:legava/helpers/highlight/highlight_rule_matcher.dart';
import 'package:legava/helpers/highlight/highlight_line_range.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';

void main() {
  BookHighlight hl(int time, String bookText) => BookHighlight(
        time: time,
        bookText: bookText,
      );

  /// 造一对「命中区间 + 标注实体」，下标一一对应
  (List<RuleMatch>, List<BookHighlight>) pair(
    List<(int start, int end, String text)> src,
  ) {
    final matches = <RuleMatch>[];
    final items = <BookHighlight>[];
    for (var i = 0; i < src.length; i++) {
      final e = src[i];
      items.add(hl(i + 1, e.$3));
      matches.add(
        RuleMatch(
          start: e.$1,
          end: e.$2,
          ruleId: -1,
          style: const HighlightStyle(),
          applyToTitle: false,
        ),
      );
    }
    return (matches, items);
  }

  group('手动标注的行内映射', () {
    test('映射到行内并保留标注身份', () {
      final p = pair([(3, 7, '甲')]);
      final r = manualRangesForLine(p.$1, p.$2, 0, 10);
      expect(r.length, 1);
      expect(r.single.start, 3);
      expect(r.single.end, 7);
      expect(r.single.highlight.bookText, '甲', reason: '必须能知道是哪一条');
    });

    test('跨行标注被切成多段，两段指向同一条', () {
      final p = pair([(3, 17, '乙')]);
      final first = manualRangesForLine(p.$1, p.$2, 0, 10);
      final second = manualRangesForLine(p.$1, p.$2, 10, 10);
      expect(first.single.start, 3);
      expect(first.single.end, 10);
      expect(second.single.start, 0);
      expect(second.single.end, 7);
      expect(first.single.highlight, same(second.single.highlight));
    });

    test('items 比 matches 短时不会越界', () {
      const matches = <RuleMatch>[
        RuleMatch(
          start: 0,
          end: 5,
          ruleId: -1,
          style: HighlightStyle(),
          applyToTitle: false,
        ),
        RuleMatch(
          start: 6,
          end: 9,
          ruleId: -1,
          style: HighlightStyle(),
          applyToTitle: false,
        ),
      ];
      final items = <BookHighlight>[hl(1, '只有一条')];
      final r = manualRangesForLine(matches, items, 0, 10);
      expect(r.length, 1, reason: '多余区间必须丢弃，不能取到不存在的标注');
    });
  });

  group('命中测试', () {
    test('命中的字符返回对应标注', () {
      final p = pair([(3, 7, '甲')]);
      final line = TextLine(
        text: '0123456789',
        manualHighlights: manualRangesForLine(p.$1, p.$2, 0, 10),
      );
      expect(line.manualHighlightAt(3)?.bookText, '甲');
      expect(line.manualHighlightAt(6)?.bookText, '甲');
    });

    test('区间外返回 null', () {
      final p = pair([(3, 7, '甲')]);
      final line = TextLine(
        text: '0123456789',
        manualHighlights: manualRangesForLine(p.$1, p.$2, 0, 10),
      );
      expect(line.manualHighlightAt(2), isNull);
      expect(line.manualHighlightAt(7), isNull, reason: '终点不含');
    });

    test('重叠时返回最后一条（与绘制顺序一致）', () {
      final p = pair([
        (2, 6, '先'),
        (4, 8, '后'),
      ]);
      final line = TextLine(
        text: '0123456789',
        manualHighlights: manualRangesForLine(p.$1, p.$2, 0, 10),
      );
      expect(line.manualHighlightAt(5)?.bookText, '后');
      expect(line.manualHighlightAt(3)?.bookText, '先');
    });
  });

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

  group('LineHighlightRange.ruleIdAtColumn（点中规则高亮的命中测试）', () {
    const ruleRange = LineHighlightRange(
      start: 3,
      end: 7,
      style: s1,
      ruleId: 42,
    );

    test('区间内返回规则 id', () {
      expect(LineHighlightRange.ruleIdAtColumn([ruleRange], 3), 42);
      expect(LineHighlightRange.ruleIdAtColumn([ruleRange], 6), 42);
    });

    test('区间外返回 null', () {
      expect(LineHighlightRange.ruleIdAtColumn([ruleRange], 2), isNull);
      expect(LineHighlightRange.ruleIdAtColumn([ruleRange], 7), isNull,
          reason: '终点不含');
    });

    test('手动标注（ruleId 为 null）不当作规则', () {
      const manual = LineHighlightRange(start: 0, end: 5, style: s1);
      expect(
        LineHighlightRange.ruleIdAtColumn([manual], 2),
        isNull,
        reason: '手动标注应走标注编辑，而不是规则操作',
      );
    });

    test('负 ruleId（手动标注的固定值）不当作规则', () {
      const manual = LineHighlightRange(start: 0, end: 5, style: s1, ruleId: -1);
      expect(LineHighlightRange.ruleIdAtColumn([manual], 2), isNull);
    });

    test('多个区间重叠时取第一个带规则 id 的', () {
      expect(
        LineHighlightRange.ruleIdAtColumn(const [
          LineHighlightRange(start: 0, end: 10, style: s1),
          LineHighlightRange(start: 2, end: 4, style: s2, ruleId: 7),
        ], 3),
        7,
      );
    });

    test('空列表返回 null', () {
      expect(LineHighlightRange.ruleIdAtColumn(const [], 0), isNull);
    });
  });
}
