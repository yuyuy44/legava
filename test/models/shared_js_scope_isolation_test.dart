import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/shared_js_scope.dart';

/// 上游 #1630：不同来源共用 jsLib 时状态隔离，刷新远程库按链接失效所有别名
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const url = 'https://js.test/lib.js';
  const jsLib = '{"first":"https://js.test/lib.js"}';
  const alias = '{"second":"https://js.test/lib.js"}';

  test('相同 jsLib 不同来源使用不同作用域 key', () {
    final a = SharedJsScope.ruleScopeKey(
      jsLib,
      sourceKey: 'https://a.test',
      sourceType: 'BookSource',
    );
    final b = SharedJsScope.ruleScopeKey(
      jsLib,
      sourceKey: 'https://b.test',
      sourceType: 'BookSource',
    );
    final rss = SharedJsScope.ruleScopeKey(
      jsLib,
      sourceKey: 'https://a.test',
      sourceType: 'RssSource',
    );
    expect(a, isNot(b));
    expect(a, isNot(rss));
    expect(
      SharedJsScope.ruleScopeKey(
        jsLib,
        sourceKey: 'https://a.test',
        sourceType: 'BookSource',
      ),
      a,
    );
    expect(SharedJsScope.ruleScopeKey(jsLib), isNot(a));
  });

  test('libraryUrls 解析 JSON 形式的远程库地址', () {
    expect(SharedJsScope.libraryUrls(jsLib), {url});
    expect(SharedJsScope.libraryUrls(alias), {url});
    expect(SharedJsScope.libraryUrls('var x = 1;'), isEmpty);
  });

  test('刷新远程库失效所有引用同一链接的来源与库名别名', () {
    final sourceKey = SharedJsScope.ruleScopeKey(
      jsLib,
      sourceKey: 'https://a.test',
      sourceType: 'BookSource',
    );
    final aliasKey = SharedJsScope.ruleScopeKey(
      alias,
      sourceKey: 'https://b.test',
      sourceType: 'RssSource',
    );
    SharedJsScope.bindScopeUrls(sourceKey, jsLib);
    SharedJsScope.bindScopeUrls(aliasKey, alias);
    SharedJsScope.markLibEvaluated(sourceKey);
    SharedJsScope.markLibEvaluated(aliasKey);

    final affected = SharedJsScope.invalidateLibrary(url);

    expect(affected.contains(sourceKey), isTrue);
    expect(affected.contains(aliasKey), isTrue);
    expect(SharedJsScope.isLibEvaluated(sourceKey), isFalse);
    expect(SharedJsScope.isLibEvaluated(aliasKey), isFalse);
  });
}
