import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/read/hanging_punctuation.dart';

/// 段首标点悬挂的规则层测试（对应上游 HangingPunctuationRule +
/// LineColumnLayout.hangingWidth + HangingLineWidth）
void main() {
  // 两个全角空格缩进（U+3000），与 paragraphIndent 的常见取值一致
  const indent = '　　';

  group('可悬挂字符', () {
    test('开口引号类可悬挂', () {
      for (final c in ['“', '‘', '「', '『', '﹁', '﹃', '"', "'"]) {
        expect(HangingPunctuation.isHangingChar(c), isTrue, reason: '$c');
      }
    });

    test('普通汉字、闭引号与书名号不悬挂', () {
      // 《（《 虽为前置标点，但上游 hangingChars 未纳入
      for (final c in ['你', '”', '》', '）', '']) {
        expect(HangingPunctuation.isHangingChar(c), isFalse, reason: '$c');
      }
    });
  });

  group('shouldHang', () {
    test('缩进后是开口引号时悬挂', () {
      expect(HangingPunctuation.shouldHang('　　“你好', indent), isTrue);
    });

    test('缩进后是普通汉字不悬挂', () {
      expect(HangingPunctuation.shouldHang('　　你好', indent), isFalse);
    });

    test('无缩进不悬挂', () {
      expect(HangingPunctuation.shouldHang('“你好', ''), isFalse);
    });

    test('文本不长于缩进不悬挂', () {
      expect(HangingPunctuation.shouldHang('　　', indent), isFalse);
    });

    test('不以缩进开头不悬挂', () {
      expect(HangingPunctuation.shouldHang('你好“', indent), isFalse);
    });

    test('右向段落不悬挂（悬挂会落在错误的一边）', () {
      expect(HangingPunctuation.shouldHang('　　“مرحبا', indent), isFalse);
    });
  });

  group('hangingWidth', () {
    test('标点窄于缩进时按标点宽度悬挂', () {
      final widths = [16.0, 16.0, 8.0, 16.0];
      expect(
        HangingPunctuation.hangingWidth(
          widths: widths,
          indentLength: 2,
          indentCharWidth: 16.0,
        ),
        8.0,
      );
    });

    test('标点宽于缩进时不悬挂', () {
      // 缩进总宽 8，段首字符 30，挂进去会顶到行首外
      final widths = [4.0, 4.0, 30.0];
      expect(
        HangingPunctuation.hangingWidth(
          widths: widths,
          indentLength: 2,
          indentCharWidth: 4.0,
        ),
        0.0,
      );
    });

    test('缩进宽度取自然测量与两端对齐排布的较小值', () {
      // 自然缩进 32，但两端对齐按 5 排布 → min = 10；段首 12 > 10 → 不挂
      final widths = [16.0, 16.0, 12.0];
      expect(
        HangingPunctuation.hangingWidth(
          widths: widths,
          indentLength: 2,
          indentCharWidth: 5.0,
        ),
        0.0,
      );
    });

    test('字符数不足时不悬挂', () {
      expect(
        HangingPunctuation.hangingWidth(
          widths: [16.0, 16.0],
          indentLength: 2,
          indentCharWidth: 16.0,
        ),
        0.0,
      );
    });

    test('无缩进时不悬挂', () {
      expect(
        HangingPunctuation.hangingWidth(
          widths: [8.0, 16.0],
          indentLength: 0,
          indentCharWidth: 16.0,
        ),
        0.0,
      );
    });
  });

  group('lineCapacity', () {
    test('仅首行多排一个悬挂宽度', () {
      expect(
        HangingPunctuation.lineCapacity(
          width: 300.0,
          firstLineExtra: 8.0,
          line: 0,
        ),
        308.0,
      );
      expect(
        HangingPunctuation.lineCapacity(
          width: 300.0,
          firstLineExtra: 8.0,
          line: 1,
        ),
        300.0,
      );
    });
  });

  group('isRightToLeft', () {
    test('阿拉伯文为右向', () {
      expect(HangingPunctuation.isRightToLeft('مرحبا', 0), isTrue);
    });

    test('希伯来文为右向', () {
      expect(HangingPunctuation.isRightToLeft('שלום', 0), isTrue);
    });

    test('汉字与拉丁为左向', () {
      expect(HangingPunctuation.isRightToLeft('你好abc', 0), isFalse);
    });

    test('中性字符跳过继续往后找', () {
      expect(HangingPunctuation.isRightToLeft('123 مرحبا', 0), isTrue);
      expect(HangingPunctuation.isRightToLeft('123 你好', 0), isFalse);
    });

    test('无强方向字符时视为左向', () {
      expect(HangingPunctuation.isRightToLeft('123 ,.', 0), isFalse);
    });
  });
}
