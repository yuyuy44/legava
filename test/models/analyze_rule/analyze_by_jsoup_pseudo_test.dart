import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_by_jsoup.dart';

/// JSoup 专有伪选择器支持测试
///
/// 这些写法不是标准 CSS，底层选择器库遇到会抛 UnimplementedError。
/// 由 AnalyzeByJSoup 剥离后自行处理，否则书源/订阅源规则会静默取不到内容。
const _html = '<html><body>'
    '<div id="main" class="box"><p class="t">Hello World</p><p class="t">Second</p></div>'
    '<ul><li>Item 1</li><li>Item 2</li><li>Item 3</li></ul>'
    '</body></html>';

void main() {
  test('contains / containsOwn', () {
    final j = AnalyzeByJSoup(_html);
    expect(j.getElements(r'p:contains(Hello)')?.length, 1);
    expect(j.getElements(r'p:containsOwn(Hello)')?.length, 1);
  });

  test('has', () {
    final j = AnalyzeByJSoup(_html);
    expect(j.getElements(r'div:has(p)')?.length, 1);
    expect(j.getElements(r'ul:has(p)')?.length, 0);
  });

  test('eq / gt / lt', () {
    final j = AnalyzeByJSoup(_html);
    expect(j.getElements(r'li:eq(1)')?.length, 1);
    expect(j.getElements(r'li:gt(1)')?.length, 1);
    expect(j.getElements(r'li:lt(1)')?.length, 1);
  });

  test('matches / matchOwn', () {
    final j = AnalyzeByJSoup(_html);
    expect(j.getElements(r'p:matches(^Hello)')?.length, 1);
    expect(j.getElements(r'p:matchOwn(^Hello)')?.length, 1);
  });

  test('标准选择器不受影响', () {
    final j = AnalyzeByJSoup(_html);
    expect(j.getElements('p')?.length, 2);
    expect(j.getElements('#main')?.length, 1);
    expect(j.getElements('.t')?.length, 2);
    expect(j.getElements('li:nth-child(2)')?.length, 1);
  });

  test('属性值含特殊字符时自动补引号', () {
    // 底层库要求 `a[href*=b.com]` 这类值必须加引号，否则抛 FormatException。
    // 原项目（JSoup）更宽容，故本项目自动补齐。
    const html = '<html><body><a href="http://b.com/y">l1</a>'
        '<a href="https://a.com/x">l2</a></body></html>';
    final j = AnalyzeByJSoup(html);
    expect(j.getElements(r'a[href*=b.com]')?.length, 1);
    expect(j.getElements(r'a[href*="b.com"]')?.length, 1);
    // 已合法的无特殊字符写法不受影响
    expect(j.getElements(r'a[href^=http]')?.length, 2);
    expect(j.getElements(r'a[href]')?.length, 2);
  });

  // ==================== 伪类名与大小写 ====================
  //
  // jsoup 的 Evaluator.ContainsText / ContainsOwnText / ContainsData 判据都是
  // `xxx.toLowerCase().contains(searchText.toLowerCase())`——大小写不敏感。
  // 真名是 `:matchesOwn`（不是 matchOwn）；写错名字的伪类会被留在 base 里交给
  // 底层库 -> 抛异常 -> 兜底取全部元素。

  test('contains / containsOwn 大小写不敏感', () {
    final j = AnalyzeByJSoup(_html);
    expect(j.getElements(r'p:contains(hello)')?.length, 1);
    expect(j.getElements(r'p:containsOwn(hello)')?.length, 1);
    // 大写同样命中（改前只有小写能命中）
    expect(j.getElements(r'p:contains(HELLO)')?.length, 1);
  });

  test('jsoup 真名 :matchesOwn 可用（早期只认 :matchOwn）', () {
    final j = AnalyzeByJSoup(_html);
    expect(j.getElements(r'p:matchesOwn(^Hello)')?.length, 1);
    // 早期写法保留兼容
    expect(j.getElements(r'p:matchOwn(^Hello)')?.length, 1);
  });

  test('not() 排除匹配的元素', () {
    final j = AnalyzeByJSoup(_html);
    expect(j.getElements(r'p:not(.t)')?.length, 0);
    expect(j.getElements(r'li:not(:nth-child(2))')?.length, 2);
  });

  test('不支持的伪类返回空，而不是全部元素', () {
    // jsoup 的 `:header` 本端不实现。改前：伪类留在 base 里交给底层库 -> 抛异常
    // -> 兜底 querySelectorAll('*') -> 返回整个文档（2 个元素）且不过滤。
    // 改后：解析不了就是没有结果。
    final j = AnalyzeByJSoup('<h1>标题</h1><p>正文</p>');
    expect(j.getElements(':header')?.length, 0);
  });

  test('eq 按兄弟序号判定（不是候选集下标）', () {
    // 两组 span 分属不同父节点。jsoup 的 :eq(0) 取「在父节点子元素里排第 0 个」
    // ——两组各自的第一个，共 2 个；
    // 若按候选集下标则只有 1 个（文档里第一个 span）。
    const html = '<html><body>'
        '<div><span>a</span><span>b</span></div>'
        '<div><span>c</span><span>d</span></div>'
        '</body></html>';
    final j = AnalyzeByJSoup(html);
    expect(j.getElements('span:eq(0)')?.length, 2);
    expect(j.getElements('span:gt(0)')?.length, 2);
    expect(j.getElements('span:lt(1)')?.length, 2);
  });

  test('containsData 匹配 data 节点文本', () {
    const html = '<html><body><script>var a = 1;</script>'
        '<div>正文</div></body></html>';
    final j = AnalyzeByJSoup(html);
    expect(j.getElements(r'script:containsData(var a)')?.length, 1);
    expect(j.getElements(r'div:containsData(var a)')?.length, 0);
  });
}
