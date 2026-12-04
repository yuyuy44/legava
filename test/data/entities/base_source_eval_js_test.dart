import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';

import '../../helpers/test_setup.dart';

/// BaseSource.evalJS 运行环境测试
///
/// 对齐上游 BaseSource.evalJS：注入 java/source/sourceApi/baseUrl/
/// cookie/cache，并在同一个引擎里先求值 jsLib。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    setupDllPath();
  });

  BookSource buildSource({String? jsLib}) => BookSource(
    bookSourceUrl: 'https://eval.example.com',
    bookSourceName: 'evalJS测试源',
    jsLib: jsLib,
  );

  test('注入六件套与 jsLib 函数', () {
    final source = buildSource(
      jsLib: 'function libValue() { return "lib-ok"; }',
    );

    final result = source.evalJS('''
      JSON.stringify({
        sourceKey: source.getKey(),
        sourceTag: source.getTag(),
        sourceApiKey: sourceApi.getKey(),
        baseUrl: baseUrl,
        libValue: libValue(),
        javaAjax: typeof java.ajax,
        javaGetTag: java.getTag(),
        javaGetKey: java.getKey(),
        cookieGet: typeof cookie.getCookie,
        cacheGet: typeof cache.get
      })
    ''');

    expect(result, contains('"sourceKey":"https://eval.example.com"'));
    expect(result, contains('"sourceTag":"evalJS测试源"'));
    expect(result, contains('"sourceApiKey":"https://eval.example.com"'));
    expect(result, contains('"baseUrl":"https://eval.example.com"'));
    expect(result, contains('"libValue":"lib-ok"'));
    expect(result, contains('"javaAjax":"function"'));
    expect(result, contains('"javaGetTag":"evalJS测试源"'));
    expect(result, contains('"javaGetKey":"https://eval.example.com"'));
    expect(result, contains('"cookieGet":"function"'));
    expect(result, contains('"cacheGet":"function"'));
  });

  test('cache.get 支持 onlyDisk 参数且不抛异常', () {
    final source = buildSource();
    final result = source.evalJS('''
      JSON.stringify({
        cached: cache.get("missing-key", true),
        refreshed: java.refreshBookToc(),
        relogin: java.reLoginView(false)
      })
    ''');

    expect(result, contains('"cached":null'));
    expect(result, contains('"refreshed"'));
    expect(result, contains('"relogin"'));
  });

  test('source.getVariable/setVariable 可用', () {
    final source = buildSource();
    final result = source.evalJS('''
      source.setVariable("host-value");
      source.getVariable();
    ''');

    expect(result, 'host-value');
  });

  test('bindingsConfig 可注入额外变量', () {
    final source = buildSource();
    final result = source.evalJS(
      'result + "|" + typeof java.ajax',
      bindingsConfig: (engine) {
        engine.evaluate('var result = "binding";');
      },
    );

    expect(result, 'binding|function');
  });
}
