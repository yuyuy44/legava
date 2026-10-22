import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';

import '../../helpers/test_setup.dart';

/// `search_url` 前缀里的 `{{cookie.removeCookie(source.key)}}`
///
/// 很多源在搜索前清一次登录态，写成
/// `"{{cookie.removeCookie(source.key)}}/e/search/..."`。
/// 本端此前有两个问题：
/// 1. `cookie.removeCookie` 不存在 → JS 求值抛错；
/// 2. `{{...}}` 求值失败时把结果拼成字符串 "null"（上游是 `?: ""`），
///    于是请求地址变成 `null/e/search/...`。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  BookSource buildSource({String? searchUrl}) => BookSource(
    bookSourceUrl: 'https://example.com',
    bookSourceName: '同人小说',
    searchUrl: searchUrl,
  );

  test('无返回值的 {{...}} 替换成空串，不会拼出 "null"', () {
    final source = buildSource(
      searchUrl: '{{cookie.removeCookie("https://example.com")}}'
          '/search?q={{key}}',
    );
    final analyzeUrl = AnalyzeUrl(
      mUrl: source.searchUrl!,
      baseUrl: source.bookSourceUrl,
      source: source,
      key: 'abc',
    );

    expect(analyzeUrl.ruleUrl, '/search?q=abc');
    expect(analyzeUrl.url, 'https://example.com/search?q=abc');
  });

  test('规则作用域暴露 cookie.removeCookie', () {
    final rule = AnalyzeRule(
      ruleData: Book(name: '书'),
      source: buildSource(),
    );
    expect(
      rule.evalJS('typeof cookie.removeCookie').toString(),
      'function',
    );
  });

  test('URL 作用域同样暴露 cookie.removeCookie', () {
    // 用 source.key 的形式（与真实源一致），不应出现 "null" 前缀
    final source = buildSource(
      searchUrl: '{{cookie.removeCookie(source.key)}}/e/search/indexsearch.php',
    );
    final analyzeUrl = AnalyzeUrl(
      mUrl: source.searchUrl!,
      baseUrl: source.bookSourceUrl,
      source: source,
    );

    expect(analyzeUrl.ruleUrl, '/e/search/indexsearch.php');
    expect(analyzeUrl.url, 'https://example.com/e/search/indexsearch.php');
  });
}
