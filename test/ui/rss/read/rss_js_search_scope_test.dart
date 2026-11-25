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
}
