import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' show parse;

import 'package:legava_flutter/utils/jsoup_extensions.dart';

void main() {
  dom.Element bodyOf(String html) => parse(html).body!;

  group('textArray', () {
    test('按块级元素（p）分行', () {
      final lines = bodyOf('<div><p>第一行</p><p>第二行</p></div>').textArray();
      expect(lines, ['第一行', '第二行']);
    });

    test('按 br 换行', () {
      final lines = bodyOf('<div>甲<br>乙</div>').textArray();
      expect(lines, ['甲', '乙']);
    });

    test('规范化连续空白为单个空格', () {
      final lines = bodyOf('<div><p>多  余   空白</p></div>').textArray();
      expect(lines.length, 1);
      expect(lines.first, '多 余 空白');
    });

    test('无文本内容时返回空列表', () {
      expect(bodyOf('<div></div>').textArray(), isEmpty);
    });

    test('忽略纯空白产生的空行', () {
      final lines = bodyOf('<div><p>A</p>   <p>B</p></div>').textArray();
      expect(lines, ['A', 'B']);
    });
  });

  group('findNS / findNSPrefix', () {
    test('findNSPrefix 能提取命名空间前缀', () {
      final doc = parse('<root xmlns:d="DAV:"><d:item>x</d:item></root>');
      final root = doc.querySelector('root') ?? doc.body!;
      expect(root.findNSPrefix('DAV:'), contains('d'));
    });

    test('findNSPrefix 对不存在的命名空间返回空集合', () {
      final doc = parse('<root xmlns:d="DAV:"></root>');
      final root = doc.querySelector('root') ?? doc.body!;
      expect(root.findNSPrefix('OTHER:'), isEmpty);
    });

    test('findNS 在命名空间为空时匹配无前缀标签', () {
      final doc = parse('<div><span>内容</span></div>');
      final div = doc.querySelector('div') ?? doc.body!;
      // namespace 为空集合 -> 匹配本地标签名
      expect(div.findNS('span', {}), isNotEmpty);
    });
  });
}
