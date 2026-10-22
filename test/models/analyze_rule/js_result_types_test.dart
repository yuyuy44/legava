import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as html_parser;
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

import '../../helpers/test_setup.dart';

/// `evalJS` 的返回值类型（对齐上游 Rhino「返回 Any」）
///
/// QuickJS 的 evaluate 只给字符串：数组会变成 `a,b,c`、对象变成
/// `[object Object]`。若不还原，`@js: result.select('a')` 这类
/// 多值规则只会拿到一项（或一段无意义文本）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  html.Element elementContent() => html_parser.parse(
    '<div class="list"><a href="/1">一</a><a href="/2">二</a></div>',
  ).body!;

  group('同步 evalJS 返回值', () {
    late AnalyzeRule rule;

    setUp(() {
      // 上游 `@js:` 的 result 通常是 JSoup 解析后的 Element/Elements，
      // 而不是 HTML 字符串（字符串没有 select()）。
      rule = AnalyzeRule().setContent(elementContent());
    });

    test('返回数组时还原成 Dart List', () {
      final result = rule.evalJS("result.select('a')", result: elementContent());
      expect(result, isA<List<dynamic>>());
      final list = result as List<dynamic>;
      expect(list.length, 2);
      expect(list[0].toString(), contains('/1'));
      expect(list[1].toString(), contains('/2'));
    });

    test('返回单个元素时是 outerHtml 字符串', () {
      final result = rule.evalJS(
        "result.select('a').first()",
        result: elementContent(),
      );
      expect(result, isA<String>());
      expect(result.toString(), contains('href="/1"'));
    });

    test('返回标量时保持原样', () {
      expect(rule.evalJS('1 + 1').toString(), '2');
      expect(rule.evalJS('"abc"').toString(), 'abc');
      expect(rule.evalJS('null'), isNull);
    });

    test('Element 的 text/attr/html 返回正确标量', () {
      // 桥接函数按平铺参数取值；写成 `_resultText([_h])` 时
      // Dart 收到 [[html]]，text() 会返回 "[一二]" 这种脏值。
      expect(
        rule.evalJS("result.select('a').first().text()", result: elementContent()),
        '一',
      );
      expect(
        rule.evalJS(
          "result.select('a').first().attr('href')",
          result: elementContent(),
        ),
        '/1',
      );
      expect(
        rule.evalJS("result.select('a').first().html()", result: elementContent()),
        '一',
      );
      expect(
        rule.evalJS("result.select('a').text()", result: elementContent()),
        '一二',
      );
    });
  });

  group('getStringList 多值', () {
    late AnalyzeRule rule;

    setUp(() {
      rule = AnalyzeRule().setContent(elementContent());
    });

    test('JS 返回数组时逐项返回', () {
      expect(rule.getStringList("@js:['a','b','c']"), ['a', 'b', 'c']);
    });

    test('JS 返回元素集合时逐项返回 outerHtml', () {
      final list = rule.getStringList("@js:result.select('a')");
      expect(list, isNotNull);
      expect(list!.length, 2);
      expect(list[0], contains('/1'));
    });

    test('JS 返回标量时仍是单值', () {
      expect(rule.getStringList("@js:['only']"), ['only']);
      expect(rule.getString('@js:"x"'), 'x');
    });
  });

  group('异步 evalJSAsync 返回值', () {
    late AnalyzeRule rule;

    setUp(() {
      rule = AnalyzeRule().setContent(elementContent());
    });

    test('元素集合逐项转 outerHtml（不再序列化成 {}）', () async {
      final result = await rule.evalJSAsync(
        "result.select('a')",
        result: elementContent(),
      );
      expect(result, isA<List<dynamic>>());
      final list = result as List<dynamic>;
      expect(list.length, 2);
      expect(list[0].toString(), contains('/1'));
    });
  });
}
