import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/read/punctuation_compress_rule.dart';

/// 标点挤压规则测试（对应原项目 PunctuationCompressRule）
///
/// 上游把这个类设计成"只做字符判定与浮点运算、字形空白由调用方传入"，正是
/// 为了能直接校验。这里逐条对齐上游的判定式 —— 这类模式化逻辑最容易在移植
/// 时把 > 写成 >=、把 min 写成 max。
void main() {
  group('标点分类', () {
    test('前置标点判为 classOpen', () {
      // “ （ 《 「 等开引号/开括号
      for (final c in ['“', '‘', '（', '《', '「', '【']) {
        expect(PunctuationCompressRule.charClass(c),
            PunctuationCompressRule.classOpen,
            reason: '$c 应为前置标点');
      }
    });

    test('后置标点判为 classClose', () {
      // ” ） 》 」 以及句号逗号等
      for (final c in ['”', '）', '》', '」', '。', '，', '！', '？']) {
        expect(PunctuationCompressRule.charClass(c),
            PunctuationCompressRule.classClose,
            reason: '$c 应为后置标点');
      }
    });

    test('非标点判为 classNone', () {
      for (final c in ['我', 'a', '1', ' ']) {
        expect(PunctuationCompressRule.charClass(c),
            PunctuationCompressRule.classNone,
            reason: '$c 不是标点');
      }
      expect(PunctuationCompressRule.indexOf('我'), -1);
    });

    test('挤压表由前置段与后置段拼成，下标决定类别', () {
      expect(PunctuationCompressRule.size,
          PunctuationCompressRule.openChars.length +
              PunctuationCompressRule.closeChars.length);
      // 边界：最后一个前置 vs 第一个后置
      const lastOpen = PunctuationCompressRule.openChars.length - 1;
      expect(PunctuationCompressRule.classOf(lastOpen),
          PunctuationCompressRule.classOpen);
      expect(PunctuationCompressRule.classOf(lastOpen + 1),
          PunctuationCompressRule.classClose);
      expect(PunctuationCompressRule.classOf(-1),
          PunctuationCompressRule.classNone);
    });
  });

  group('簇判定', () {
    test('单码点簇返回标点下标', () {
      expect(PunctuationCompressRule.indexOfCluster('。'),
          PunctuationCompressRule.indexOf('。'));
    });

    test('多码点簇返回 -1（不能复用裸基字符的测量缓存）', () {
      expect(PunctuationCompressRule.indexOfCluster('。。'), -1);
      expect(PunctuationCompressRule.indexOfCluster(''), -1);
    });
  });

  group('相邻标点挤压判定', () {
    const none = PunctuationCompressRule.classNone;
    const open = PunctuationCompressRule.classOpen;
    const close = PunctuationCompressRule.classClose;

    test('后置标点：后面还有标点就挤', () {
      expect(PunctuationCompressRule.compressAdjacent(close, none, close),
          isTrue);
      expect(PunctuationCompressRule.compressAdjacent(close, none, open),
          isTrue);
      expect(PunctuationCompressRule.compressAdjacent(close, none, none),
          isFalse, reason: '后面不是标点则不挤');
    });

    test('前置标点：前接后置 或 后接前置 才挤', () {
      expect(PunctuationCompressRule.compressAdjacent(open, close, none),
          isTrue);
      expect(PunctuationCompressRule.compressAdjacent(open, none, open),
          isTrue);
      expect(PunctuationCompressRule.compressAdjacent(open, none, close),
          isFalse);
      expect(PunctuationCompressRule.compressAdjacent(open, none, none),
          isFalse);
    });

    test('非标点永不挤', () {
      expect(PunctuationCompressRule.compressAdjacent(none, close, close),
          isFalse);
    });
  });

  group('裁剪方向', () {
    const right = PunctuationCompressRule.trimRight;
    const left = PunctuationCompressRule.trimLeft;
    const both = PunctuationCompressRule.trimBoth;

    test('一侧空白明显多于另一侧时只裁那侧', () {
      expect(PunctuationCompressRule.trimSide(0, 10), right);
      expect(PunctuationCompressRule.trimSide(10, 0), left);
    });

    test('两侧相当时均分', () {
      expect(PunctuationCompressRule.trimSide(5, 5), both);
      expect(PunctuationCompressRule.trimSide(5, 9), both,
          reason: '9 < 5*2=10，未达"明显"阈值');
    });

    test('阈值是 2 倍，恰好 2 倍算明显', () {
      expect(PunctuationCompressRule.trimSide(5, 10), right);
      expect(PunctuationCompressRule.trimSide(10, 5), left);
    });
  });

  group('可裁宽度', () {
    test('本就窄于 0.9 字宽的标点不压（否则会挨上相邻的字）', () {
      expect(PunctuationCompressRule.trimWidth(15, 20, 5, 5), 0);
      expect(PunctuationCompressRule.trimWidth(17.9, 20, 5, 5), 0);
    });

    test('两侧均分时取 min(半宽, 2*较小空白)，再受安全上限约束', () {
      // space = 2*min(5,5) = 10，半宽 = 10 → 想压 10；
      // 但安全上限 = 20 * maxTrimRatio = 6 → 6
      expect(
        PunctuationCompressRule.trimWidth(20, 20, 5, 5),
        PunctuationCompressRule.maxTrimRatio * 20,
      );
    });

    test('只裁一侧时受该侧空白限制（空白小于上限）', () {
      // 偏右裁：space = 8 < 上限 10 → 8
      expect(PunctuationCompressRule.trimWidth(20, 20, 0, 8), 8);
      // 偏左裁：同理
      expect(PunctuationCompressRule.trimWidth(20, 20, 8, 0), 8);
      // 空白很小：min(2, 10) = 2
      expect(PunctuationCompressRule.trimWidth(20, 20, 0, 2), 2);
    });

    test('空白充足时压到半角（上限）', () {
      // 空白 15，想压 min(半宽 10, 15) = 10，未超上限 → 10
      expect(
        PunctuationCompressRule.trimWidth(20, 20, 0, 15),
        PunctuationCompressRule.maxTrimRatio * 20,
      );
    });

    test('压完列宽不小于墨迹宽度（墨迹不会被压到相邻的字）', () {
      // 墨迹 [6,14] 宽 8；两侧空白各 6，共可裁 12，但半宽上限 10 → 裁 10。
      // 列宽 20-10 = 10 ≥ 墨迹宽 8，墨迹仍完整落在列内。
      const inkWidth = 8.0;
      final trimmed = PunctuationCompressRule.trimWidth(20, 20, 6, 6);
      expect(20 - trimmed, greaterThanOrEqualTo(inkWidth));
    });

    test('空白为 0 时裁不掉', () {
      expect(PunctuationCompressRule.trimWidth(20, 20, 0, 0), 0);
    });
  });

  group('绘制偏移', () {
    const right = PunctuationCompressRule.trimRight;
    const left = PunctuationCompressRule.trimLeft;
    const both = PunctuationCompressRule.trimBoth;

    test('未裁剪时无偏移', () {
      expect(PunctuationCompressRule.drawOffset(both, 0), 0);
      expect(PunctuationCompressRule.drawOffset(both, -1), 0);
    });

    test('偏右裁：列起点不变，字形不动', () {
      expect(PunctuationCompressRule.drawOffset(right, 6), 0,
          reason: '裁的是右侧空白，字形在左，无需内移');
    });

    test('偏左裁：字形左移整个裁剪量', () {
      expect(PunctuationCompressRule.drawOffset(left, 6), -6);
    });

    test('两侧均裁：字形居中，左移半个裁剪量', () {
      expect(PunctuationCompressRule.drawOffset(both, 6), -3);
    });
  });

  group('挤压模式', () {
    test('fromKey 与兜底', () {
      expect(PunctuationCompressMode.fromKey('all'),
          PunctuationCompressMode.all);
      expect(PunctuationCompressMode.fromKey('adjacentLineEnd'),
          PunctuationCompressMode.adjacentLineEnd);
      expect(PunctuationCompressMode.fromKey(null),
          PunctuationCompressMode.none);
      expect(PunctuationCompressMode.fromKey('不存在'),
          PunctuationCompressMode.none);
    });

    test('各模式的能力位', () {
      expect(PunctuationCompressMode.none.enabled, isFalse);
      expect(PunctuationCompressMode.lineEnd.compressLineEnd, isTrue);
      expect(PunctuationCompressMode.lineEnd.compressAdjacent, isFalse);

      expect(PunctuationCompressMode.adjacent.compressAdjacent, isTrue);
      expect(PunctuationCompressMode.adjacent.compressLineEnd, isFalse);

      // 两者都开
      expect(PunctuationCompressMode.adjacentLineEnd.compressAdjacent, isTrue);
      expect(PunctuationCompressMode.adjacentLineEnd.compressLineEnd, isTrue);

      // all：不看位置，全部挤压
      expect(PunctuationCompressMode.all.compressAll, isTrue);
      expect(PunctuationCompressMode.adjacent.compressAll, isFalse);
    });
  });
}
