import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_extensions.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/js_intl.dart';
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

  /// 把 ICU 的特殊空格（U+202F / U+00A0）统一为普通空格
  String _norm(String s) => s.replaceAll('\u202f', ' ').replaceAll('\u00a0', ' ');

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

  test('Intl.DateTimeFormat 数字日期按 zh-CN 用斜杠分隔', () {
    final out = eval(
      'new Intl.DateTimeFormat("zh-CN", {year:"numeric", month:"2-digit", day:"2-digit"})'
      '.format(new Date(2026, 8, 25))',
    );
    expect(out.trim(), '2026/09/25');
  });

  test('Intl.DateTimeFormat 文本月份按 zh-CN 带年月日单位', () {
    final out = eval(
      'new Intl.DateTimeFormat("zh-CN", {year:"numeric", month:"long", day:"numeric"})'
      '.format(new Date(2026, 8, 25))',
    );
    expect(out.trim(), '2026年9月25日');
  });

  test('Intl.DateTimeFormat 英文长格式为 Month Day, Year', () {
    final out = eval(
      'new Intl.DateTimeFormat("en-US", {year:"numeric", month:"long", day:"numeric"})'
      '.format(new Date(2026, 8, 25))',
    );
    expect(out.trim(), 'September 25, 2026');
  });

  test('Intl.DateTimeFormat.formatToParts 返回分部数组', () {
    final out = eval(
      'JSON.stringify(new Intl.DateTimeFormat("en-US", {year:"numeric", month:"2-digit", day:"2-digit"})'
      '.formatToParts(new Date(2026, 8, 25)).map(function(p){return p.type;}))',
    );
    expect(out.trim(), '["month","day","year"]');
  });

  test('Intl.DateTimeFormat 支持 12 小时制', () {
    final out = eval(
      'new Intl.DateTimeFormat("en-US", {hour:"numeric", minute:"2-digit", hour12:true})'
      '.format(new Date(2026, 8, 25, 15, 5))',
    );
    // ICU 在「3:05」与「PM」之间用的是窄不换行空格（U+202F），
    // 与标准 Intl 一致，比较前统一为普通空格
    expect(_norm(out.trim()), '3:05 PM');
  });

  test('Intl.DateTimeFormat 支持 24 小时制', () {
    final out = eval(
      'new Intl.DateTimeFormat("en-US", {hour:"2-digit", minute:"2-digit", hour12:false})'
      '.format(new Date(2026, 8, 25, 15, 5))',
    );
    expect(_norm(out.trim()), '15:05');
  });

  test('Intl.DateTimeFormat 日期加时间组合', () {
    final out = eval(
      'new Intl.DateTimeFormat("en-US", '
      '{year:"numeric", month:"2-digit", day:"2-digit", hour:"2-digit", minute:"2-digit", hour12:false})'
      '.format(new Date(2026, 8, 25, 15, 5))',
    );
    expect(_norm(out.trim()), '09/25/2026 15:05');
  });

  test('Intl.NumberFormat 支持货币', () {
    final out = eval(
      'new Intl.NumberFormat("en-US", {style:"currency", currency:"USD"}).format(1234.5)',
    );
    expect(_norm(out.trim()), '\$1,234.50');
  });

  test('Intl.NumberFormat 支持百分比', () {
    final out = eval(
      'new Intl.NumberFormat("en-US", {style:"percent"}).format(0.1234)',
    );
    // 标准 Intl 的 percent 默认 maximumFractionDigits 为 0
    expect(_norm(out.trim()), '12%');
  });

  test('Intl.Collator 可比较字符串', () {
    final out = eval(
      'new Intl.Collator("en-US").compare("a", "b")',
    );
    expect(out.trim(), '-1');
  });

  test('Intl.RelativeTimeFormat 可格式化相对时间', () {
    final out = eval(
      'new Intl.RelativeTimeFormat("zh-CN").format(-3, "day")',
    );
    expect(out.trim(), '3天前');
  });

  test('Intl.ListFormat 可拼接列表', () {
    final out = eval(
      'new Intl.ListFormat("en-US", {type:"conjunction"}).format(["a","b","c"])',
    );
    expect(out.trim(), 'a, b, and c');
  });

  test('Intl.getCanonicalLocales 规范化语种标记', () {
    final out = eval('Intl.getCanonicalLocales(["ZH-hans-cn"])[0]');
    expect(out.trim(), 'zh-Hans-CN');
  });

  test('预加载语种数据后 zh-CN 走真实 ICU 数据', () async {
    await JsIntl.preloadLocales();
    final out = eval(
      'new Intl.DateTimeFormat("zh-CN", {year:"numeric", month:"long", day:"numeric"})'
      '.format(new Date(2026, 8, 25))',
    );
    // 与标准 Intl 的 zh-CN 输出一致（真实 ICU，非手写本地化表）
    expect(_norm(out.trim()), '2026年9月25日');
  });

  test('Intl.NumberFormat 可格式化数字', () {
    final out = eval(
      'new Intl.NumberFormat("en-US", {minimumFractionDigits: 2})'
      '.format(1234567.891)',
    );
    expect(out.trim(), '1,234,567.891');
  });
}
