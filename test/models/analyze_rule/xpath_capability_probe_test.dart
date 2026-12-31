// xml 7.0.1 将 XPath API 标为 @experimental，本文件专门固化其行为边界。
// ignore_for_file: experimental_member_use
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

/// 探针：确认 xml 包 XPath 扩展的实际能力边界
///
/// 动机：xpath() 内部有 `.whereType<XmlNode>()`，会丢弃非节点结果。
/// 需要确切知道哪些常用表达式会失效，以判断书源规则受影响的范围。
void main() {
  const source = '''
  <root>
    <book id="b1"><title>第一本</title></book>
    <book id="b2"><title>第二本</title></book>
  </root>
  ''';
  final doc = XmlDocument.parse(source);

  group('XPath 能力边界', () {
    test('节点选择 —— 应正常', () {
      expect(doc.xpath('//book').length, 2);
      expect(doc.xpath('//title').length, 2);
    });

    test('text() 取文本节点 —— 应正常（XmlText 是 XmlNode）', () {
      final r = doc.xpath('//title/text()');
      expect(r.length, 2);
      // XmlText extends XmlData，文本内容在其 value 字段。
      // 注意：不要用 innerText（它取的是"后代文本"，对文本节点返回空串）。
      expect((r.first as XmlText).value, '第一本');
    });

    test('@属性取值 —— 应正常（XmlAttribute 是 XmlNode）', () {
      final r = doc.xpath('//book/@id');
      expect(r.length, 2);
      expect(r.first.value, 'b1');
    });

    test('string() 命中多个节点 —— 抛 XPathEvaluationException', () {
      // 本用例是"能力探针"，用途就是在升级 xml 包时捕获行为变化。
      //
      // xml 7.0.1 实测已按严格 XPath 3.1 语义抛 XPathEvaluationException
      // （Argument to fn:string must contain at most one item）。
      //
      // 对上层无影响：AnalyzeByXPath._evaluate 捕获所有求值异常，
      // getString() 回退到节点逻辑或返回 null，不会把整段 XML 当文本返回。
      expect(
        () => doc.xpath('string(//title)'),
        throwsA(isA<XPathEvaluationException>()),
      );
    });

    test('string() 命中单个节点 —— 标量被 whereType<XmlNode> 丢弃', () {
      // 单节点时 string() 能求值，但结果是 String 而非 XmlNode → 被过滤成空
      final r = doc.xpath('string(//book[1]/title)');
      expect(r, isEmpty, reason: '标量为 String，非 XmlNode，被过滤');
    });

    test('count() 返回标量 —— 静默返回空', () {
      final r = doc.xpath('count(//book)');
      expect(r, isEmpty, reason: 'count() 返回数字，非 XmlNode，被过滤');
    });

    test('xpathEvaluate() 可绕过限制拿到标量值', () {
      // 绕过 whereType<XmlNode>，直接取 XPathSequence
      final seq = doc.xpathEvaluate('string(//book[1]/title)');
      expect(seq.toString(), contains('第一本'));

      final cnt = doc.xpathEvaluate('count(//book)');
      expect(cnt.toString(), contains('2'));
    });
  });
}
