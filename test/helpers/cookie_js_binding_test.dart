import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/cookie_js_binding.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('共享 cookie 对象在空白作用域里也能创建并补齐全部方法', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('cookie_binding_bare');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    final bridge = JsBridge(engine, jsExt: source);
    registerCookieBindings(bridge);
    // 不预先定义 cookie，验证脚本自带的兜底
    engine.evaluate(cookieObjectScript);

    final names = engine.evaluate('Object.keys(cookie).sort().join(",")')
        .stringResult;
    for (final api in [
      'getCookie',
      'getKey',
      'setCookie',
      'replaceCookie',
      'removeCookie',
      'clear',
      'hasCookie',
      'getAllCookies',
      'getCookieNoSessionFromMemory',
      'cookieToMap',
      'mapToCookie',
      'setWebCookie',
    ]) {
      expect(names, contains(api), reason: '缺少 cookie.$api');
    }
  });

  test('新增的 Cookie 转换与查询方法可用', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('cookie_binding_ops');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    final bridge = JsBridge(engine, jsExt: source);
    registerCookieBindings(bridge);
    engine.evaluate('var cookie = { getCookie: function() { return ""; } };');
    engine.evaluate(cookieObjectScript);

    final r = engine.evaluate('''
      var m = cookie.cookieToMap('a=1; b=2');
      var back = cookie.mapToCookie({x: '9', y: '8'});
      var key = 'https://cookie-probe.example.com/';
      cookie.setCookie(key, 'sid=abc; uid=7');
      var hasIt = cookie.hasCookie(key);
      var one = cookie.getKey(key + 'anything', 'sid');
      var all = cookie.getAllCookies();
      cookie.setWebCookie(key, 'sid=xyz');
      var web = cookie.getCookie(key);
      cookie.removeCookie(key);
      JSON.stringify({
        a: m.a,
        b: m.b,
        back: back,
        hasIt: hasIt,
        one: one,
        allIsObject: typeof all,
        web: web,
        afterRemove: cookie.hasCookie(key)
      });
    ''');
    expect(r.isError, false, reason: r.stringResult);
    final v = jsonDecode(r.stringResult) as Map<String, dynamic>;
    expect(v['a'], '1');
    expect(v['b'], '2');
    expect(v['back'], 'x=9; y=8');
    expect(v['hasIt'], true);
    expect(v['one'], 'abc');
    expect(v['allIsObject'], 'object');
    expect(v['web'], 'sid=xyz');
    expect(v['afterRemove'], false);
  });
}
