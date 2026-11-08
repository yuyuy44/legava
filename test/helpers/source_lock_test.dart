import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/source_lock.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);
  setUp(resetSourceLockForTest);

  test('tick 跨多次 eval 累加，key 带书源前缀', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('source_lock_tick');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();

    // 模拟上游「每次 eval 前重新注入绑定脚本」
    engine.evaluate(kJavaObjectScript);
    final first = engine.evaluate('java.tick("counter")').stringResult;
    engine.evaluate(kJavaObjectScript);
    final second = engine.evaluate('java.tick("counter")').stringResult;
    engine.evaluate(kJavaObjectScript);
    final third = engine.evaluate('java.tick("counter")').stringResult;
    expect(first, '0');
    expect(second, '1');
    expect(third, '2');
  });

  test('singleFlight / lock 返回 undefined，重入时合并', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('source_lock_flight');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();
    engine.evaluate(kJavaObjectScript);

    final r = engine.evaluate('''
      var runs = 0;
      var sf = java.singleFlight('job', function () {
        runs++;
        // 同名重入应被合并丢弃
        java.singleFlight('job', function () { runs += 100; });
        return 'ignored';
      });
      var beforeLock = runs;
      var lk = java.lock('job', function () { runs++; return 'ignored'; });
      JSON.stringify({
        sf: String(sf),
        lock: String(lk),
        runsBeforeLock: beforeLock,
        runsAfterLock: runs
      });
    ''');
    expect(r.isError, false, reason: r.stringResult);
    final v = jsonDecode(r.stringResult) as Map<String, dynamic>;
    // 上游返回 Unit，JS 里即 undefined；不能把 action 的返回值透出
    expect(v['sf'], 'undefined');
    expect(v['lock'], 'undefined');
    expect(v['runsBeforeLock'], 1);
    expect(v['runsAfterLock'], 2);
  });

  test('空白 name / 超时越界按上游规则抛错', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('source_lock_validate');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();
    engine.evaluate(kJavaObjectScript);

    String errOf(String code) {
      final r = engine.evaluate('''
        try { $code; 'NO_ERROR'; }
        catch (e) { String(e && e.message || e); }
      ''');
      return r.stringResult;
    }

    expect(errOf('java.tick("   ")'), contains('name 不能为空'));
    expect(
      errOf('java.lock("x", function(){}, 400000)'),
      contains('timeoutMs'),
    );
  });
}
