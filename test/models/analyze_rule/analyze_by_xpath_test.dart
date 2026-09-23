import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

/// XPath 支持测试
///
/// 底层的 XPath 实现在比较子元素与数字时不会自动数值转换，
/// `//book[price>10]` 实测匹配不到任何节点。
/// 由 AnalyzeByXPath 自动补 number() 归一化后可用。
const _xml = '<store>'
    '<book category="fiction"><title>A</title><price>8.95</price></book>'
    '<book category="fiction"><title>B</title><price>12.99</price></book>'
    '<book category="reference"><title>C</title><price>8.99</price></book>'
    '</store>';

AnalyzeRule _rule() {
  final rule = AnalyzeRule();
  rule.setContent(_xml).setBaseUrl('');
  return rule;
}

Future<int> _count(String xp) async {
  final els = await _rule().getElementsAsync('@xpath:$xp');
  return els.length;
}

void main() {
  test('子元素数值比较', () async {
    expect(await _count('//book[price>10]'), 1);
  });

  test('属性过滤不受影响', () async {
    expect(await _count("//book[@category='fiction']"), 2);
  });

  test('last() 不受影响', () async {
    expect(await _count('//book[last()]'), 1);
  });

  test('position() 不受影响', () async {
    expect(await _count('//book[position()>1]'), 2);
  });

  test('普通路径与取属性', () async {
    expect(await _count('//book/title'), 3);
    expect(await _count('//book/@category'), 3);
  });
}
