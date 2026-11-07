import 'package:flutter_test/flutter_test.dart';

import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/rule_context_stubs.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('规则上下文兜底返回各 API 的空值形态', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('rule_stubs_values');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    final bridge = JsBridge(engine, jsExt: source);
    registerRuleContextStubs(
      bridge,
      scopeLabel: '测试',
      sourceUrl: source.getKey(),
    );

    expect(engine.evaluate('javaGetString("rule")').stringResult, '');
    expect(engine.evaluate('javaGetStringList("rule")').stringResult, '[]');
    expect(engine.evaluate('javaGetElements("rule")').stringResult, '[]');
    // 桥把 Dart null 序列化成空串；对书源脚本而言 '' 与 null 都是 falsy，
    // `if (el)` 的判断结果一致
    expect(engine.evaluate('String(javaGetElement("rule"))').stringResult, '');
    expect(engine.evaluate('String(javaSetContent("x"))').stringResult,
        'true');
  });

  test('刷新类兜底发真实事件而不是空转', () async {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('rule_stubs_events');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    final bridge = JsBridge(engine, jsExt: source);
    registerRuleContextStubs(
      bridge,
      scopeLabel: '测试',
      sourceUrl: source.getKey(),
    );

    dynamic tocEvent = 'NONE';
    dynamic bookEvent = 'NONE';
    final disposeToc = observeEvent(
      EventBus.refreshBookToc,
      (dynamic e) => tocEvent = e,
    );
    final disposeBook = observeEvent(
      EventBus.refreshBookInfo,
      (dynamic e) => bookEvent = e,
    );

    expect(engine.evaluate('String(javaRefreshTocUrl())').stringResult,
        'true');
    expect(engine.evaluate('String(javaReGetBook())').stringResult, 'true');
    // broadcast stream 异步派发
    await Future<void>.delayed(Duration.zero);

    expect(tocEvent, 'https://example.com');
    expect(bookEvent, 'https://example.com');
    disposeToc();
    disposeBook();
  });
}
