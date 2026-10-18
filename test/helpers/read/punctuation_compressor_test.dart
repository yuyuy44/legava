import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/read/punctuation_compress_rule.dart';
import 'package:legava/helpers/read/punctuation_compressor.dart';

/// 标点挤压执行层测试（对应原项目 PunctuationCompressor）
///
/// 测量被抽象成注入的函数（Flutter 没有 getTextBounds），因此这里可以用**假
/// 测量器**精确校验挤压行为，不必依赖真实字体。
void main() {
  const em = 20.0;

  /// 假测量：全角标点字宽 = em，字形占一半。
  ///
  /// 注意 left/right 是**墨迹边界**，不是两侧空白：
  /// - 前置标点（`“（`）字形靠右 → 墨迹 [em/2, em]，左侧空白 em/2
  /// - 后置标点（`”。`）字形靠左 → 墨迹 [0, em/2]，右侧空白 em/2
  InkSpaces fakeMeasure(String char) {
    final isOpen =
        PunctuationCompressRule.charClass(char) ==
        PunctuationCompressRule.classOpen;
    return isOpen
        ? (width: em, left: em / 2, right: em)
        : (width: em, left: 0.0, right: em / 2);
  }

  PunctuationCompressor makeCompressor() =>
      PunctuationCompressor(fakeMeasure, em: em);

  // 两种标点可裁掉的量：空白是半宽 10，但受安全上限约束
  // （真实墨迹宽度无法取得，见 trimWidth 的注释）
  const trim = em * PunctuationCompressRule.maxTrimRatio;

  group('相邻标点挤压', () {
    test('后置接后置：前一个挤，后一个（行末）不挤', () {
      final compressor = makeCompressor();
      final widths = <double>[em, em]; // 。，
      compressor.beginParagraph('。，', widths, PunctuationCompressMode.adjacent);

      expect(widths[0], em - trim, reason: '。后面还有标点，挤压');
      expect(widths[1], em, reason: '，后面是段落末，不挤');
    });

    test('后置接前置：两个都挤，合计让出一个字宽', () {
      // 注意 ” 属于 closeChars（后置），前置是 “ —— 用 。“ 才是"后置接前置"
      final compressor = makeCompressor();
      final widths = <double>[em, em]; // 。“
      compressor.beginParagraph('。“', widths, PunctuationCompressMode.adjacent);

      expect(widths[0], em - trim, reason: '。后接前置标点，挤压');
      expect(widths[1], em - trim, reason: '“前接后置标点，也挤压');
    });

    test('普通字不参与挤压', () {
      final compressor = makeCompressor();
      final widths = <double>[em, em, em];
      compressor.beginParagraph(
        '我。你',
        widths,
        PunctuationCompressMode.adjacent,
      );

      expect(widths[0], em, reason: '非标点不动');
      expect(widths[2], em);
    });

    test('模式为 none 时完全不挤', () {
      final compressor = makeCompressor();
      final widths = <double>[em, em];
      compressor.beginParagraph('。”', widths, PunctuationCompressMode.none);

      expect(widths, [em, em]);
    });

    test('all 模式：不看位置，末尾标点也挤', () {
      final compressor = makeCompressor();
      final widths = <double>[em, em];
      compressor.beginParagraph('。，', widths, PunctuationCompressMode.all);

      expect(widths[0], em - trim);
      expect(widths[1], em - trim, reason: 'all 模式下末尾标点同样挤压');
    });
  });

  group('行尾挤压', () {
    test('压该行最后一个后置标点', () {
      final compressor = makeCompressor();
      // 段落内不挤（用 lineEnd 模式：只压行尾）
      final widths = <double>[em, em];
      compressor.beginParagraph('。，', widths, PunctuationCompressMode.lineEnd);
      expect(widths, [em, em], reason: 'lineEnd 不做段落级挤压');

      // 断行后：该行最后一个字是后置标点
      final lineWidths = <double>[em, em];
      final changed = compressor.compressLineEnd(['。', '，'], lineWidths, 0);
      expect(changed, isTrue);
      expect(lineWidths[1], em - trim, reason: '行尾的，被挤压');
      expect(lineWidths[0], em, reason: '行尾之外的不动');
    });

    test('行尾是普通字时不挤', () {
      final compressor = makeCompressor();
      final widths = <double>[em];
      compressor.beginParagraph('我', widths, PunctuationCompressMode.lineEnd);

      final lineWidths = <double>[em];
      expect(compressor.compressLineEnd(['我'], lineWidths, 0), isFalse);
      expect(lineWidths[0], em);
    });

    test('跳过行尾空格往前找最后一个可见字', () {
      final compressor = makeCompressor();
      final widths = <double>[em, em];
      compressor.beginParagraph('。 ', widths, PunctuationCompressMode.lineEnd);

      final lineWidths = <double>[em, em];
      final changed = compressor.compressLineEnd(['。', ' '], lineWidths, 0);
      expect(changed, isTrue);
      expect(lineWidths[0], em - trim, reason: '空格不参与，挤的是它前面的。');
    });
  });

  group('不重复挤压与排除位', () {
    test('同一个字不会压两次', () {
      final compressor = makeCompressor();
      final widths = <double>[em];
      compressor.beginParagraph('。', widths, PunctuationCompressMode.all);
      expect(widths[0], em - trim);

      // 再走一次行尾挤压：已压过就不再压
      final lineWidths = <double>[widths[0]];
      expect(compressor.compressLineEnd(['。'], lineWidths, 0), isFalse);
    });

    test('excludedPositions 标记的位置跳过', () {
      final compressor = makeCompressor();
      final widths = <double>[em];
      compressor.beginParagraph(
        '。',
        widths,
        PunctuationCompressMode.all,
        excludedPositions: <bool>[true],
      );
      expect(widths[0], em, reason: '被排除的位置不参与挤压');
    });
  });

  group('绘制偏移', () {
    test('整行没挤压时返回 null', () {
      final compressor = makeCompressor();
      final widths = <double>[em];
      compressor.beginParagraph('我', widths, PunctuationCompressMode.all);

      expect(compressor.lineDrawOffsets(['我'], 0), isNull);
    });

    test('被挤压的字按裁剪方向给出偏移', () {
      final compressor = makeCompressor();
      final widths = <double>[em, em];
      compressor.beginParagraph('。“', widths, PunctuationCompressMode.all);

      final offsets = compressor.lineDrawOffsets(['。', '“'], 0);
      expect(offsets, isNotNull);
      // 。是后置标点：右侧空白大 → 裁右侧，字形在左，无需内移
      expect(offsets![0], 0);
      // “是前置标点：左侧空白大 → 裁左侧，字形左移整个裁剪量
      expect(offsets[1], -trim);
    });
  });
}
