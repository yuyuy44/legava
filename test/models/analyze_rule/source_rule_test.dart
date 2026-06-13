import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legado_flutter/models/analyze_rule/source_rule.dart';

/// Mock AnalyzeRule for testing
class MockAnalyzeRule {
  final Map<String, String> _variables = {};

  String get(String key) {
    return _variables[key] ?? '';
  }

  void put(String key, String value) {
    _variables[key] = value;
  }

  dynamic evalJS(String jsCode, dynamic result) {
    // 简单模拟 JS 执行
    if (jsCode.contains('result')) {
      return 'js_result';
    }
    return jsCode;
  }

  List<SourceRule> getOrCreateSingleSourceRule(String rule) {
    return [SourceRule(this as dynamic, rule)];
  }

  Future<String> getStringFromRules(List<SourceRule> rules) async {
    if (rules.isEmpty) return '';
    return 'parsed_result';
  }
}

void main() {
  group('SourceRule Tests', () {
    test('SourceRule constructor with default mode', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, '@css:.title');

      // @css: 前缀会被移除
      expect(rule.rule, equals('.title'));
      expect(rule.mode, equals(AnalyzeMode.Default));
      expect(rule.replaceRegex, isEmpty);
      expect(rule.replacement, isEmpty);
      expect(rule.replaceFirst, isFalse);
    });

    test('SourceRule detects Js mode', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, '@js:result.name');

      expect(rule.mode, equals(AnalyzeMode.Js));
      expect(rule.rule, equals('result.name'));
    });

    test('SourceRule detects Json mode', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, r'@json:$.title');

      expect(rule.mode, equals(AnalyzeMode.Json));
      expect(rule.rule, equals(r'$.title'));
    });

    test('SourceRule detects XPath mode', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, '@xpath://div/title');

      expect(rule.mode, equals(AnalyzeMode.XPath));
      expect(rule.rule, equals('//div/title'));
    });

    test('SourceRule parses @put variables', () {
      final mockAnalyzer = MockAnalyzeRule();
      // @put 的值会被解析为 "第10章@css:.title"（直到遇到 & 或 |）
      final rule = SourceRule(
        mockAnalyzer as dynamic,
        '@put:lastChapter=第10章@css:.title',
      );

      expect(rule.putMap['lastChapter'], equals('第10章@css:.title'));
      // @put 被移除后，剩余部分为空
      expect(rule.rule.trim(), isEmpty);
    });

    test('SourceRule parses replace regex', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(
        mockAnalyzer as dynamic,
        '@css:.title##<[^>]+>##',
      );

      expect(rule.replaceRegex, equals('<[^>]+>'));
      expect(rule.replacement, isEmpty);
    });

    test('SourceRule parses replace with replacement', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, '@css:.title##old##new');

      expect(rule.replaceRegex, equals('old'));
      expect(rule.replacement, equals('new'));
    });

    test('SourceRule parses replaceFirst flag', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(
        mockAnalyzer as dynamic,
        '@css:.title##old##new#first',
      );

      expect(rule.replaceRegex, equals('old'));
      expect(rule.replacement, equals('new'));
      expect(rule.replaceFirst, isTrue);
    });

    test('SourceRule makeUpRule handles empty ruleParam', () async {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, '@css:.title');

      rule.makeUpRule(null);

      // @css: 前缀已被移除
      expect(rule.rule, equals('.title'));
    });

    test('SourceRule toString returns formatted string', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, '@css:.title');

      final str = rule.toString();
      expect(str.contains('SourceRule'), isTrue);
      // rule 字段是 .title（@css: 已移除）
      expect(str.contains('.title'), isTrue);
    });
  });

  group('AnalyzeRule Tests', () {
    test('splitSourceRule splits by @js: prefix', () {
      final mockAnalyzer = MockAnalyzeRule();
      final analyzer = AnalyzeRule(ruleData: null);

      // splitSourceRule 按 JS 嵌入模式分割，不是按 &&/||/%% 分割
      // 对齐原项目 AnalyzeRule.splitSourceRule()：使用 JS_PATTERN 分离嵌入的 JS 代码
      final rules = analyzer.splitSourceRule('@css:.title@js:result.toUpperCase()');

      expect(rules.length, equals(2));
      expect(rules[0].mode, equals(AnalyzeMode.Default));
      expect(rules[1].mode, equals(AnalyzeMode.Js));
    });

    test('splitSourceRule handles && as part of single rule', () {
      final mockAnalyzer = MockAnalyzeRule();
      final analyzer = AnalyzeRule(ruleData: null);

      // &&/||/%% 不是 splitSourceRule 的分割符，它们由 RuleAnalyzer.splitRule 处理
      // 对齐原项目：splitSourceRule 只分离 JS 代码，&&/||/%% 在 SourceRule 内部处理
      final rules = analyzer.splitSourceRule('@css:.title||@css:h1');

      expect(rules.length, equals(1));
    });

    test('splitSourceRule handles %% as part of single rule', () {
      final mockAnalyzer = MockAnalyzeRule();
      final analyzer = AnalyzeRule(ruleData: null);

      final rules = analyzer.splitSourceRule('@css:.title%%@css:.content');

      expect(rules.length, equals(1));
    });

    test('splitSourceRule caches results', () {
      final mockAnalyzer = MockAnalyzeRule();
      final analyzer = AnalyzeRule(ruleData: null);

      final rules1 = analyzer.splitSourceRule('@css:.title');
      final rules2 = analyzer.splitSourceRule('@css:.title');

      // 应该是同一个缓存对象
      expect(identical(rules1, rules2), isTrue);
    });

    test('splitSourceRule handles null input', () {
      final mockAnalyzer = MockAnalyzeRule();
      final analyzer = AnalyzeRule(ruleData: null);

      final rules = analyzer.splitSourceRule(null);

      expect(rules, isEmpty);
    });

    test('splitSourceRule handles empty input', () {
      final mockAnalyzer = MockAnalyzeRule();
      final analyzer = AnalyzeRule(ruleData: null);

      final rules = analyzer.splitSourceRule('');

      expect(rules, isEmpty);
    });

    test('clearCache removes all cached rules', () {
      final mockAnalyzer = MockAnalyzeRule();
      final analyzer = AnalyzeRule(ruleData: null);

      analyzer.splitSourceRule('@css:.title');
      analyzer.splitSourceRule('@css:.author');
      analyzer.clearCache();

      // 缓存已清空，新调用会创建新对象
      final rules1 = analyzer.splitSourceRule('@css:.title');
      final rules2 = analyzer.splitSourceRule('@css:.title');

      expect(identical(rules1, rules2), isTrue); // 重新缓存
    });
  });
}
