import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('queryTTF/queryBase64TTF 返回可调用对象，replaceFont 拆回句柄', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('query_ttf_object');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    final bridge = JsBridge(engine, jsExt: source);
    bridge.registerAllSync();
    // 用桩句柄，不依赖真实字体解析；重点验证对象包装与句柄往返
    bridge.register('queryBase64TTF', (args) {
      final list = args is List ? args : <dynamic>[args];
      return list.isNotEmpty && list[0] == null ? null : 'TTF#1';
    });
    bridge.register('queryTTF', (args) => 'TTF#2');
    bridge.register('replaceFont', (args) {
      final list = args is List ? args : <dynamic>[args];
      return jsonEncode({
        'text': list.isNotEmpty ? list[0]?.toString() : '',
        'err': list.length > 1 ? list[1]?.toString() : null,
        'correct': list.length > 2 ? list[2]?.toString() : null,
      });
    });
    engine.evaluate(kJavaObjectScript);

    final r = engine.evaluate('''
      var a = java.queryBase64TTF('AAAA');
      var b = java.queryTTF('BBBB');
      var keys = Object.keys(a).filter(function (k) {
        return k.indexOf('__') !== 0;
      }).sort().join(',');
      var blank = a.isBlankUnicode(32);
      var glyfId = a.getGlyfIdByUnicode(65);
      var replaced = java.replaceFont('hello', a, b, false);
      JSON.stringify({
        keys: keys,
        handleA: a.__legadoTTFHandle,
        handleB: b.__legadoTTFHandle,
        blankType: typeof blank,
        glyfId: glyfId,
        replaced: replaced,
        nullCase: String(java.queryBase64TTF(null))
      });
    ''');
    expect(r.isError, false, reason: r.stringResult);
    final v = jsonDecode(r.stringResult) as Map<String, dynamic>;
    expect(
      v['keys'],
      'getGlyfById,getGlyfByUnicode,getGlyfIdByUnicode,'
      'getUnicodeByGlyf,isBlankUnicode',
    );
    expect(v['handleA'], 'TTF#1');
    expect(v['handleB'], 'TTF#2');
    expect(v['blankType'], 'boolean');
    expect(v['glyfId'], -1);
    // replaceFont 收到的应是拆回的句柄，而不是包装对象
    final replaced = jsonDecode(v['replaced'] as String) as Map<String, dynamic>;
    expect(replaced['err'], 'TTF#1');
    expect(replaced['correct'], 'TTF#2');
    expect(v['nullCase'], 'null');
  });
}
