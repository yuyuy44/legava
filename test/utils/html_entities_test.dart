// HTML 实体解码回归测试
//
// 背景：`Packages.org.jsoup.parser.Parser.unescapeEntities` 原先只认 7 个命名
// 实体（&nbsp; &amp; &lt; &gt; &quot; &#39; &apos;），不认数字实体。
// 番茄系漫画源把章节 JSON 转义后返回，若引号是 `&#34;` 形式，解不出来就会让
// 书源里的 `JSON.parse` 抛 `SyntaxError: expecting property name`，正文为空。
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/html_entities.dart';

void main() {
  test('命名实体保持原行为', () {
    expect(unescapeHtmlEntities('a&amp;b'), 'a&b');
    expect(unescapeHtmlEntities('&quot;x&quot;'), '"x"');
    expect(unescapeHtmlEntities('&lt;p&gt;'), '<p>');
    expect(unescapeHtmlEntities('&apos;'), "'");
  });

  test('十进制数字实体', () {
    expect(unescapeHtmlEntities('&#34;x&#34;'), '"x"');
    expect(unescapeHtmlEntities('&#39;'), "'");
    expect(unescapeHtmlEntities('&#20013;'), '中');
  });

  test('十六进制数字实体', () {
    expect(unescapeHtmlEntities('&#x22;x&#x22;'), '"x"');
    expect(unescapeHtmlEntities('&#X27;'), "'");
  });

  test('补零的十六进制实体', () {
    expect(unescapeHtmlEntities('&#x0022;'), '"');
  });

  test('BMP 外码点按代理对输出', () {
    expect(unescapeHtmlEntities('&#128512;'), '\u{1F600}');
  });

  test('未识别实体原样保留', () {
    expect(unescapeHtmlEntities('&nosuchentity;'), '&nosuchentity;');
    expect(unescapeHtmlEntities('a & b'), 'a & b');
  });

  test('数字实体转义的 JSON 解转义后能解析', () {
    const escaped = '{&#34;materials&#34;:{},&#34;skeleton&#34;:{&#34;data&#34;:[]}}';
    final decoded = unescapeHtmlEntities(escaped);
    final parsed = jsonDecode(decoded);
    expect(parsed, isA<Map>());
    expect((parsed as Map)['skeleton'], isA<Map>());
  });

  test('单遍扫描：&amp;quot; 只解一层（与 Jsoup 一致）', () {
    expect(unescapeHtmlEntities('&amp;quot;'), '&quot;');
  });
}
