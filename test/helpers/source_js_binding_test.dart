import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/source_js_binding.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

const _mockBridges = '''
  function sourceGetKey() { return 'https://example.com'; }
  function sourceGetTag() { return '示例源'; }
  function sourceGetVariable() { return '{"a":1}'; }
  function sourceSetVariable(v) { return true; }
  function sourcePut(k, v) { return v; }
  function sourceGet(k) { return 'v_' + k; }
  function sourceGetLoginInfo() { return 'login'; }
  function sourcePutLoginInfo(v) { return true; }
  function sourceGetLoginHeader() { return ''; }
  function sourcePutLoginHeader(v) { return true; }
  function sourceRemoveLoginHeader() { return true; }
  function sourceRemoveLoginInfo() { return true; }
  function sourceLogin() { return true; }
  function sourceGetLoginInfoMap() { return '{"u":"x"}'; }
  function sourceGetLoginHeaderMap() { return '{}'; }
  function sourceGetHeaderMap(x) { return '{}'; }
  function sourceGetConcurrentRate() { return '1000'; }
  function sourcePutConcurrent(v) { return true; }
  function javaRefreshExplore() { return true; }
  function sourceRefreshJSLib() { return true; }
''';

BookSource _source() {
  final s = BookSource();
  s.bookSourceUrl = 'https://example.com';
  s.bookSourceName = '示例源';
  s.bookSourceGroup = '测试';
  s.bookSourceType = 0;
  s.lastUpdateTime = 12345;
  s.bookSourceComment = '备注';
  s.variableComment = '变量说明';
  s.loginUrl = 'var x=1;';
  return s;
}

void main() {
  setUpAll(setupDllPath);

  test('共享绑定包含全部字段与别名', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('source_binding_test');
    engine.evaluate(_mockBridges);
    engine.evaluate(buildSourceObjectScript(_source()));

    final raw = engine.evaluate('''
      JSON.stringify({
        url: source.bookSourceUrl,
        key: source.key,
        name: source.name,
        last: source.lastUpdateTime,
        comment: source.bookSourceComment,
        variable: source.variableComment,
        login: source.loginUrl
      });
    ''').stringResult;
    final v = jsonDecode(raw) as Map<String, dynamic>;
    expect(v['url'], 'https://example.com');
    expect(v['key'], 'https://example.com');
    expect(v['name'], '示例源');
    expect(v['last'], 12345);
    expect(v['comment'], '备注');
    expect(v['variable'], '变量说明');
    expect(v['login'], 'var x=1;');
  });

  test('共享绑定包含全部方法且可调用', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('source_binding_methods');
    engine.evaluate(_mockBridges);
    engine.evaluate(buildSourceObjectScript(_source()));

    final raw = engine.evaluate('''
      JSON.stringify({
        putVariable: typeof source.putVariable,
        getTag: source.getTag(),
        getKey: source.getKey(),
        getVariable: source.getVariable(),
        put: source.put('k', 'val'),
        get: source.get('k'),
        loginInfo: source.getLoginInfo(),
        loginMap: source.getLoginInfoMap(),
        rate: source.getConcurrentRate(),
        refreshExplore: source.refreshExplore(),
        sourceApiSame: (sourceApi === source)
      });
    ''').stringResult;
    final v = jsonDecode(raw) as Map<String, dynamic>;
    expect(v['putVariable'], 'function');
    expect(v['getTag'], '示例源');
    expect(v['getKey'], 'https://example.com');
    expect(v['getVariable'], '{"a":1}');
    expect(v['put'], 'val');
    expect(v['get'], 'v_k');
    expect(v['loginInfo'], 'login');
    expect(v['loginMap'], {'u': 'x'});
    expect(v['rate'], '1000');
    expect(v['refreshExplore'], true);
    expect(v['sourceApiSame'], true);
  });

  test('缺少桥时优雅降级，不抛 ReferenceError', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('source_binding_fallback');
    // 故意不注入任何桥
    engine.evaluate(buildSourceObjectScript(_source()));
    final raw = engine.evaluate('''
      JSON.stringify({
        variable: source.getVariable(),
        login: source.getLoginInfo(),
        key: source.getKey(),
        putVariable: source.putVariable('x')
      });
    ''').stringResult;
    final v = jsonDecode(raw) as Map<String, dynamic>;
    expect(v['variable'], '');
    expect(v['login'], '');
    expect(v['key'], 'https://example.com');
    expect(v['putVariable'], false);
  });

  test('source 脚本字段中的 Rhino 解构参数会归一化', () {
    final raw = sourceFieldsLiteral({
      'bookSourceUrl': 'https://example.com',
      'bookSourceComment': r'list.map([title, url] => title + url)',
    });
    expect(raw.contains(r'([title, url]) =>'), isTrue);
  });
}
