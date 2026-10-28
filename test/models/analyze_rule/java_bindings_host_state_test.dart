import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import '../../helpers/test_setup.dart';

/// `java` 对象转发 AnalyzeUrl 实例状态的回归
///
/// 上游 `java` 就是 AnalyzeUrl 本身（`class AnalyzeUrl(...) : JsExtensions`），
/// 规则可以直接写 `java.ruleUrl` / `java.url` / `java.headerMap` /
/// `java.getUserAgent()`。本端 java 是独立对象，改由宿主注入 `__legado*`
/// 变量后用 getter 转发。这里验证两件事：
/// 1. 未注入时回退空值，普通 AnalyzeRule 求值不受影响；
/// 2. 注入后能读到真实值。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late dynamic engine;

  setUpAll(() {
    engine = JsEngineManager.createRuntime();
    JsBridge(engine);
  });

  test('未注入 __legado* 时 java.ruleUrl 回退空串且不抛错', () {
    final result = engine.evaluate('''
      $kJavaObjectScript
      typeof java.ruleUrl + '|' + java.ruleUrl + '|'
        + typeof java.getUserAgent + '|' + java.url + '|' + typeof java.type;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, 'string||function||string');
  });

  test('注入 __legado* 后 java.ruleUrl / url / headerMap / getUserAgent 可读', () {
    final result = engine.evaluate('''
      var __legadoRuleUrl = 'https://a.com/search?q=1';
      var __legadoUrl = 'https://a.com/search?q=1&page=2';
      var __legadoType = 'search';
      var __legadoUserAgent = 'UA/1.0';
      var __legadoHeaderMapJson = '{"X-A":"1"}';
      $kJavaObjectScript
      java.ruleUrl + '|' + java.url + '|' + java.type + '|'
        + java.getUserAgent() + '|' + java.headerMap['X-A'];
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(
      result.stringResult,
      'https://a.com/search?q=1|https://a.com/search?q=1&page=2|search|UA/1.0|1',
    );
  });

  test('java.headerMap 读取注入的初始头', () {
    final result = engine.evaluate('''
      var __legadoHeaderMapJson = '{"Referer":"https://a.com","X-A":"1"}';
      $kJavaObjectScript
      java.headerMap['Referer'] + '|' + java.headerMap.get('X-A');
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, 'https://a.com|1');
  });

  test('java.headerMap.put 可写可读，宿主未注册回调时不抛错', () {
    final result = engine.evaluate('''
      $kJavaObjectScript
      java.headerMap.put('Cookie', 'is_human=1');
      java.headerMap.put('X-Num', 2);
      java.headerMap['Cookie'] + '|' + java.headerMap.get('X-Num') + '|'
        + java.headerMap.containsKey('Cookie') + '|' + java.initUrl();
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, 'is_human=1|2|true|undefined');
  });
}
