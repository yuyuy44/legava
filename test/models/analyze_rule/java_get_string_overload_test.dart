import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

import '../../helpers/test_setup.dart';

/// `java.getString` / `java.getStringList` 的重载与参数透传
///
/// 上游 AnalyzeRule 有两个 `@JavascriptInterface` 重载：
///   getString(rule, mContent, isUrl)
///   getString(rule, unescape)
/// 只转发第一个参数会让 `java.getString('...', false)` 变成默认
/// `unescape=true`，HTML 实体被意外解码。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  const html =
      '<div class="list"><a href="/1?a=1&amp;b=2">A&amp;B</a></div>';

  AnalyzeRule buildRule() => AnalyzeRule().setContent(html);

  test('java.getString(rule) 默认反转义', () {
    final rule = buildRule();
    expect(
      rule.evalJS('java.getString("a@text")', result: html).toString(),
      'A&B',
    );
  });

  test('java.getString(rule, unescape=false) 保留实体', () {
    final rule = buildRule();
    // 用 @js: 产出**字面**实体串：JSoup 的 text() 本来就会解码实体，
    // 只有字符串结果才能体现 unescape 开关。
    expect(
      rule
          .evalJS('java.getString("@js:\\"A&amp;B\\"", false)', result: html)
          .toString(),
      'A&amp;B',
    );
    expect(
      rule
          .evalJS('java.getString("@js:\\"A&amp;B\\"")', result: html)
          .toString(),
      'A&B',
    );
  });

  test('java.getString(rule, mContent) 用指定内容求值', () {
    final rule = buildRule();
    final result = rule.evalJS(
      'java.getString("a@href", "<div><a href=\\"/x\\">y</a></div>")',
      result: html,
    );
    expect(result.toString(), '/x');
  });

  test('java.getStringList(rule) 返回列表', () {
    final rule = buildRule();
    final result = rule.evalJS('java.getStringList("a@text")', result: html);
    expect(result, isA<List<dynamic>>());
    expect((result as List).length, 1);
    expect(result.first.toString(), 'A&B');
  });
}
