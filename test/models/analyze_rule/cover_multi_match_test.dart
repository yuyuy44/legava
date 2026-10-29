/// URL 类字段（封面）在「规则命中多个元素」时的取值
///
/// 现象（书源「⚡📂搜小说」sou78.com）：封面取到两行，第二行是站点占位图
/// `xs_use.png`，图片必然加载失败。
///
/// 上游语义分两档（`AnalyzeRule.getString(rule, isUrl)`）：
/// - `isUrl = false` → `AnalyzeByJSoup.getString`，多结果**拼接**
/// - `isUrl = true`  → `AnalyzeByJSoup.getString0`，**只取第一个**
///
/// 详情页封面规则常写成 `img@src` 这种不带作用域的选择器，页面上会命中多个
/// `<img>`（站点 logo、推荐位、占位图）。上游 `BookInfo.kt` 传的是
/// `getString(coverUrl, isUrl = true)`；本端此前漏了这个参数，于是拿到多行值。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

/// 最小复现页：logo 在前、封面在 `.book-img` 里、后面还有推荐位
const _html = '''
<html><body>
  <div id="header"><a id="logo"><img src="https://example.com/logo.png"></a></div>
  <div class="book-img"><img src="http://img.example.com/cover.jpg"></div>
  <div class="rec"><img src="http://img.example.com/rec1.jpg"></div>
</body></html>
''';

void main() {
  late AnalyzeRule rule;

  setUpAll(() {
    final source = BookSource()
      ..bookSourceUrl = 'https://www.example.com/'
      ..bookSourceName = '示例';
    rule = AnalyzeRule(source: source);
    rule.setContent(_html, baseUrl: 'https://www.example.com/book/1/');
  });

  test('isUrl: true 时只取第一个匹配（封面字段走这条）', () {
    final v = rule.getString('img@src', isUrl: true);
    expect(v.split('\n'), hasLength(1),
        reason: 'URL 字段多行就是废值，必须只取第一个');
  });

  test('isUrl: false 时保持拼接（上游 getString 语义）', () {
    final v = rule.getString('img@src');
    expect(v.split('\n'), hasLength(3),
        reason: '普通文本字段多结果拼接，这是上游 getString 的行为');
  });

  test('限定作用域的封面规则能取到真封面', () {
    final v = rule.getString('.book-img img@src', isUrl: true);
    expect(v, 'http://img.example.com/cover.jpg');
  });

  test('异步路径 isUrl: true 也只取第一个（详情页走这条）', () async {
    final v = await rule.getStringAsync('img@src', isUrl: true);
    expect(v.split('\n'), hasLength(1),
        reason: '详情页封面用的是 getStringAsync，必须同样只取第一个');
  });

  test('列表项路径（splitSourceRule + getStringFromRulesAsync）同样只取第一个', () async {
    // 复刻 book_list.dart 的调用形态：规则先切分，再按 isUrl 求值
    final rules = rule.splitSourceRule('img@src');
    final v = await rule.getStringFromRulesAsync(rules, isUrl: true);
    expect(v.split('\n'), hasLength(1),
        reason: '列表封面漏传 isUrl 时同样会拼成多行');
  });

  test('getStringList 始终返回全部（列表规则要用）', () {
    final list = rule.getStringList('img@src') ?? const <String>[];
    expect(list, hasLength(3));
  });
}
