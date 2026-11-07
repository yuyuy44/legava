import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/source_js_binding.dart';
import 'package:legava/models/analyze_rule/java_bindings.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('配置读取与播放器桥在通用作用域即可用', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('js_config_global');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    // 只走全局注册，不依赖 AnalyzeRule 的手动注册
    JsBridge(engine, jsExt: source).registerAllSync();
    engine.evaluate(kJavaObjectScript);

    final r = engine.evaluate('''
      JSON.stringify({
        readConfig: typeof java.getReadBookConfig(),
        themeMode: typeof java.getThemeMode(),
        themeConfig: typeof java.getThemeConfig(),
        openVideoPlayer: typeof java.openVideoPlayer,
        // 上游返回 Unit；无界面上下文时只要求调用不抛错
        playerCall: (function () {
          java.openVideoPlayer('https://example.com/v.mp4', 't');
          return 'ok';
        })()
      });
    ''');
    expect(r.isError, false, reason: r.stringResult);
    final v = jsonDecode(r.stringResult) as Map<String, dynamic>;
    expect(v['readConfig'], 'string');
    expect(v['themeMode'], 'string');
    expect(v['themeConfig'], 'string');
    expect(v['openVideoPlayer'], 'function');
    expect(v['playerCall'], 'ok');
  });

  test('source 规则 getter 返回序列化进来的规则对象', () {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('source_rule_getters');
    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.source = source;
    JsBridge(engine, jsExt: source).registerAllSync();

    // 用 Map 构造，验证 snake_case 字段经 snakeToCamelKeys 后可读
    engine.evaluate(buildSourceObjectScript({
      'book_source_url': 'https://example.com',
      'book_source_name': '测试源',
      'rule_search': {'bookList': 'div.search-item'},
      'rule_explore': {'bookList': 'ul.explore-item'},
      'rule_book_info': {'name': 'h1'},
      'rule_toc': {'chapterList': 'li a'},
      'rule_content': {'content': '#content'},
      'rule_review': {'enabled': false},
    }));

    final r = engine.evaluate('''
      JSON.stringify({
        key: source.key,
        search: source.getSearchRule().bookList,
        explore: source.getExploreRule().bookList,
        bookInfo: source.getBookInfoRule().name,
        toc: source.getTocRule().chapterList,
        content: source.getContentRule().content,
        review: source.getReviewRule().enabled,
        empty: typeof source.getContentRule()
      });
    ''');
    expect(r.isError, false, reason: r.stringResult);
    final v = jsonDecode(r.stringResult) as Map<String, dynamic>;
    expect(v['key'], 'https://example.com');
    expect(v['search'], 'div.search-item');
    expect(v['explore'], 'ul.explore-item');
    expect(v['bookInfo'], 'h1');
    expect(v['toc'], 'li a');
    expect(v['content'], '#content');
    expect(v['review'], false);
    expect(v['empty'], 'object');
  });
}
