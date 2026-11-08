import 'package:flutter_qjs_next/flutter_qjs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart'; // kJavaObjectScript
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath（QuickJS 原生库）

/// `java.*` 扩展方法回归（J-P1-2）
///
/// `singleFlight` / `lock` / `tick` 的状态已移到宿主进程全局（对齐上游
/// SourceLock 的跨调用语义），因此必须注册 JsBridge 才能测；早期版本
/// 是纯 JS 局部实现，不注册桥也能跑。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late JavascriptRuntime engine;

  setUpAll(() {
    final manager = JsEngineManager.createSync();
    engine = manager.createEngine('java_extensions_test');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();
    engine.evaluate(kJavaObjectScript);
  });

  tearDownAll(() {
    try {
      engine.dispose();
    } catch (_) {}
  });

  group('java.tick 自增计数器', () {
    test('同一 name 依次返回 0/1/2', () {
      final r = engine.evaluate('''
        var t1 = java.tick('__t_tick');
        var t2 = java.tick('__t_tick');
        var t3 = java.tick('__t_tick');
        [t1, t2, t3].join(',');
      ''');
      expect(r.toString(), '0,1,2');
    });

    test('不同 name 各自独立计数', () {
      final r = engine.evaluate('''
        java.tick('__t_a'); java.tick('__t_a');
        var b1 = java.tick('__t_b');
        String(b1);
      ''');
      expect(r.toString(), '0');
    });

    test('空 name 抛错（对齐上游 name 不能为空）', () {
      // 本端 evaluate 不抛 Dart 异常，而是返回
      // `JsEvalResult:<Error: ...>`（错误在 JS 侧抛出）
      final r = engine.evaluate("java.tick('');");
      expect(r.toString(), contains('不能为空'));
    });
  });

  group('java.singleFlight 合并重复调用', () {
    test('外层执行，嵌套同名调用被跳过', () {
      final r = engine.evaluate('''
        var runs = 0;
        java.singleFlight('__t_flight', function () {
          runs++;
          // 嵌套同名：此时外层正在执行，内层应直接返回
          java.singleFlight('__t_flight', function () { runs++; });
        });
        String(runs);
      ''');
      expect(r.toString(), '1');
    });

    test('不同 name 互不影响', () {
      final r = engine.evaluate('''
        var n = 0;
        java.singleFlight('__t_f1', function () { n++; });
        java.singleFlight('__t_f2', function () { n++; });
        String(n);
      ''');
      expect(r.toString(), '2');
    });

    test('执行完毕后同名可再次执行', () {
      final r = engine.evaluate('''
        var c = 0;
        java.singleFlight('__t_f3', function () { c++; });
        java.singleFlight('__t_f3', function () { c++; });
        String(c);
      ''');
      expect(r.toString(), '2');
    });

    test('action 抛错时锁状态被清理（finally）', () {
      final r = engine.evaluate('''
        try {
          java.singleFlight('__t_f4', function () { throw new Error('boom'); });
        } catch (e) {}
        var ok = 0;
        java.singleFlight('__t_f4', function () { ok++; });
        String(ok);
      ''');
      expect(r.toString(), '1');
    });

    test('timeoutMs 超出 0..300000 抛错', () {
      final r = engine.evaluate(
        "java.singleFlight('__t_f5', function () {}, 400000);",
      );
      expect(r.toString(), contains('timeoutMs 必须在'));
    });
  });

  group('java.lock 串行执行', () {
    test('每次都执行（不像 singleFlight 合并）', () {
      final r = engine.evaluate('''
        var c = 0;
        java.lock('__t_lock', function () {
          c++;
          java.lock('__t_lock', function () { c++; });
        });
        String(c);
      ''');
      expect(r.toString(), '2');
    });
  });

  group('getReadBookConfigMap / getThemeConfigMap', () {
    test('底层桥接不可用时返回空对象而不是抛错', () {
      final r = engine.evaluate('''
        var m = java.getReadBookConfigMap();
        (m !== null && typeof m === 'object') ? 'object' : 'bad';
      ''');
      expect(r.toString(), 'object');
    });
  });
}
