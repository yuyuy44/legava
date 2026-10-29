/// JS 列表规则返回 Elements 对象时的结果传递
///
/// 现象（真实书源「📂故事族」）：
/// ```
/// bookList: <js>var doc = org.jsoup.Jsoup.parse(result);
///           var els = doc.select('a.flex-wrp.border-b');
///           if (els.size() === 0) { els = doc.select('a[href*="..."]'); }
///           els;</js>
/// ```
/// 页面里明明有 50 个目标链接，`getElementsAsync` 却返回空列表，
/// 调试面板只有 `列表大小:0`，没有任何错误。
///
/// 排查结论：`evaluate` 的返回值在这一环丢了——规范化后的字符串其实已经
/// 算出来（实测 6821–7925 字符），但拿回来是 null。已排除长度（16000 字符
/// 正常）、转义（4401 字符含大量 `\"` 正常）、桥调用次数（69 次正常）。
///
/// 修法：脚本末尾额外经 `sendMessage` 把规范化结果送一份给 Dart，
/// `rawResult == null` 时用它兜底（见 `_wrapScriptForSyncResult` 的注释）。
///
/// 运行方式（需要 JS 引擎动态库，且必须清掉代理变量）：
/// ```bash
/// env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY \
///   FLUTTER_TEST=true \
///   LIBQUICKJSC_TEST_PATH=build/windows/x64/runner/Debug/quickjs_c_bridge_plugin.dll \
///   flutter test test/models/analyze_rule/js_elements_result_test.dart
/// ```
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as html;
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

void main() {
  // 没有引擎动态库时整组跳过（CI / 其他平台）
  final hasEngine =
      Platform.environment['LIBQUICKJSC_TEST_PATH']?.isNotEmpty ?? false;

  late String pageHtml;
  late AnalyzeRule rule;

  setUpAll(() {
    if (!hasEngine) return;
    pageHtml = File('test/fixtures/gushi_rank.html').readAsStringSync();
    final source = BookSource()
      ..bookSourceUrl = 'https://www.gushizu.com'
      ..bookSourceName = '📂故事族';
    rule = AnalyzeRule(source: source);
    rule.setContent(pageHtml);
    rule.setBaseUrl('https://m.gushizu.com/rank/allvisit');
  });

  test('绕法：JS 返回 HTML 字符串 + a 选择器 -> 50 个元素', () async {
    const fixed =
        '''<js>var doc=org.jsoup.Jsoup.parse(result);var els=doc.select('a.flex-wrp.border-b');if(els.size()===0){els=doc.select('a[href*="/novel/novel/index/novelId/"]');}var out='';for(var i=0;i<els.size();i++){out+=els.get(i).outerHtml();}out;</js>a''';
    final els = await rule.getElementsAsync(fixed);
    expect(els, hasLength(50));
    expect(els.first, isA<Object>());
  }, skip: !hasEngine);

  test('选择器本身能命中（对照）', () async {
    const css = 'a[href*="/novel/novel/index/novelId/"]';
    final els = await rule.getElementsAsync(css);
    expect(els, hasLength(50));
  }, skip: !hasEngine);

  test('原写法：JS 返回 Elements 对象', () async {
    const broken =
        '''<js>var doc = org.jsoup.Jsoup.parse(result);var els = doc.select('a.flex-wrp.border-b');if (els.size() === 0) { els = doc.select('a[href*="/novel/novel/index/novelId/"]'); } els;</js>''';
    final els = await rule.getElementsAsync(broken);
    // 修复前这里恒为 0（evaluate 返回值丢失）；现在走 sendMessage 兜底
    expect(els, hasLength(50));

    // 返回的必须是 Element 而不是 outerHtml 字符串：
    // 下游字段规则（`.size15@text` / `href` / `img@src`）按 Element 写的，
    // 传字符串时 `href` 这类**属性名规则**取不到值（实测恒为空，
    // 最终所有书的 URL 都退化成 baseUrl，去重后只剩 1 本）。
    final first = els.first;
    expect(first, isA<html.Element>());
    // 属性规则能取到真实链接
    rule.setContent(first);
    final href = await rule.getStringFromRulesAsync(
      rule.splitSourceRule('href'),
    );
    expect(href, contains('/novel/novel/index/novelId/'));
  }, skip: !hasEngine);
}
