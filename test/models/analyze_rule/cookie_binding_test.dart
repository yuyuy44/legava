/// `cookie` 绑定（bindings["cookie"] = CookieStore）的 JS 侧方法完整性
///
/// 上游 JsExtensions 暴露的是 CookieStore 的 getCookie / getKey / setCookie /
/// removeCookie。本端此前只绑了 getCookie / setCookie / removeCookie，
/// **缺 getKey**——凡是用 `ck.getKey(url, name)` 的 jsLib 都会抛 TypeError，
/// 被 `try{...}catch(e){}` 吞掉后返回空串。
///
/// 实际后果（书源「🔞智能书库」）：jsLib 的 zzJar() 永远拿不到缓存的
/// `ge_js_validator_20`，zzMint() 的「首页仍是真实页面就复用缓存」分支
/// 因此退化成返回空串，zzHead('') 走 webView 分支、不带 Cookie 头，
/// 站点回 278 字节壳页，发现页列表恒为 0。
///
/// 运行方式（需要 JS 引擎动态库，且必须清掉代理变量）：
/// ```bash
/// FLUTTER_TEST=true \
/// LIBQUICKJSC_TEST_PATH=build/windows/x64/runner/Debug/quickjs_c_bridge_plugin.dll \
/// flutter test test/models/analyze_rule/cookie_binding_test.dart
/// ```
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

void main() {
  final hasEngine =
      Platform.environment['LIBQUICKJSC_TEST_PATH']?.isNotEmpty ?? false;

  late AnalyzeRule rule;
  const home = 'https://www.zzbook.net/';

  setUpAll(() {
    if (!hasEngine) return;
    final source = BookSource()
      ..bookSourceUrl = 'https://www.zzbook.net'
      ..bookSourceName = '🔞智能书库'
      ..enabledCookieJar = true;
    rule = AnalyzeRule(source: source);
    rule.setBaseUrl(home);
  });

  test('cookie 对象暴露上游 CookieStore 的全部方法', () async {
    for (final name in [
      'getCookie',
      'getKey',
      'setCookie',
      'replaceCookie',
      'removeCookie',
    ]) {
      expect(await rule.evalJSAsync('typeof cookie.$name'), 'function',
          reason: '缺 $name 会让用它的 jsLib 静默失效');
    }
  }, skip: !hasEngine);

  test('replaceCookie 合并写入，removeCookie 清除', () async {
    await rule.evalJSAsync(
      "cookie.setCookie('$home', 'a=1');"
      "cookie.replaceCookie('$home', 'b=2');",
    );
    expect(await rule.evalJSAsync("String(cookie.getKey('$home', 'b'))"), '2');
    await rule.evalJSAsync("cookie.removeCookie('$home');");
    expect(
      await rule.evalJSAsync("String(cookie.getKey('$home', 'b'))"),
      '',
    );
  }, skip: !hasEngine);

  test('getKey 返回 Cookie 的值（不含 name=）', () async {
    await rule.evalJSAsync(
      "cookie.setCookie('$home', 'ge_js_validator_20=abc123');",
    );
    expect(
      await rule.evalJSAsync("String(cookie.getKey('$home', 'ge_js_validator_20'))"),
      'abc123',
    );
  }, skip: !hasEngine);

  test('getKey 取不存在的 key 时返回空串而不是抛错', () async {
    expect(
      await rule.evalJSAsync("String(cookie.getKey('$home', 'no_such_key'))"),
      '',
    );
  }, skip: !hasEngine);

  test('jsLib 里 ck.getKey(...) 的典型写法能拿到值', () async {
    // 复刻 zzJar / zzMint 的最小形态
    final out = await rule.evalJSAsync('''
      (function(){
        function jar(ck){ try{ var v = ck.getKey('$home', 'ge_js_validator_20'); return v ? String(v) : ''; }catch(e){ } return ''; }
        cookie.setCookie('$home', 'ge_js_validator_20=xyz789');
        return jar(cookie);
      })()
    ''');
    expect(out, 'xyz789');
  }, skip: !hasEngine);
}
