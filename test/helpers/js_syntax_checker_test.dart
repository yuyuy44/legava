import 'package:flutter_test/flutter_test.dart';

import 'package:legava/helpers/js_syntax_checker.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('合法脚本不报错', () async {
    final issue = await JsSyntaxChecker.check(
      'var a = 1;\nvar b = [1,2].map(x=>x*2);',
    );
    expect(issue, isNull);
  });

  test('语法错误报告准确行号', () async {
    // 第 3 行缺少变量名（数组解构 `([a,b])=>` 本身是合法 ES6，不能用来造错）
    const code =
        'var sort=[];\n'
        'var push=(t,u)=>sort.push(t);\n'
        'var = 5;\n';
    final issue = await JsSyntaxChecker.check(code);
    expect(issue, isNotNull);
    expect(issue!.line, 3);
    expect(issue.friendlyMessage.isNotEmpty, true);
  });

  test('缺少收尾括号', () async {
    const code = 'var a = 1;\nfunction f() {\n  return 1;\n';
    final issue = await JsSyntaxChecker.check(code);
    expect(issue, isNotNull);
  });

  test('extractJs：只取 JS 片段', () {
    expect(JsSyntaxChecker.extractJs('@js:var a=1;'), 'var a=1;');
    expect(JsSyntaxChecker.extractJs('<js>var b=2;</js>'), 'var b=2;');
    expect(JsSyntaxChecker.extractJs('div.book a@href'), isNull);
    expect(
      JsSyntaxChecker.extractJs('var c=3;', forceJs: true),
      'var c=3;',
    );
  });
}
