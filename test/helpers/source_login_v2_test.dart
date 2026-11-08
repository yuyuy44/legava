import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/source_js_binding.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('登录 UI v2 的 7 个方法在通用作用域可用且布尔值不串味', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('source_login_v2');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.bookSourceName = '登录测试源';
    source.loginUrl = 'function loginUi(s) { return "ui"; }';
    source.loginUi = '<js>var version = 2;</js>';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();
    engine.evaluate(buildSourceObjectScript(source));

    final r = engine.evaluate('''
      JSON.stringify({
        hasLoginJs: typeof source.getLoginJs,
        loginJs: String(source.getLoginJs() || ''),
        hasGetLoginUiJs: typeof source.getLoginUiJs,
        loginUiJs: String(source.getLoginUiJs() || ''),
        isV2Type: typeof source.isLoginUiV2(),
        isV2: source.isLoginUiV2(),
        hasFormType: typeof source.hasLoginForm(),
        hasForm: source.hasLoginForm(),
        hasLoginType: typeof source.hasLogin(),
        hasLogin: source.hasLogin(),
        evalUi: typeof source.evalLoginUiV2,
        evalAction: typeof source.evalLoginActionV2
      });
    ''');
    expect(r.isError, false, reason: r.stringResult);
    final v = jsonDecode(r.stringResult) as Map<String, dynamic>;
    expect(v['hasLoginJs'], 'function');
    expect(v['loginJs'], contains('function loginUi'));
    expect(v['hasGetLoginUiJs'], 'function');
    expect(v['loginUiJs'], 'var version = 2;');
    // 桥把 bool 序列化成字符串，JS 绑定必须转回真正布尔
    expect(v['isV2Type'], 'boolean');
    expect(v['isV2'], false);
    expect(v['hasFormType'], 'boolean');
    // loginUi 是 <js> 脚本而非表单数组，按本端更严格的判定不算表单
    expect(v['hasForm'], false);
    expect(v['hasLoginType'], 'boolean');
    expect(v['hasLogin'], true);
    expect(v['evalUi'], 'function');
    expect(v['evalAction'], 'function');
  });

  test('无登录配置时 hasLogin / hasLoginForm 为 false', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('source_login_v2_empty');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.loginUrl = null;
    source.loginUi = '[]';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();
    engine.evaluate(buildSourceObjectScript(source));

    final r = engine.evaluate(
      'JSON.stringify({hasLogin: source.hasLogin(), '
      'hasForm: source.hasLoginForm(), v2: source.isLoginUiV2()});',
    );
    final v = jsonDecode(r.stringResult) as Map<String, dynamic>;
    expect(v['hasLogin'], false);
    expect(v['hasForm'], false);
    expect(v['v2'], false);
  });
}
