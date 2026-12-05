import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';

void main() {
  test('校验分组使用稳定名称并迁移历史本地化名称', () {
    expect(BookSource.checkGroupTimeout, '校验超时');
    expect(BookSource.checkGroupSearchInvalid, '搜索失效');
    expect(BookSource.canonicalizeCheckGroup('Search failed'), '搜索失效');
    expect(
      BookSource.canonicalizeCheckGroup('check_source_timeout_invalid'),
      '校验超时',
    );
    expect(BookSource.canonicalizeCheckGroup('用户自定义'), '用户自定义');
  });

  test('getInvalidGroupNames 只识别稳定分组名', () {
    final source = BookSource(
      bookSourceUrl: 'https://example.com',
      bookSourceName: 'test',
      bookSourceGroup: '搜索失效, 用户自定义, 校验超时',
    );
    expect(source.getInvalidGroupNames(), contains('搜索失效'));
    expect(source.getInvalidGroupNames(), contains('校验超时'));
    expect(source.getInvalidGroupNames(), isNot(contains('用户自定义')));
  });
}
