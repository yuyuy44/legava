import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/models/shared_js_scope.dart';

import '../helpers/test_setup.dart';

/// 规则求值的共享 JS 作用域（对应上游 `source.getShareScope()`）
///
/// 同一个书源的多个 AnalyzeRule 共享同一份 jsLib 全局状态：
/// 上游靠共享 Rhino scope 实现，本端靠 SharedJsScope 缓存运行时 +
/// 每次求值前重新绑定回调 + 异步求值串行化实现。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  setUp(() => SharedJsScope.clearRuleRuntimes());
  tearDown(() => SharedJsScope.clearRuleRuntimes());

  BookSource sourceA() => BookSource(
    bookSourceUrl: 'https://a.example.com',
    bookSourceName: '源A',
    jsLib: 'var sharedCounter = 0;',
  );

  BookSource sourceB() => BookSource(
    bookSourceUrl: 'https://b.example.com',
    bookSourceName: '源B',
    jsLib: 'var otherLib = 1;',
  );

  AnalyzeRule ruleOf(BookSource source) =>
      AnalyzeRule(ruleData: Book(name: '书'), source: source);

  test('同一书源的多个 AnalyzeRule 共享全局变量', () async {
    final first = ruleOf(sourceA());
    await first.evalJSAsync('sharedCounter = 41');
    expect((await first.evalJSAsync('sharedCounter + 1')).toString(), '42');

    // 换一个 AnalyzeRule（不同解析阶段），仍能读到上一个设置的值
    final second = ruleOf(sourceA());
    expect((await second.evalJSAsync('sharedCounter + 1')).toString(), '42');
  });

  test('不同书源（jsLib 不同）互不影响', () async {
    final first = ruleOf(sourceA());
    await first.evalJSAsync('sharedCounter = 41');

    final other = ruleOf(sourceB());
    final value = (await other.evalJSAsync('typeof sharedCounter')).toString();
    expect(value, 'undefined');
  });

  test('共享作用域下并发求值互不串味', () async {
    final first = ruleOf(sourceA());
    final second = ruleOf(sourceA());

    final results = await Future.wait([
      first.evalJSAsync('result', result: 'AAA'),
      second.evalJSAsync('result', result: 'BBB'),
    ]);

    expect(results[0].toString(), 'AAA');
    expect(results[1].toString(), 'BBB');
  });

  test('异步求值进行中，同步求值仍取到正确结果', () async {
    final first = ruleOf(sourceA());
    final second = ruleOf(sourceA());

    // first 在共享作用域上跑带 await 的异步脚本（会挂起）
    final pending = first.evalJSAsync(
      'await java.ajax("data:text/plain,none"); sharedCounter = 7; 1',
    );

    // 此时共享作用域被占用：second 的同步求值应退回私有引擎，
    // 结果仍然正确（不会被 first 的 bindings 覆盖）
    expect(second.evalJS('1 + 1').toString(), '2');

    await pending;
  });
}
