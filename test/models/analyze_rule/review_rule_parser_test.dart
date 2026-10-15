import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rule/review_rule.dart';
import 'package:legava/models/analyze_rule/review_rule_parser.dart';

/// 段评规则解析器纯函数单测（对应上游 ReviewRuleParser / ReviewRule 行为）
void main() {
  group('ReviewRuleParser.splitBadgeValue', () {
    test('null 与空值返回空列表', () {
      expect(ReviewRuleParser.splitBadgeValue(null), isEmpty);
      expect(ReviewRuleParser.splitBadgeValue(''), isEmpty);
      expect(ReviewRuleParser.splitBadgeValue('   '), isEmpty);
    });

    test('单个值原样返回', () {
      expect(ReviewRuleParser.splitBadgeValue('楼主'), ['楼主']);
    });

    test('换行分隔拆分并去空白', () {
      expect(ReviewRuleParser.splitBadgeValue('a\n b \nc'), ['a', 'b', 'c']);
    });

    test('竖线分隔拆分', () {
      expect(ReviewRuleParser.splitBadgeValue('a|b|c'), ['a', 'b', 'c']);
    });

    test('逗号分隔在非 URL 场景拆分', () {
      expect(ReviewRuleParser.splitBadgeValue('a, b ,c'), ['a', 'b', 'c']);
    });

    test('含 URL 的逗号不拆分（无 ,http 前缀）', () {
      expect(
        ReviewRuleParser.splitBadgeValue('https://a.com/x,y'),
        ['https://a.com/x,y'],
      );
    });

    test('含 URL 列表的逗号按 ,http 边界拆分', () {
      expect(
        ReviewRuleParser.splitBadgeValue('https://a.com,https://b.com'),
        ['https://a.com', 'https://b.com'],
      );
    });

    test('JSON 数组字符串逐项拆分', () {
      expect(
        ReviewRuleParser.splitBadgeValue('["a", "b", ""]'),
        ['a', 'b'],
      );
    });

    test('data: URL 不拆分', () {
      const svg = 'data:image/svg+xml;base64,AAA,BBB';
      expect(ReviewRuleParser.splitBadgeValue(svg), [svg]);
    });
  });

  group('ReviewRule.configuredSummaryUrl', () {
    ReviewRule buildRule({
      bool enabled = true,
      String? summaryUrl = 'https://a.com/summary',
      String? listRule = '@css:.item',
      String? indexRule = '@css:.index',
      String? countRule = '@css:.count',
    }) {
      return ReviewRule(
        enabled: enabled,
        reviewSummaryUrl: summaryUrl,
        summaryListRule: listRule,
        summaryParagraphIndexRule: indexRule,
        summaryCountRule: countRule,
      );
    }

    test('未启用返回 null', () {
      expect(buildRule(enabled: false).configuredSummaryUrl(), isNull);
    });

    test('缺少任一规则返回 null', () {
      expect(buildRule(listRule: null).configuredSummaryUrl(), isNull);
      expect(buildRule(indexRule: '  ').configuredSummaryUrl(), isNull);
      expect(buildRule(countRule: '').configuredSummaryUrl(), isNull);
    });

    test('URL 为空返回 null', () {
      expect(buildRule(summaryUrl: null).configuredSummaryUrl(), isNull);
      expect(buildRule(summaryUrl: ' ').configuredSummaryUrl(), isNull);
    });

    test('规则齐全返回统计 URL', () {
      expect(
        buildRule().configuredSummaryUrl(),
        'https://a.com/summary',
      );
    });
  });

  group('ReviewRule 相等性', () {
    test('全字段相同相等，任一不同不等', () {
      final a = ReviewRule(reviewUrl: 'u', contentRule: 'c', enabled: true);
      final b = ReviewRule(reviewUrl: 'u', contentRule: 'c', enabled: true);
      final c = ReviewRule(reviewUrl: 'u', contentRule: 'd', enabled: true);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });

    test('copyWith 覆盖指定字段保留其余', () {
      final base = ReviewRule(reviewUrl: 'u', avatarRule: 'a', enabled: false);
      final copied = base.copyWith(enabled: true);
      expect(copied.reviewUrl, 'u');
      expect(copied.avatarRule, 'a');
      expect(copied.enabled, true);
      // 原对象不变
      expect(base.enabled, false);
    });

    test('toJson/fromJson 往返', () {
      final rule = ReviewRule(
        reviewUrl: 'https://a.com',
        avatarRule: '@css:.avatar',
        contentRule: '@css:.content',
        enabled: true,
        reviewSummaryUrl: 'https://a.com/s',
        detailListRule: '@css:.d',
      );
      final restored = ReviewRule.fromJson(rule.toJson());
      expect(restored, rule);
    });
  });
}
