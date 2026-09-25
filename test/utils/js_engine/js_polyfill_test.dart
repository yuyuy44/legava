import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_extensions.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';
import '../../helpers/test_setup.dart';

/// JS 全局能力补齐测试
///
/// QuickJS-ng 缺少 `Intl` 与 `structuredClone`（实测其余
/// BigInt/Proxy/Promise/Map/Set/WeakMap/Reflect 均可用）。
/// 书源脚本用到时会抛 not defined 而整段中断，故由 kJsPolyfillSource 补齐。
class _Host with JsExtensions {}

void main() {
  setUpAll(setupDllPath);

  late JsEngineManager manager;

  setUp(() async {
    manager = await JsEngineManager.create();
    manager.createEngine('polyfill_test', source: _Host());
  });

  tearDown(() async {
    await manager.dispose();
  });

  String eval(String js) {
    final m = JsEngineManager.createSync();
    final engine = m.createEngine('e', source: _Host());
    final r = engine.evaluate(js);
    return r.stringResult;
  }

  test('structuredClone 深拷贝且与源对象互不影响', () {
    final out = eval(''
        'var src = {a: 1, b: [1, 2, {c: 3}]};'
        'var cp = structuredClone(src);'
        'cp.b[2].c = 99;'
        'JSON.stringify([src.b[2].c, cp.b[2].c])');
    expect(out.trim(), '[3,99]');
  });

  test('structuredClone 支持循环引用', () {
    final out = eval(''
        'var o = {n: 1}; o.self = o;'
        'var cp = structuredClone(o);'
        'String(cp.self === cp)');
    expect(out.trim(), 'true');
  });

  test('Intl.DateTimeFormat 可格式化日期', () {
    final out = eval(
      'new Intl.DateTimeFormat("zh-CN", {year:"numeric", month:"2-digit", day:"2-digit"})'
      '.format(new Date(2026, 8, 25))',
    );
    expect(out.trim(), '2026-09-25');
  });

  test('Intl.NumberFormat 可格式化数字', () {
    final out = eval(
      'new Intl.NumberFormat("en-US", {minimumFractionDigits: 2})'
      '.format(1234567.891)',
    );
    expect(out.trim(), '1,234,567.891');
  });
}
