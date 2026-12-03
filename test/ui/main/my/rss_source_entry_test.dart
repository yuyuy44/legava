import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 我的页功能增强：书源管理下方增加订阅源管理入口
void main() {
  late String source;
  setUp(() => source = File('lib/ui/main/my/my_page.dart').readAsStringSync());

  int lineOf(String needle) {
    final index = source.indexOf(needle);
    expect(index, greaterThan(0), reason: '找不到 $needle');
    return source.substring(0, index).split('\n').length;
  }

  test('订阅源管理页已被我的页引入', () {
    expect(
      source.contains("import 'package:legava/ui/rss/source/manage/rss_source_activity.dart'"),
      isTrue,
    );
  });

  test('入口紧邻书源管理下方，且复用现成 RssSourceActivity', () {
    final bookSource = lineOf("key: 'bookSourceManage'");
    final rssSource = lineOf("key: 'rssSourceManage'");
    expect(rssSource, greaterThan(bookSource));
    // 两者之间不能夹其它入口
    final between = source.substring(
      source.indexOf("key: 'bookSourceManage'"),
      source.indexOf("key: 'rssSourceManage'"),
    );
    expect(
      between.contains(RegExp(r"^\s{8}key: '", multiLine: true)),
      isFalse,
      reason: '中间夹了其它入口',
    );

    expect(source.contains('const RssSourceActivity()'), isTrue);
    expect(source.contains("titleKey: 'rss_source_manage'"), isTrue);
    expect(source.contains("subtitleKey: 'rss_source_manage_desc'"), isTrue);
    expect(source.contains('Icons.rss_feed'), isTrue);
  });

  test('描述文案 8 语言齐备且非空', () {
    for (final lang in ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi']) {
      final json = File('assets/i18n/$lang.json').readAsStringSync();
      expect(json.contains('"rss_source_manage_desc"'), isTrue, reason: '$lang 缺键');
      expect(
        json.contains('"rss_source_manage_desc": ""'),
        isFalse,
        reason: '$lang 空文案',
      );
    }
  });
}
