import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as html_parser;
import 'package:legava/helpers/jsoup_selector.dart';

/// Jsoup 扩展伪类
///
/// 底层 csslib 对 `:contains` / `:has` / `:eq` 等会抛 UnimplementedError，
/// 原实现 `catch → []` 会把「选择器不认识」变成「没有匹配」，
/// 规则静默失效。这组用例锁住补齐后的语义。
void main() {
  const src = '''
  <div class="list">
    <a href="/b/1" class="item">第一章 开端</a>
    <a href="/b/2" class="item">第二章 发展</a>
    <a href="/b/3" class="item special">第三章 结局</a>
    <span class="meta">作者：张三</span>
  </div>
  <div class="empty"></div>''';

  late html.Element body;
  setUpAll(() => body = html_parser.parse(src).body!);

  List<html.Element> sel(String css) => jsoupSelect(body, css);
  String texts(String css) => sel(css).map((e) => e.text).join('|');

  group('标准选择器不受影响', () {
    test('类 / 属性 / 逗号分组 / 子选择器', () {
      expect(sel('a.item'), hasLength(3));
      expect(sel('a[href^=/b/]'), hasLength(3)); // 未加引号的属性值
      expect(sel('a:not(.special)'), hasLength(2));
      expect(sel('a, span'), hasLength(4));
      expect(sel('.list > a'), hasLength(3));
    });
  });

  group(':contains / :matches', () {
    test(':contains 文本包含', () {
      expect(texts('a:contains(第二章)'), '第二章 发展');
      expect(sel('a:contains(不存在)'), isEmpty);
    });

    test(':matches 正则', () {
      expect(sel('a:matches(第.章)'), hasLength(3));
      expect(sel('a:matches(^第三章)'), hasLength(1));
    });

    test('空白差异不影响匹配', () {
      // package:html 的 .text 保留源码换行/缩进，Jsoup 会压成单空格；
      // 比较时必须归一，否则 `:contains(第一段 有)` 在双空格上匹配失败
      const spaced = '''
      <div><p>第一段  有  多空格</p><p>第二段</p></div>''';
      final spacedBody = html_parser.parse(spaced).body!;
      expect(
        jsoupSelect(spacedBody, 'p:contains(第一段 有 多空格)'),
        hasLength(1),
      );
      expect(jsoupSelect(spacedBody, 'p:contains(第二段)'), hasLength(1));
    });
  });

  group(':has', () {
    test('内部能选出指定元素', () {
      expect(sel('div:has(span.meta)'), hasLength(1));
      expect(sel('div:has(a)'), hasLength(1));
    });

    test('后接子选择器 / 后代选择器', () {
      expect(sel('div:has(span.meta) > a'), hasLength(3));
      expect(sel('div:has(span.meta) span'), hasLength(1));
    });
  });

  group(':eq / :lt / :gt / :first / :last', () {
    test('下标过滤（负数从末尾数）', () {
      expect(texts('a:eq(1)'), '第二章 发展');
      expect(texts('a:eq(-1)'), '第三章 结局');
      expect(sel('a:eq(9)'), isEmpty);
      expect(sel('a:lt(2)'), hasLength(2));
      expect(sel('a:gt(0)'), hasLength(2));
    });

    test('别名', () {
      expect(texts('a:first'), '第一章 开端');
      expect(texts('a:last'), '第三章 结局');
    });
  });

  group('组合', () {
    test('伪类链按出现顺序过滤', () {
      expect(texts('a:contains(第):eq(0)'), '第一章 开端');
    });

    test('复合选择器 + 伪类', () {
      expect(texts('a.item[href="/b/2"]:contains(发展)'), '第二章 发展');
    });
  });

  group('非法选择器', () {
    test('返回空集，但通过 onError 报告', () {
      var reported = '';
      final result = jsoupSelect(
        body,
        'a:no-such-pseudo(x)',
        onError: (selector, error) => reported = selector,
      );
      expect(result, isEmpty);
      // 关键：不能静默——「选择器写错」和「页面里没有」必须能区分
      expect(reported, isNotEmpty);
    });
  });
}
