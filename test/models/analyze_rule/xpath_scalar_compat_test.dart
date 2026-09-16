import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/models/analyze_rule/analyze_by_xpath.dart';

/// XPath 标量支持 + 兼容性回归
///
/// 背景：xml 包的 xpath() 内部有 whereType<XmlNode>()，会丢弃
/// string()/count() 等标量结果。改造后通过 xpathEvaluate() 取标量，
/// 但**必须保证节点类规则的行为完全不变**（与原项目兼容）。
void main() {
  const html = '''
  <html><body>
    <div class="book">
      <h1 class="title">书名一</h1>
      <span class="author">作者甲</span>
    </div>
    <div class="book">
      <h1 class="title">书名二</h1>
      <span class="author">作者乙</span>
    </div>
  </body></html>
  ''';
  late AnalyzeByXPath analyze;

  setUp(() {
    analyze = AnalyzeByXPath(html);
  });

  group('既有行为必须保持不变（兼容性）', () {
    test('节点取文本', () {
      expect(analyze.getString('//h1'), '书名一\n书名二');
    });

    test('class 属性定位', () {
      expect(analyze.getString('//h1[@class="title"]'), '书名一\n书名二');
    });

    test('取属性值 @attr', () {
      expect(analyze.getString('//h1/@class'), 'title\ntitle');
    });

    test('text() 取文本节点', () {
      expect(analyze.getStringList('//span/text()'), ['作者甲', '作者乙']);
    });

    test('带索引的选择', () {
      expect(analyze.getString('//div[1]/h1'), '书名一');
    });

    test('getElements 返回节点', () {
      final els = analyze.getElements('//h1');
      expect(els, isNotNull);
      expect(els!.length, 2);
    });

    test('无匹配返回 null', () {
      expect(analyze.getString('//nonexistent'), isNull);
    });

    test('|| 取第一个非空', () {
      expect(analyze.getString('//nope || //h1'), '书名一\n书名二');
    });
  });

  group('新增：标量函数（对齐原项目 Java XPath）', () {
    test('count() 返回数量', () {
      expect(analyze.getString('count(//h1)'), '2');
    });

    test('string() 单节点取文本', () {
      expect(analyze.getString('string(//div[1]/h1)'), '书名一');
    });

    test('concat() 拼接', () {
      final r = analyze.getString('concat(//div[1]/h1, //div[1]/span)');
      expect(r, '书名一作者甲');
    });

    test('getStringList 对标量返回单元素列表', () {
      expect(analyze.getStringList('count(//h1)'), ['2']);
    });
  });
}
