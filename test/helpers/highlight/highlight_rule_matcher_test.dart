import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/highlight/highlight_rule_matcher.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';

void main() {
  const style = HighlightStyle(textColor: 0xFFFF0000);

  HighlightMatchRule literal(
    int id,
    String pattern, {
    bool applyToTitle = false,
    bool applyToBody = true,
  }) =>
      HighlightMatchRule(
        id: id,
        pattern: pattern,
        style: style,
        applyToTitle: applyToTitle,
        applyToBody: applyToBody,
      );

  HighlightMatchRule regex(
    int id,
    String pattern, {
    bool applyToTitle = false,
    bool applyToBody = true,
  }) =>
      HighlightMatchRule(
        id: id,
        pattern: pattern,
        isRegex: true,
        style: style,
        applyToTitle: applyToTitle,
        applyToBody: applyToBody,
      );

  group('字面量匹配', () {
    test('命中全部出现位置', () {
      final r = HighlightRuleMatcher.match('ab-ab-ab', [literal(1, 'ab')]);
      expect(r.map((e) => [e.start, e.end]).toList(), [
        [0, 2],
        [3, 5],
        [6, 8],
      ]);
    });

    test('无命中返回空', () {
      expect(HighlightRuleMatcher.match('abc', [literal(1, 'zz')]), isEmpty);
    });

    test('ruleId 与 style 透传', () {
      final r = HighlightRuleMatcher.match('ab', [literal(7, 'ab')]);
      expect(r.single.ruleId, 7);
      expect(r.single.style, style);
    });
  });

  group('正则匹配', () {
    test('按模式命中', () {
      final r = HighlightRuleMatcher.match('a1 b22 c333', [regex(1, r'\d+')]);
      expect(r.map((e) => [e.start, e.end]).toList(), [
        [1, 2],
        [4, 6],
        [8, 11],
      ]);
    });

    test('非法正则被跳过且 completed 仍为 true', () {
      final result = HighlightRuleMatcher.matchDetailed('abc', [regex(1, '(')]);
      expect(result.matches, isEmpty);
      expect(result.completed, isTrue);
    });

    test('零宽匹配不产生命中', () {
      // 上游会为每个位置产出空区间，这里按 end > start 过滤掉
      final r = HighlightRuleMatcher.match('abc', [regex(1, 'x*')]);
      expect(r, isEmpty);
    });
  });

  group('标题段 / 正文段切分', () {
    // "标题正文" 中前 2 字为标题段
    const text = 'abcd';

    test('只作用于正文：不命中标题段', () {
      final r = HighlightRuleMatcher.match(
        text,
        [literal(1, 'ab', applyToTitle: false, applyToBody: true)],
        titleLength: 2,
      );
      expect(r, isEmpty);
    });

    test('只作用于正文：命中正文段', () {
      final r = HighlightRuleMatcher.match(
        text,
        [literal(1, 'cd', applyToTitle: false, applyToBody: true)],
        titleLength: 2,
      );
      expect(r.single.start, 2);
    });

    test('只作用于标题：命中标题段', () {
      final r = HighlightRuleMatcher.match(
        text,
        [literal(1, 'ab', applyToTitle: true, applyToBody: false)],
        titleLength: 2,
      );
      expect(r.single.start, 0);
    });

    test('同时作用：整段匹配，跨段也能命中', () {
      final r = HighlightRuleMatcher.match(
        text,
        [literal(1, 'bc', applyToTitle: true, applyToBody: true)],
        titleLength: 2,
      );
      expect(r.single.start, 1);
    });

    test('titleLength 越界会被收敛', () {
      final r = HighlightRuleMatcher.match(
        'ab',
        [literal(1, 'ab', applyToTitle: true, applyToBody: false)],
        titleLength: 99,
      );
      expect(r.single.start, 0);
    });
  });

  group('上限与取消', () {
    test('达到上限时 completed 为 false', () {
      final result = HighlightRuleMatcher.matchDetailed(
        'aaaa',
        [literal(1, 'a')],
        maxMatches: 2,
      );
      expect(result.matches.length, 2);
      expect(result.completed, isFalse);
    });

    test('maxMatches 为 0 时直接跑完且无命中', () {
      final result = HighlightRuleMatcher.matchDetailed(
        'aaaa',
        [literal(1, 'a')],
        maxMatches: 0,
      );
      expect(result.matches, isEmpty);
      expect(result.completed, isTrue);
    });

    test('取消后 completed 为 false', () {
      final result = HighlightRuleMatcher.matchDetailed(
        'aaaa',
        [literal(1, 'a')],
        shouldContinue: () => false,
      );
      expect(result.completed, isFalse);
    });
  });

  group('边界输入', () {
    test('空文本返回空', () {
      expect(HighlightRuleMatcher.match('', [literal(1, 'a')]), isEmpty);
    });

    test('空规则列表返回空', () {
      final result = HighlightRuleMatcher.matchDetailed('abc', []);
      expect(result.matches, isEmpty);
      expect(result.completed, isTrue);
    });

    test('空 pattern 的规则被跳过（否则会死循环）', () {
      final result = HighlightRuleMatcher.matchDetailed(
        'abc',
        [literal(1, '')],
        maxMatches: 5,
      );
      expect(result.matches, isEmpty);
      expect(result.completed, isTrue);
    });

    test('两条规则都停用则跳过', () {
      final r = HighlightRuleMatcher.match(
        'abc',
        [literal(1, 'abc', applyToTitle: false, applyToBody: false)],
      );
      expect(r, isEmpty);
    });
  });

  group('多规则叠加', () {
    test('按规则顺序累积命中', () {
      final r = HighlightRuleMatcher.match('abc', [
        literal(1, 'a'),
        literal(2, 'c'),
      ]);
      expect(r.map((e) => e.ruleId).toList(), [1, 2]);
    });
  });
}
