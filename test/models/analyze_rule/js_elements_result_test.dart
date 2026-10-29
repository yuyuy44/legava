/// JS 列表规则返回 Elements 对象时结果丢失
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
/// 已排除的因素（都有对应用例或实测）：
/// - `result` 注入正常（39299 字符）
/// - `org.jsoup.Jsoup` 可用
/// - 选择器本身命中 50 个（`jsoupSelect` 直接测过）
/// - `els.size()` / `els[i].outerHtml()` / `__legadoNormalizeSyncResult(els)`
///   单独求值都正常
///
/// 只有「脚本的完成值是 Elements 数组」时返回 null。
///
/// **绕法**（已验证）：让 JS 返回 HTML 字符串，再用 `a` 选择——
/// 与素书卷的目录规则同一模式。
///
/// 运行方式（需要 JS 引擎动态库）：
/// ```bash
/// FLUTTER_TEST=true \
/// LIBQUICKJSC_TEST_PATH=build/windows/x64/runner/Debug/quickjs_c_bridge_plugin.dll \
/// flutter test test/models/analyze_rule/js_elements_result_test.dart
/// ```
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

void main() {
  // 没有引擎动态库时整组跳过（CI / 其他平台）
  final hasEngine =
      Platform.environment['LIBQUICKJSC_TEST_PATH']?.isNotEmpty ?? false;

  late String html;
  late AnalyzeRule rule;

  setUpAll(() {
    if (!hasEngine) return;
    html = File('test/fixtures/gushi_rank.html').readAsStringSync();
    final source = BookSource()
      ..bookSourceUrl = 'https://www.gushizu.com'
      ..bookSourceName = '📂故事族';
    rule = AnalyzeRule(source: source);
    rule.setContent(html);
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
    // 期望 50；当前引擎返回 0（见文件头说明）。
    // 修好引擎后把这里改成 50 并去掉 skip。
    expect(els, hasLength(50));
  }, skip: true);
}
