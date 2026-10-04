import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/highlight/highlight_rule_matcher.dart';
import 'package:legava/models/highlight/highlight_style.dart';

void main() {
  final style = const HighlightStyle(fill: 0xFFFFFF00);

  HighlightRuleSpec literal(String p, {int id = 1, bool title = false, bool body = true}) =>
      HighlightRuleSpec(
        id: id,
        pattern: p,
        style: style,
        applyToTitle: title,
        applyToBody: body,
      );

  group('字面量匹配', () {
    test('找出全部出现位置', () {
      final r = HighlightRuleMatcher.match('ab ab ab', [literal('ab')]);
      expect(r.map((m) => [m.start, m.end]).toList(), [
        [0, 2],
        [3, 5],
        [6, 8],
      ]);
    });

    test('无命中返回空且 completed', () {
      final r = HighlightRuleMatcher.matchDetailed('abc', [literal('zz')]);
      expect(r.matches, isEmpty);
      expect(r.completed, isTrue);
    });

    test('区分大小写', () {
      expect(HighlightRuleMatcher.match('Abc', [literal('abc')]), isEmpty);
    });

    test('空文本/空规则/空 pattern 均安全', () {
      expect(HighlightRuleMatcher.match('', [literal('a')]), isEmpty);
      expect(HighlightRuleMatcher.match('abc', []), isEmpty);
      expect(HighlightRuleMatcher.match('abc', [literal('')]), isEmpty);
    });
  });

  group('标题/正文分段', () {
    test('只作用于正文时跳过标题区', () {
      final r = HighlightRuleMatcher.match(
        'ab cd',
        [literal('ab', body: true)],
        titleLength: 2,
      );
      expect(r, isEmpty);
    });

    test('只作用于标题时跳过正文区', () {
      final r = HighlightRuleMatcher.match(
        'ab cd',
        [literal('cd', title: true, body: false)],
        titleLength: 2,
      );
      expect(r, isEmpty);
    });

    test('标题区内命中用绝对偏移', () {
      final r = HighlightRuleMatcher.match(
        'ab ab',
        [literal('ab', title: true, body: false)],
        titleLength: 2,
      );
      expect(r.single.start, 0);
      expect(r.single.end, 2);
    });

    test('正文区命中用绝对偏移', () {
      final r = HighlightRuleMatcher.match(
        'ab ab',
        [literal('ab')],
        titleLength: 2,
      );
      expect(r.single.start, 3);
    });

    test('标题与正文都作用时覆盖全文', () {
      final r = HighlightRuleMatcher.match(
        'ab ab',
        [literal('ab', title: true, body: true)],
        titleLength: 2,
      );
      expect(r.length, 2);
    });

    test('两者都关闭则跳过该规则', () {
      final r = HighlightRuleMatcher.match(
        'ab',
        [literal('ab', title: false, body: false)],
      );
      expect(r, isEmpty);
    });

    test('titleLength 超出文本长度时被夹紧', () {
      final r = HighlightRuleMatcher.match('ab', [literal('ab')], titleLength: 99);
      expect(r, isEmpty); // 整段都被当成标题，正文规则不生效
    });
  });

  group('正则匹配', () {
    test('按正则命中', () {
      final r = HighlightRuleMatcher.match(
        'a1 b22 c333',
        [HighlightRuleSpec(id: 2, pattern: r'\d+', isRegex: true, style: style)],
      );
      expect(r.map((m) => m.end - m.start).toList(), [1, 2, 3]);
    });

    test('跳过零宽匹配', () {
      final r = HighlightRuleMatcher.match(
        'ab',
        [HighlightRuleSpec(id: 3, pattern: r'x*', isRegex: true, style: style)],
      );
      expect(r, isEmpty);
    });

    test('非法正则被跳过且不算中止', () {
      final res = HighlightRuleMatcher.matchDetailed(
        'ab',
        [HighlightRuleSpec(id: 4, pattern: '[', isRegex: true, style: style)],
      );
      expect(res.matches, isEmpty);
      expect(res.completed, isTrue);
    });
  });

  group('中止与上限', () {
    test('命中达上限时 completed 为 false', () {
      final res = HighlightRuleMatcher.matchDetailed(
        'aa aa aa',
        [literal('aa')],
        maxMatches: 2,
      );
      expect(res.matches.length, 2);
      expect(res.completed, isFalse);
    });

    test('shouldContinue 返回 false 时中止', () {
      var calls = 0;
      final res = HighlightRuleMatcher.matchDetailed(
        'abcd',
        [literal('a'), literal('b')],
        shouldContinue: () {
          calls++;
          return calls < 2;
        },
      );
      expect(res.completed, isFalse);
    });

    test('maxMatches 为 0 时直接返回空且 completed', () {
      final res = HighlightRuleMatcher.matchDetailed(
        'aa',
        [literal('aa')],
        maxMatches: 0,
      );
      expect(res.matches, isEmpty);
      expect(res.completed, isTrue);
    });
  });

  group('多规则', () {
    test('按规则顺序累积命中并保留 ruleId', () {
      final r = HighlightRuleMatcher.match('ab cd', [
        literal('ab', id: 1),
        literal('cd', id: 2),
      ]);
      expect(r.map((m) => m.ruleId).toList(), [1, 2]);
      expect(r.first.start, 0);
      expect(r.last.start, 3);
    });
  });
}
