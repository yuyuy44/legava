import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/entities/rss_source.dart';
import 'package:legava_flutter/helpers/rule_big_data_help.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  RuleBigDataHelp.enableMemoryStorage();
  group('RssSource', () {
    test('default constructor values', () {
      final source = RssSource();
      expect(source.sourceUrl, '');
      expect(source.sourceName, '');
      expect(source.sourceIcon, '');
      expect(source.sourceGroup, isNull);
      expect(source.enabled, true);
      expect(source.singleUrl, false);
      expect(source.articleStyle, 0);
      expect(source.enableJs, true);
      expect(source.loadWithBaseUrl, true);
      expect(source.customOrder, 0);
    });

    test('custom constructor values', () {
      final source = RssSource(
        sourceUrl: 'https://rss.example.com',
        sourceName: '测试RSS',
        sourceIcon: 'https://example.com/icon.png',
        sourceGroup: '新闻',
        enabled: false,
        singleUrl: true,
        articleStyle: 1,
      );
      expect(source.sourceUrl, 'https://rss.example.com');
      expect(source.sourceName, '测试RSS');
      expect(source.sourceGroup, '新闻');
      expect(source.enabled, false);
      expect(source.singleUrl, true);
    });

    test('getDisplayNameGroup without group', () {
      final source = RssSource(sourceName: '测试');
      expect(source.getDisplayNameGroup(), '测试');
    });

    test('getDisplayNameGroup with group', () {
      final source = RssSource(sourceName: '测试', sourceGroup: '新闻');
      expect(source.getDisplayNameGroup(), '测试 (新闻)');
    });

    test('addGroup adds new group', () {
      final source = RssSource(sourceGroup: '默认');
      source.addGroup('推荐');
      expect(source.sourceGroup, contains('默认'));
      expect(source.sourceGroup, contains('推荐'));
    });

    test('addGroup with null group sets group', () {
      final source = RssSource();
      source.addGroup('推荐');
      expect(source.sourceGroup, '推荐');
    });

    test('addGroup with Chinese separators', () {
      final source = RssSource(sourceGroup: '默认');
      source.addGroup('推荐，热门');
      expect(source.sourceGroup, contains('推荐'));
      expect(source.sourceGroup, contains('热门'));
    });

    test('removeGroup removes existing group', () {
      final source = RssSource(sourceGroup: '默认,推荐');
      source.removeGroup('推荐');
      expect(source.sourceGroup, '默认');
    });

    test('removeGroup with empty result', () {
      final source = RssSource(sourceGroup: '默认');
      source.removeGroup('默认');
      expect(source.sourceGroup, '');
    });

    test('equality based on sourceUrl', () {
      final source1 = RssSource(sourceUrl: 'https://rss.example.com');
      final source2 = RssSource(sourceUrl: 'https://rss.example.com', sourceName: 'different');
      final source3 = RssSource(sourceUrl: 'https://other.com');
      expect(source1 == source2, true);
      expect(source1 == source3, false);
    });

    test('equal method deep comparison', () {
      final source1 = RssSource(
        sourceUrl: 'https://rss.example.com',
        sourceName: '测试',
        sourceGroup: '默认',
        enabled: true,
      );
      final source2 = RssSource(
        sourceUrl: 'https://rss.example.com',
        sourceName: '测试',
        sourceGroup: '默认',
        enabled: true,
      );
      expect(source1.equal(source2), true);
    });

    test('equal method detects differences', () {
      final source1 = RssSource(sourceUrl: 'https://rss.example.com', sourceName: '测试1');
      final source2 = RssSource(sourceUrl: 'https://rss.example.com', sourceName: '测试2');
      expect(source1.equal(source2), false);
    });

    test('getDisplayVariableComment with null variableComment', () {
      final source = RssSource();
      expect(source.getDisplayVariableComment('other'), 'other');
    });

    test('getDisplayVariableComment with variableComment', () {
      final source = RssSource(variableComment: 'var comment');
      final result = source.getDisplayVariableComment('other');
      expect(result, contains('var comment'));
      expect(result, contains('other'));
    });

    test('copyWith preserves values', () {
      final source = RssSource(
        sourceUrl: 'https://rss.example.com',
        sourceName: '测试',
      );
      final copied = source.copyWith(sourceName: '新名称');
      expect(copied.sourceUrl, 'https://rss.example.com');
      expect(copied.sourceName, '新名称');
    });

    test('toJson fromJson round-trip', () {
      final source = RssSource(
        sourceUrl: 'https://rss.example.com',
        sourceName: '测试RSS',
        sourceGroup: '新闻',
        enabled: true,
      );
      final json = source.toJson();
      final restored = RssSource.fromJson(json);
      expect(restored.sourceUrl, source.sourceUrl);
      expect(restored.sourceName, source.sourceName);
      expect(restored.sourceGroup, source.sourceGroup);
      expect(restored.enabled, source.enabled);
    });

    test('getTag returns sourceName', () {
      final source = RssSource(sourceName: '测试');
      expect(source.getTag(), '测试');
    });

    test('getKey returns sourceUrl', () {
      final source = RssSource(sourceUrl: 'https://rss.example.com');
      expect(source.getKey(), 'https://rss.example.com');
    });
  });
}
