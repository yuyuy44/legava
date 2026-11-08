import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/js_packages.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('Thread.sleep 走宿主真阻塞而非 JS 忙等', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('thread_sleep');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    final bridge = JsBridge(engine, jsExt: source);
    bridge.registerAllSync();
    JsPackages.registerTo(bridge);
    engine.evaluate(JsPackages.jsSource);

    final sw = Stopwatch()..start();
    engine.evaluate('Packages.java.lang.Thread.sleep(40);');
    sw.stop();
    expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(30));
  });

  test('java.toURL 非法地址按上游抛异常', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('to_url_invalid');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();
    engine.evaluate(kJavaObjectScript);

    final r = engine.evaluate('''
      try { java.toURL('not a url'); 'NO_ERROR'; }
      catch (e) { String(e && e.message || e); }
    ''');
    expect(r.stringResult, contains('Invalid URL'));
  });

  test('java.toURL 正常地址返回 JsURL 字段', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('to_url_ok');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();
    engine.evaluate(kJavaObjectScript);

    final r = engine.evaluate(
      "java.toURL('https://example.com:8080/p?q=1&x=a+b').host",
    );
    expect(r.stringResult, 'example.com');
  });
}
