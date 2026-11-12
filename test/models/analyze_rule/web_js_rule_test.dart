import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/models/analyze_rule/source_rule.dart';
import 'package:legava/models/analyze_rule/web_js_rule.dart';

/// `@webjs:` 规则对齐上游 AppPattern.WebJS_PATTERN / Mode.WebJs
///
/// 参考：LegadoTeam/legado
/// - constant/AppPattern.kt:9-10  `@webjs:([\w\W]{5,})`
/// - model/analyzeRule/AnalyzeRule.kt:182-199, 618-628, 849-851
void main() {
  group('splitSourceRule 分流 @webjs:', () {
    List<SourceRule> split(String rule) => AnalyzeRule().splitSourceRule(rule);

    test('独立 @webjs: 规则被识别为 webJs 模式且不含前缀', () {
      final rules = split('@webjs:document.title');
      expect(rules.length, 1);
      expect(rules.single.mode, AnalyzeMode.webJs);
      expect(rules.single.rule, 'document.title');
    });

    test('大小写不敏感（对齐 WebJS_PATTERN 的 CASE_INSENSITIVE）', () {
      final rules = split('@WEBJS:document.title');
      expect(rules.single.mode, AnalyzeMode.webJs);
      expect(rules.single.rule, 'document.title');
    });

    test('少于 5 个字符不匹配（对齐 {5,}）', () {
      final rules = split('@webjs:abc');
      expect(rules.single.mode, isNot(AnalyzeMode.webJs));
    });

    test('CSS 前缀 + @webjs: 组合按顺序切分', () {
      final rules = split('div.item@webjs:JSON.stringify(result)');
      expect(rules.length, 2);
      expect(rules[0].mode, AnalyzeMode.defaultMode);
      expect(rules[0].rule, 'div.item');
      expect(rules[1].mode, AnalyzeMode.webJs);
      expect(rules[1].rule, 'JSON.stringify(result)');
    });

    test('@js: 与 @webjs: 不会互相误判', () {
      final js = split('@js:result.length');
      expect(js.single.mode, AnalyzeMode.js);
      expect(js.single.rule, 'result.length');
      final webJs = split('@webjs:result.length');
      expect(webJs.single.mode, AnalyzeMode.webJs);
    });

    test('多行 JS 整体保留（贪婪匹配到规则末尾）', () {
      const code = 'var a = 1;\nvar b = 2;\nJSON.stringify([a,b])';
      final rules = split('@webjs:$code');
      expect(rules.single.rule, code);
    });
  });

  group('buildWebJsScript 注入语义', () {
    test('window.result 恒为 JSON 文本字符串，Map 不会被注入成对象字面量', () {
      final script = buildWebJsScript(
        'JSON.parse(result).name',
        previousResult: {'name': '张三'},
      );
      expect(script, contains('g.result = "{\\"name\\":\\"张三\\"}"'));
      expect(script.contains('g.result = {"name"'), isFalse);
    });

    test('字符串结果同样是 JSON 文本', () {
      final script = buildWebJsScript('result', previousResult: 'abc');
      expect(script, contains('g.result = "\\"abc\\""'));
    });

    test('注入脚本以书源 JS 原样结尾，不包 eval', () {
      const js = 'return document.title;';
      final script = buildWebJsScript(js, previousResult: null);
      expect(script.endsWith(js), isTrue);
      expect(script.contains('eval('), isFalse);
    });

    test('提供 cache/source/java 别名与同步 ajax', () {
      final script = buildWebJsScript(
        'java.ajax("https://x")',
        previousResult: const [1, 2],
        sourceJson: '{"bookSourceUrl":"https://s"}',
        tag: 'tag1',
      );
      expect(script, contains('var cache = '));
      expect(script, contains('var source = {"bookSourceUrl":"https://s"}'));
      expect(script, contains('var java = '));
      expect(script, contains('getTag: function () { return "tag1"; }'));
      expect(script, contains("x.open('GET', String(url), false)"));
      // java.get 只有一个定义（Kotlin 重载按参数个数分派）；
      // cache 对象里另有一个 get 属正常。
      final javaPart = script.substring(script.indexOf('var java = '));
      expect('get: function ('.allMatches(javaPart).length, 1);
      expect(javaPart, contains('arguments.length < 2'));
    });
  });

  group('parseWebJsResult 按上游 GSON 语义', () {
    test('getString 直接返回字符串', () {
      expect(
        parseWebJsResult('{"a":1}', kind: WebJsResultKind.string),
        '{"a":1}',
      );
    });

    test('getStringList 解析 JSON 数组，失败则回落到原串', () {
      expect(
        parseWebJsResult('["a","b"]', kind: WebJsResultKind.stringList),
        <String>['a', 'b'],
      );
      expect(
        parseWebJsResult('plain text', kind: WebJsResultKind.stringList),
        'plain text',
      );
    });

    test('getElement 解析对象，失败返回 null', () {
      expect(
        parseWebJsResult('{"a":1}', kind: WebJsResultKind.element),
        isA<Map>(),
      );
      expect(parseWebJsResult('oops', kind: WebJsResultKind.element), isNull);
    });

    test('getElements 解析对象数组，失败返回 null', () {
      final out = parseWebJsResult(
        jsonEncode([
          {'a': 1},
          {'a': 2},
        ]),
        kind: WebJsResultKind.elements,
      );
      expect(out, isA<List>());
      expect((out as List).length, 2);
      expect(parseWebJsResult('["a"]', kind: WebJsResultKind.elements), isEmpty);
      expect(parseWebJsResult('oops', kind: WebJsResultKind.elements), isNull);
    });
  });
}
