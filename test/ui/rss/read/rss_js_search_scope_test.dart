import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `java.open('search', ...)` 的单源搜索范围对齐上游
void main() {
  final impl = File('lib/ui/rss/read/rss_js_actions_impl.dart')
      .readAsStringSync();
  final api = File('lib/models/analyze_rule/rss_js_actions.dart')
      .readAsStringSync();

  test('java.open search 使用 origin 限定搜索范围', () {
    expect(impl.contains("case 'search':"), isTrue);
    expect(impl.contains('origin: origin,'), isTrue);
    expect(impl.contains('_openSearch(context, key, origin: origin)'), isTrue);
    expect(
      impl.contains("searchScope = '\$name::\${part.bookSourceUrl}'"),
      isTrue,
    );
    expect(impl.contains('SearchScreen(query: key, searchScope: searchScope)'), isTrue);
  });

  test('接口保留调用方参数且不破坏无 origin 的全局搜索', () {
    expect(api.contains('void searchBook('), isTrue);
    expect(api.contains('String? origin,'), isTrue);
  });

  test('java.open search 关键词使用 title（第 3 参）', () {
    final normalized = impl.replaceAll('\r\n', '\n');
    expect(normalized.contains('搜索词是 title'), isTrue);
    expect(normalized.contains('searchBook(\n          title.trim(),'), isTrue);
  });

  test('java.open explore 只接受书源目标', () {
    expect(impl.contains("target.\$2 != 'bookSource'"), isTrue);
  });

  test('showPhoto 保留当前源 origin', () {
    expect(api.contains('void showPhoto(String src, {String? sourceOrigin})'), isTrue);
    final bridge = File('lib/ui/rss/read/rss_webview_java_bridge.dart')
        .readAsStringSync();
    expect(bridge.contains('sourceOrigin: source?.getKey()'), isTrue);
  });

  test('@webjs: 透传当前源，java.searchBook 保留第二参 source', () {
    final webJs = File('lib/models/analyze_rule/web_js_rule.dart')
        .readAsStringSync();
    expect(webJs.contains('sourceKey: sourceUrl.isEmpty ? null : sourceUrl'), isTrue);

    final parts = File('lib/models/analyze_rule/analyze_rule_tool_parts.dart')
        .readAsStringSync();
    expect(
      parts.contains(
        'java.searchBook = function(key, source) { return javaSearchBook(key, source); };',
      ),
      isTrue,
    );
    expect(parts.contains("source['bookSourceUrl']"), isTrue);
  });

  test('详情页书名/作者/标签点击按 query 搜索，不误当 searchScope', () {
    final activity = File('lib/ui/book/info/book_info_activity.dart')
        .readAsStringSync();
    expect(activity.contains('SearchScreen(query: keyword)'), isTrue);
    expect(activity.contains('SearchScreen(searchScope: keyword)'), isFalse);
  });

  test('登录页 java.open 保留实际源类型', () {
    final dialog = File('lib/ui/login/source_login_dialog.dart')
        .readAsStringSync();
    expect(
      dialog.contains("currentSourceType: widget.sourceType ?? 'bookSource'"),
      isTrue,
    );
  });
}
