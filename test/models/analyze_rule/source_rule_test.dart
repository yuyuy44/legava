import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/models/analyze_rule/source_rule.dart';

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

      // 对齐原项目: ruleStr.startsWith("@CSS:", true) -> { mode = Mode.Default; ruleStr }
      // @CSS: 前缀保留不去除，仅设置模式为 Default
      expect(rule.rule, equals('@css:.title'));
      expect(rule.mode, equals(AnalyzeMode.defaultMode));
      expect(rule.replaceRegex, isEmpty);
      expect(rule.replacement, isEmpty);
      expect(rule.replaceFirst, isFalse);
    });

    test('SourceRule detects Js mode', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, '@js:result.name');

      expect(rule.mode, equals(AnalyzeMode.js));
      expect(rule.rule, equals('result.name'));
    });

    test('SourceRule detects Json mode', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, r'@json:$.title');

      expect(rule.mode, equals(AnalyzeMode.json));
      expect(rule.rule, equals(r'$.title'));
    });

    test('SourceRule detects XPath mode', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, '@xpath://div/title');

      expect(rule.mode, equals(AnalyzeMode.xpath));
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

      // 对齐原项目: @CSS: 前缀保留不去除
      expect(rule.rule, equals('@css:.title'));
    });

    // ==================== makeUpRule 的 $N 分支 ====================
    //
    // 对齐原项目 SourceRule.makeUpRule（旧版 AnalyzeRule.kt:666-675、
    // LegadoTeam 版 L783-792，两份完全一致）。原项目只认 List，
    // 四种边界行为各不相同，早期 legava 多了一个 String 的 split('##') 分支。

    test(r'$N 命中 List 的有效下标 -> 插入该分组', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, r'a$1b');

      rule.makeUpRule(<String>['x', 'y', 'z']);

      expect(rule.rule, equals('ayb'));
    });

    test(r'$N 遇到 String 结果 -> 插回字面量（原项目不按 ## 分割）', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, r'a$1b');

      // 若误保留 `result is String -> split('##')` 分支，会得到 'ayb'
      rule.makeUpRule('x##y##z');

      expect(rule.rule, equals(r'a$1b'));
    });

    test(r'$N 下标越界 -> 什么都不插', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, r'a$1b');

      rule.makeUpRule(<String>['x']);

      expect(rule.rule, equals('ab'));
    });

    test(r'$N 下标有效但元素为 null -> 插回字面量', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, r'a$1b');

      rule.makeUpRule(<String?>['x', null]);

      expect(rule.rule, equals(r'a$1b'));
    });

    test('SourceRule toString returns formatted string', () {
      final mockAnalyzer = MockAnalyzeRule();
      final rule = SourceRule(mockAnalyzer as dynamic, '@css:.title');

      final str = rule.toString();
      expect(str.contains('SourceRule'), isTrue);
      // rule 字段保留 @css: 前缀（对齐原项目）
      expect(str.contains('.title'), isTrue);
    });
  });

  group('AnalyzeRule Tests', () {
    test('splitSourceRule splits by @js: prefix', () {
      final analyzer = AnalyzeRule();

      // splitSourceRule 按 JS 嵌入模式分割，不是按 &&/||/%% 分割
      // 对齐原项目 AnalyzeRule.splitSourceRule()：使用 JS_PATTERN 分离嵌入的 JS 代码
      final rules = analyzer.splitSourceRule('@css:.title@js:result.toUpperCase()');

      expect(rules.length, equals(2));
      expect(rules[0].mode, equals(AnalyzeMode.defaultMode));
      expect(rules[1].mode, equals(AnalyzeMode.js));
    });

    test('splitSourceRule handles && as part of single rule', () {
      final analyzer = AnalyzeRule();

      // &&/||/%% 不是 splitSourceRule 的分割符，它们由 RuleAnalyzer.splitRule 处理
      // 对齐原项目：splitSourceRule 只分离 JS 代码，&&/||/%% 在 SourceRule 内部处理
      final rules = analyzer.splitSourceRule('@css:.title||@css:h1');

      expect(rules.length, equals(1));
    });

    test('splitSourceRule handles %% as part of single rule', () {
      final analyzer = AnalyzeRule();

      final rules = analyzer.splitSourceRule('@css:.title%%@css:.content');

      expect(rules.length, equals(1));
    });

    test('splitSourceRule caches results', () {
      final analyzer = AnalyzeRule();

      final rules1 = analyzer.splitSourceRule('@css:.title');
      final rules2 = analyzer.splitSourceRule('@css:.title');

      // 应该是同一个缓存对象
      expect(identical(rules1, rules2), isTrue);
    });

    test('splitSourceRule handles null input', () {
      final analyzer = AnalyzeRule();

      final rules = analyzer.splitSourceRule(null);

      expect(rules, isEmpty);
    });

    test('splitSourceRule handles empty input', () {
      final analyzer = AnalyzeRule();

      final rules = analyzer.splitSourceRule('');

      expect(rules, isEmpty);
    });

    test('clearCache removes all cached rules', () {
      final analyzer = AnalyzeRule();

      analyzer.splitSourceRule('@css:.title');
      analyzer.splitSourceRule('@css:.author');
      analyzer.clearCache();

      // 缓存已清空，新调用会创建新对象
      final rules1 = analyzer.splitSourceRule('@css:.title');
      final rules2 = analyzer.splitSourceRule('@css:.title');

      expect(identical(rules1, rules2), isTrue); // 重新缓存
    });
  });

  group('替换规则 ##regex##replacement 的尾部 # 处理', () {
    // 上游按 '##' 切分：第 0 段选择器、第 1 段正则、第 2 段替换串，
    // 第 4 段存在即 replaceFirst。正则分支删掉中间段后若不清掉残留的 '#'，
    // 选择器会带上脏字符；随后再按 '##' 切分时还会把 replaceRegex 覆盖成 '#'，
    // 替换整个失效（表现为选择器匹配不到、URL 没被改写）。
    test('尾部 ### 不留残留，并置 replaceFirst', () {
      final r = SourceRule(
        null,
        r'.mubtn@a@href##/(\d+)##https://wap.example.com/info.php?aid=$1###',
      );
      expect(r.rule, '.mubtn@a@href');
      expect(r.replaceRegex, r'/(\d+)');
      expect(r.replacement, 'https://wap.example.com/info.php?aid=\$1');
      expect(r.replaceFirst, isTrue);
    });

    test('标准 ## 结尾同样置 replaceFirst', () {
      final r = SourceRule(null, r'a@href##x##y##');
      expect(r.rule, 'a@href');
      expect(r.replaceRegex, 'x');
      expect(r.replacement, 'y');
      expect(r.replaceFirst, isTrue);
    });

    test('无尾部 # 时不置 replaceFirst', () {
      final r = SourceRule(null, r'a@href##x##y');
      expect(r.rule, 'a@href');
      expect(r.replaceRegex, 'x');
      expect(r.replacement, 'y');
      expect(r.replaceFirst, isFalse);
    });

    test('#first 标记仍生效', () {
      final r = SourceRule(null, r'a@href##x##y#first');
      expect(r.replaceFirst, isTrue);
      expect(r.rule, 'a@href');
    });
  });
}
