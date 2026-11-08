import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('getThemeConfigMap 齐备上游 toMap() 的 9 个键', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('theme_config_map');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();
    engine.evaluate(kJavaObjectScript);

    final r = engine.evaluate(
      'Object.keys(java.getThemeConfigMap()).sort().join(",")',
    );
    expect(
      r.stringResult,
      'accentColor,backgroundColor,backgroundImgBlur,backgroundImgPath,'
      'bottomBackground,isNightTheme,primaryColor,themeName,transparentNavBar',
    );
    // 颜色必须是上游的 #RRGGBB 字符串，不能是 undefined
    final color = engine.evaluate('java.getThemeConfigMap().primaryColor');
    expect(color.stringResult, startsWith('#'));
  });

  test('getReadBookConfigMap 补出上游的计算键', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('read_config_map');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();
    engine.evaluate(kJavaObjectScript);

    final r = engine.evaluate('''
      var m = java.getReadBookConfigMap();
      JSON.stringify({
        hasTextColorInt: m.hasOwnProperty('textColorInt'),
        hasAccentInt: m.hasOwnProperty('textAccentColorInt'),
        hasUnderlineMode: m.hasOwnProperty('underlineMode'),
        hasName: m.hasOwnProperty('name')
      });
    ''');
    expect(r.stringResult, contains('"hasTextColorInt":true'));
    expect(r.stringResult, contains('"hasAccentInt":true'));
    expect(r.stringResult, contains('"hasUnderlineMode":true'));
    expect(r.stringResult, contains('"hasName":true'));
  });
}
