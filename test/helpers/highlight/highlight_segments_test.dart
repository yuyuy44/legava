import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/highlight/highlight_line_range.dart';
import 'package:legava/helpers/highlight/highlight_segments.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';

void main() {
  const fill = HighlightStyle(fill: 0x11111111);
  const red = HighlightStyle(textColor: 0xFF222222);

  LineHighlightRange r(int start, int end, [HighlightStyle style = fill]) =>
      LineHighlightRange(start: start, end: end, style: style);

  group('无高亮', () {
    test('返回单个空样式片段', () {
      final segs = buildSegments('abcdef', []);
      expect(segs.length, 1);
      expect(segs.single.text, 'abcdef');
      expect(segs.single.isPlain, isTrue);
    });

    test('空文本返回空', () {
      expect(buildSegments('', [r(0, 1)]), isEmpty);
    });
  });

  group('切分', () {
    test('中间一段高亮切成三段', () {
      final segs = buildSegments('abcdef', [r(2, 4)]);
      expect(segs.map((s) => s.text).toList(), ['ab', 'cd', 'ef']);
      expect(segs[1].style, fill);
      expect(segs[0].isPlain, isTrue);
      expect(segs[2].isPlain, isTrue);
    });

    test('片段首尾相接覆盖整行', () {
      final segs = buildSegments('abcdef', [r(2, 4), r(0, 1)]);
      var pos = 0;
      for (final s in segs) {
        expect(s.start, pos, reason: '片段必须无空隙无重叠');
        pos = s.end;
      }
      expect(pos, 6);
    });

    test('整行高亮只切一段', () {
      final segs = buildSegments('abc', [r(0, 3)]);
      expect(segs.length, 1);
      expect(segs.single.style, fill);
    });

    test('相邻区间之间不留空段', () {
      final segs = buildSegments('abcd', [r(0, 2), r(2, 4)]);
      expect(segs.map((s) => s.text).toList(), ['ab', 'cd']);
    });
  });

  group('样式合并', () {
    test('重叠区间的样式叠加', () {
      final segs = buildSegments('ab', [r(0, 2, fill), r(0, 2, red)]);
      expect(segs.length, 1);
      expect(segs.single.style.fill, 0x11111111);
      expect(segs.single.style.textColor, 0xFF222222);
    });

    test('重叠部分单独成段并合并', () {
      final segs = buildSegments('abcd', [r(0, 3, fill), r(1, 4, red)]);
      // 切点 0,1,3,4 → 'a' 只有 fill，'bc' 两者，'d' 只有 red
      expect(segs.map((s) => s.text).toList(), ['a', 'bc', 'd']);
      expect(segs[1].style.fill, 0x11111111);
      expect(segs[1].style.textColor, 0xFF222222);
      expect(segs[0].style.textColor, 0);
    });
  });

  group('越界裁剪', () {
    test('区间超出文本长度被裁剪', () {
      final segs = buildSegments('abc', [r(1, 99)]);
      expect(segs.map((s) => s.text).toList(), ['a', 'bc']);
      expect(segs.last.end, 3);
    });

    test('负起点被裁剪', () {
      final segs = buildSegments('abc', [r(-5, 2)]);
      expect(segs.map((s) => s.text).toList(), ['ab', 'c']);
    });

    test('完全在文本之外的区间不产生片段', () {
      final segs = buildSegments('abc', [r(10, 20)]);
      expect(segs.length, 1);
      expect(segs.single.isPlain, isTrue);
    });
  });
}
