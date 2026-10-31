// 全文搜索范围与匹配方式的回归测试
//
// 锁两件事：
//   1. 范围裁剪以「当前章」为基准，向上要反转（近处优先）
//   2. 正则模式的命中长度与关键词长度无关，上下文截取必须用命中长度
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/book/searchContent/content_search_scope.dart';
import 'package:legava/ui/book/searchContent/search_content_view_model.dart';

void main() {
  group('applyContentSearchScope', () {
    // 用章节索引模拟章节列表（真实类型是 BookChapter，这里只关心 index）
    final chapters = [0, 1, 2, 3, 4];

    test('全书：保持原顺序', () {
      final result = applyContentSearchScope(
        chapters,
        ContentSearchScope.all,
        2,
        (i) => i,
      );
      expect(result, [0, 1, 2, 3, 4]);
    });

    test('向下：当前章及之后', () {
      final result = applyContentSearchScope(
        chapters,
        ContentSearchScope.down,
        2,
        (i) => i,
      );
      expect(result, [2, 3, 4]);
    });

    test('向上：当前章及之前，且反转（近处优先）', () {
      final result = applyContentSearchScope(
        chapters,
        ContentSearchScope.up,
        2,
        (i) => i,
      );
      expect(result, [2, 1, 0]);
    });

    test('当前章在末尾时向下只剩一章', () {
      final result = applyContentSearchScope(
        chapters,
        ContentSearchScope.down,
        4,
        (i) => i,
      );
      expect(result, [4]);
    });

    test('取值持久化往返', () {
      for (final scope in ContentSearchScope.values) {
        expect(ContentSearchScope.fromValue(scope.value), scope);
      }
      // 脏数据回落到全书
      expect(ContentSearchScope.fromValue(99), ContentSearchScope.all);
      expect(ContentSearchScope.fromValue(null), ContentSearchScope.all);
    });
  });

  group('searchContentMatches', () {
    test('普通模式：按关键词长度计命中', () {
      final matches = SearchContentNotifier.searchContentMatches(
        '第一章 开端，第二章 发展',
        '第二章',
        regex: false,
      );
      expect(matches, [(7, 3)]);
    });

    test('普通模式：多次命中都给出来', () {
      final matches = SearchContentNotifier.searchContentMatches(
        'abcabc',
        'abc',
        regex: false,
      );
      expect(matches, [(0, 3), (3, 3)]);
    });

    test('正则模式：命中长度按实际匹配算', () {
      final matches = SearchContentNotifier.searchContentMatches(
        '第一章 开端，第十二章 发展',
        r'第[一二三四五六七八九十0-9]+章',
        regex: true,
      );
      expect(matches.length, 2);
      // 第一章 → 3 字；第十二章 → 4 字
      expect(matches[0], (0, 3));
      expect(matches[1].$2, 4);
    });

    test('正则模式：零宽匹配不产生结果（避免死循环与空高亮）', () {
      final matches = SearchContentNotifier.searchContentMatches(
        'abc',
        r'\b',
        regex: true,
      );
      expect(matches, isEmpty);
    });

    test('空关键词不匹配', () {
      expect(
        SearchContentNotifier.searchContentMatches('abc', '', regex: false),
        isEmpty,
      );
    });
  });
}
