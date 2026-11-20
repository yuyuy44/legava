/// `text.xxx` 选择器（对应原项目 `Element.getElementsContainingOwnText`）
///
/// 原项目走 jsoup 的 `Evaluator.ContainsOwnText`：
/// `element.ownText().toLowerCase().contains(searchText.toLowerCase())`
/// ——**大小写不敏感**，且只匹配元素**自身**的直接文本（不含子元素文本）。
///
/// legava 早期写成大小写敏感，`text.Chapter` / `text.chapter` 行为不一致，
/// 书源按原项目写大写就匹配不到。
///
/// 注：本模块经 `rule_analyzer.dart` -> `app_i18n.dart` 依赖 flutter，
/// 本机纯 dart 跑不了（`flutter test` 又是 OS error 231），故用 `flutter_test`。
///
/// 期望值的依据（不是猜的）：
/// `findIndexSet("text.Chapter")` 逆向扫描遇到 'r' 就跳出，落到
/// `split = ' '; beforeRule = "text.Chapter"` ——indexDefault / indexes 都为空，
/// `getElementsSingle` 里 indexSet 也为空且 `split` 既不是 '!' 也不是 '.'，
/// 因此**不加索引过滤**，返回全部匹配元素。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_by_jsoup.dart';

const String htmlSrc = '''
<div id="root">
  <p class="row">Chapter One</p>
  <p class="row">chapter two</p>
  <p class="row">第三章</p>
  <p class="row"><span>Chapter</span>嵌套不算</p>
</div>
''';

void main() {
  group('text. 选择器', () {
    test('大小写不敏感：大写查询命中全小写文本', () {
      final list = AnalyzeByJSoup(htmlSrc).getStringList('text.Chapter@text');
      expect(list, contains('chapter two'));
    });

    test('大小写不敏感：小写查询命中首字母大写文本', () {
      final list = AnalyzeByJSoup(htmlSrc).getStringList('text.chapter@text');
      expect(list, contains('Chapter One'));
    });

    test('两个大小写写法命中同一批元素', () {
      final upper = AnalyzeByJSoup(htmlSrc).getStringList('text.Chapter@text');
      final lower = AnalyzeByJSoup(htmlSrc).getStringList('text.chapter@text');
      expect(upper.length, equals(lower.length));
      expect(upper, equals(lower));
    });

    test('子元素文本不算 ownText（只匹配元素自身直接文本）', () {
      // 第 4 个 <p> 的 "Chapter" 在 <span> 里，属于子元素文本
      final list = AnalyzeByJSoup(htmlSrc).getStringList('text.Chapter@text');
      expect(list, isNot(contains('嵌套不算')));
    });

    test('中文照常命中', () {
      final list = AnalyzeByJSoup(htmlSrc).getStringList('text.第三@text');
      expect(list, contains('第三章'));
    });

    test('同一 selector 的切分缓存不跨文档复用查询结果', () {
      const selector = '.row@text';
      final a = AnalyzeByJSoup('<p class="row">A</p>').getStringList(selector);
      final b = AnalyzeByJSoup('<p class="row">B</p>').getStringList(selector);
      expect(a, ['A']);
      expect(b, ['B']);
    });
  });

  // ==================== ownText 的空白语义 ====================
  //
  // 对齐 jsoup `Element.ownText()`：文本节点**直接拼接**、`<br>` 补一个空格、
  // 各段做空白归一化、最后整体 trim。
  // 本端早期是「各节点 trim 后用空格 join」，中间会多出空格。

  group('ownText（对齐 jsoup Element.ownText）', () {
    String ownTextOf(String inner) =>
        AnalyzeByJSoup('<div><p id="t">$inner</p></div>').getOwnText('#t')!;

    test('文本节点直接拼接，中间不加分隔符', () {
      expect(ownTextOf('第1章<span>·</span>标题'), equals('第1章标题'));
    });

    test('<br> 补一个空格', () {
      expect(ownTextOf('a<br>b'), equals('a b'));
    });

    test('整体 trim，连续空白压成一个空格', () {
      expect(ownTextOf('  正文  '), equals('正文'));
      expect(ownTextOf('a   <span>·</span>   b'), equals('a b'));
    });
  });
}
