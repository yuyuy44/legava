import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rule/toc_rule.dart';
import 'package:legava/helpers/rule_big_data_help.dart';
import 'package:legava/helpers/source/book_source_extensions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  RuleBigDataHelp.enableMemoryStorage();
  group('BookSource', () {
    test('default constructor values', () {
      final source = BookSource();
      expect(source.bookSourceUrl, '');
      expect(source.bookSourceName, '');
      expect(source.bookSourceGroup, isNull);
      expect(source.bookSourceType, 0);
      expect(source.customOrder, 0);
      expect(source.enabled, true);
      expect(source.enabledExplore, true);
      expect(source.respondTime, 180000);
      expect(source.weight, 0);
    });

    test('getSearchRule returns empty rule when null', () {
      final source = BookSource();
      final rule = source.getSearchRule();
      expect(rule, isNotNull);
    });

    test('getExploreRule returns empty rule when null', () {
      final source = BookSource();
      final rule = source.getExploreRule();
      expect(rule, isNotNull);
    });

    test('getBookInfoRule returns empty rule when null', () {
      final source = BookSource();
      final rule = source.getBookInfoRule();
      expect(rule, isNotNull);
    });

    test('getTocRule returns empty rule when null', () {
      final source = BookSource();
      final rule = source.getTocRule();
      expect(rule, isNotNull);
    });

    test('getContentRule returns empty rule when null', () {
      final source = BookSource();
      final rule = source.getContentRule();
      expect(rule, isNotNull);
    });

    test('getDisPlayNameGroup without group', () {
      final source = BookSource(bookSourceName: '测试源');
      expect(source.getDisPlayNameGroup(), '测试源');
    });

    test('getDisPlayNameGroup with group', () {
      final source = BookSource(bookSourceName: '测试源', bookSourceGroup: '默认');
      expect(source.getDisPlayNameGroup(), '测试源 (默认)');
    });

    test('getDisPlayNameGroup with empty group', () {
      final source = BookSource(bookSourceName: '测试源', bookSourceGroup: '');
      expect(source.getDisPlayNameGroup(), '测试源');
    });

    test('addGroup adds new group', () {
      final source = BookSource(bookSourceGroup: '默认');
      source.addGroup('推荐');
      expect(source.bookSourceGroup, contains('默认'));
      expect(source.bookSourceGroup, contains('推荐'));
    });

    test('addGroup with comma-separated groups', () {
      final source = BookSource(bookSourceGroup: '默认');
      source.addGroup('推荐,热门');
      expect(source.bookSourceGroup, contains('默认'));
      expect(source.bookSourceGroup, contains('推荐'));
      expect(source.bookSourceGroup, contains('热门'));
    });

    test('addGroup does not add duplicate', () {
      final source = BookSource(bookSourceGroup: '默认');
      source.addGroup('默认');
      // Should still have just one '默认'
      final groups = source.bookSourceGroup!.split(',');
      expect(groups.where((g) => g == '默认').length, 1);
    });

    test('addGroup with null group sets group', () {
      final source = BookSource();
      source.addGroup('推荐');
      expect(source.bookSourceGroup, '推荐');
    });

    test('removeGroup removes existing group', () {
      final source = BookSource(bookSourceGroup: '默认,推荐');
      source.removeGroup('推荐');
      expect(source.bookSourceGroup, '默认');
    });

    test('removeGroup removes all groups returns empty string', () {
      final source = BookSource(bookSourceGroup: '默认');
      source.removeGroup('默认');
      // 对齐原项目 BookSource.kt:175-181：removeAll 后一律 TextUtils.join，
      // 空集合得到**空串**而不是 null。
      expect(source.bookSourceGroup, '');
    });

    test('hasGroup returns true for existing group', () {
      final source = BookSource(bookSourceGroup: '默认,推荐');
      expect(source.hasGroup('默认'), true);
      expect(source.hasGroup('推荐'), true);
    });

    test('hasGroup returns false for non-existing group', () {
      final source = BookSource(bookSourceGroup: '默认');
      expect(source.hasGroup('推荐'), false);
    });

    test('hasGroup returns false for null group', () {
      final source = BookSource();
      expect(source.hasGroup('默认'), false);
    });

    test('getInvalidGroupNames finds invalid groups', () {
      final source = BookSource(bookSourceGroup: '默认,失效,推荐,校验超时');
      final invalid = source.getInvalidGroupNames();
      expect(invalid, contains('失效'));
      expect(invalid, contains('校验超时'));
      expect(invalid, isNot(contains('默认')));
    });

    test('getInvalidGroupNames with no invalid groups', () {
      final source = BookSource(bookSourceGroup: '默认,推荐');
      expect(source.getInvalidGroupNames(), '');
    });

    test('removeInvalidGroups removes invalid groups', () {
      final source = BookSource(bookSourceGroup: '默认,失效,推荐');
      source.removeInvalidGroups();
      // 原项目走 HashSet，剩余项顺序不由插入顺序决定
      // （Java 中「推荐」的桶位早于「默认」，实际为 推荐,默认），
      // 故按集合比较，不硬编码顺序。
      expect(source.bookSourceGroup?.split(',').toSet(), {'默认', '推荐'});
    });

    test('addErrorComment adds error comment', () {
      final source = BookSource();
      source.addErrorComment('test error');
      expect(source.bookSourceComment, contains('// Error: test error'));
    });

    test('addErrorComment prepends to existing comment', () {
      final source = BookSource(bookSourceComment: 'existing comment');
      source.addErrorComment('test error');
      expect(source.bookSourceComment, startsWith('// Error: test error'));
      expect(source.bookSourceComment, contains('existing comment'));
    });

    test('addErrorComment keeps the error line single-line', () {
      final source = BookSource();
      source.addErrorComment('first line\nsecond line\n  third');
      expect(
        source.bookSourceComment,
        '// Error: first line second line third',
      );
    });

    test('removeErrorComment removes error comments', () {
      final source = BookSource(
        bookSourceComment: '// Error: test error\n\nnormal comment',
      );
      source.removeErrorComment();
      expect(source.bookSourceComment, 'normal comment');
    });

    test('removeErrorComment with null comment', () {
      final source = BookSource();
      source.removeErrorComment();
      expect(source.bookSourceComment, isNull);
    });

    test('getCheckKeyword returns custom keyword', () {
      final source = BookSource();
      // ruleSearch is null, so checkKeyWord is null, returns default
      expect(source.getCheckKeyword('default'), 'default');
    });

    test('getBookType maps type 0 to text(8)', () {
      final source = BookSource();
      expect(source.getBookType(), 8);
    });

    test('getBookType maps type 1 to audio(32)', () {
      final source = BookSource(bookSourceType: 1);
      expect(source.getBookType(), 32);
    });

    test('getBookType maps type 2 to image(64)', () {
      final source = BookSource(bookSourceType: 2);
      expect(source.getBookType(), 64);
    });

    test('getBookType maps type 3 to text|webFile(136)', () {
      final source = BookSource(bookSourceType: 3);
      expect(source.getBookType(), 136);
    });

    test('getExploreKinds with && separator and :: format', () async {
      final source = BookSource(exploreUrl: '玄幻::xuanhuan\n武侠::wuxia');
      final kinds = await source.exploreKinds();
      expect(kinds.length, 2);
      expect(kinds[0].title, '玄幻');
      expect(kinds[0].url, 'xuanhuan');
      expect(kinds[1].title, '武侠');
      expect(kinds[1].url, 'wuxia');
    });

    test('getExploreKinds with JSON array format', () async {
      final source = BookSource(
        exploreUrl:
            '[{"title":"玄幻","url":"xuanhuan"},{"title":"武侠","url":"wuxia"}]',
      );
      final kinds = await source.exploreKinds();
      expect(kinds.length, 2);
      expect(kinds[0].title, '玄幻');
      expect(kinds[1].title, '武侠');
    });

    test('getExploreKinds with null exploreUrl', () async {
      final source = BookSource();
      expect(await source.exploreKinds(), []);
    });

    test('getExploreKinds with empty exploreUrl', () async {
      final source = BookSource(exploreUrl: '');
      expect(await source.exploreKinds(), []);
    });

    test('equality based on bookSourceUrl', () {
      final source1 = BookSource(bookSourceUrl: 'https://example.com');
      final source2 = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'different',
      );
      final source3 = BookSource(bookSourceUrl: 'https://other.com');
      expect(source1 == source2, true);
      expect(source1 == source3, false);
    });

    test('equal method deep comparison with same rule objects', () {
      // When both sources share all rule object instances, equal returns true
      final searchRule = SearchRule(checkKeyWord: 'test');
      final exploreRule = ExploreRule();
      final bookInfoRule = BookInfoRule();
      const tocRule = TocRule();
      final contentRule = ContentRule();
      final source1 = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: '测试',
        bookSourceGroup: '默认',
        ruleSearch: searchRule,
        ruleExplore: exploreRule,
        ruleBookInfo: bookInfoRule,
        ruleToc: tocRule,
        ruleContent: contentRule,
      );
      final source2 = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: '测试',
        bookSourceGroup: '默认',
        ruleSearch: searchRule,
        ruleExplore: exploreRule,
        ruleBookInfo: bookInfoRule,
        ruleToc: tocRule,
        ruleContent: contentRule,
      );
      expect(source1.equal(source2), true);
    });

    test('equal method with different rule object instances returns true', () {
      // Rule classes implement == for structural equality (matching Kotlin
      // data class behavior), so different instances with the same fields are
      // considered equal. Combined with _equalStrings treating null/empty as
      // equal, two BookSource instances with the same string fields and
      // default (all-null) rule instances should be considered equal.
      final source1 = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: '测试',
      );
      final source2 = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: '测试',
      );
      expect(source1.equal(source2), true);
    });

    test('equal method detects differences', () {
      final source1 = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: '测试1',
      );
      final source2 = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: '测试2',
      );
      expect(source1.equal(source2), false);
    });

    test('copyWith preserves values', () {
      final source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: '测试',
      );
      final copied = source.copyWith(bookSourceName: '新名称');
      expect(copied.bookSourceUrl, 'https://example.com');
      expect(copied.bookSourceName, '新名称');
    });

    test('toJson fromJson round-trip', () {
      final source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: '测试源',
        bookSourceType: 1,
        customOrder: 5,
      );
      final json = source.toJson();
      final restored = BookSource.fromJson(json);
      expect(restored.bookSourceUrl, source.bookSourceUrl);
      expect(restored.bookSourceName, source.bookSourceName);
      expect(restored.bookSourceType, source.bookSourceType);
      expect(restored.enabled, source.enabled);
      expect(restored.customOrder, source.customOrder);
    });

    test('getContentRuleMap returns content rule fields', () {
      final source = BookSource();
      final map = source.getContentRuleMap();
      expect(map, isA<Map<String, String?>>());
      expect(map.containsKey('content'), true);
      expect(map.containsKey('title'), true);
    });

    test('getDisplayVariableComment with null variableComment', () {
      final source = BookSource();
      expect(source.getDisplayVariableComment('other'), 'other');
    });

    test('getDisplayVariableComment with variableComment', () {
      final source = BookSource(variableComment: 'var comment');
      final result = source.getDisplayVariableComment('other');
      expect(result, contains('var comment'));
      expect(result, contains('other'));
    });
  });
}
