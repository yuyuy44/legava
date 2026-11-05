import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_syntax_compat.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

import 'test_setup.dart'; // setupDllPath

AnalyzeRule _rule() {
  final source = BookSource();
  source.bookSourceUrl = 'https://example.com';
  final rule = AnalyzeRule(source: source);
  rule
      .setContent('<html><body>doc</body></html>')
      .setBaseUrl('https://example.com');
  return rule;
}

Future<String> _js(String code) =>
    _rule().getStringAsync('<js>${normalizeArrowParams(code)}</js>');

const _src = r'''
var sort = [];
var push = (title, url) => sort.push(title + '|' + url);
[["总排行榜","allvisit"],["总推荐榜","allvote"]].map([title,uri]=>push(title, `https://x/top/${uri}/`));
sort.join(',');
''';

void main() {
  setUpAll(setupDllPath);

  test('归一化：无括号的数组解构参数补上括号', () {
    final out = normalizeArrowParams(_src);
    expect(out.contains('([title,uri]) =>'), true);
    // 真正的数组字面量不能被改动
    expect(out.contains('[["总排行榜","allvisit"]'), true);
  });

  test('归一化后 QuickJS 能执行（上游 Rhino 接受的写法）', () async {
    // 上游用 HtmlUnit 的 Rhino fork，`[a,b] =>` 走 CoverGrammar 宽松路径；
    // QuickJS 严格要求括号，兼容层负责补齐，否则整段发现脚本 SyntaxError。
    final out = await _js(_src);
    expect(
      out,
      '总排行榜|https://x/top/allvisit/,'
      '总推荐榜|https://x/top/allvote/',
    );
  });

  test('对象解构参数同样补齐', () {
    const code = 'items.map(({id}) => id)';
    final out = normalizeArrowParams('items.map({id} => id)');
    expect(out, code);
  });

  test('字符串与注释里的 => 不改写', () {
    const code = r'''
var s = "[a,b] => keep";
// [c,d] => comment
var t = 'x';
''';
    expect(normalizeArrowParams(code), code);
  });
}
