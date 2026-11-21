import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 「我的-订阅源」入口与订阅源管理页内部标题统一叫「订阅源管理」；
/// rss_source 仍用于源类型名、分享主题与订阅规则标签，不应被误改。
void main() {
  const locales = ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi'];

  test('8 语言都有 rss_source_manage 且中文为订阅源管理', () {
    for (final locale in locales) {
      final map = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(map['rss_source_manage'], isA<String>(), reason: '$locale 缺文案');
      expect(
        (map['rss_source_manage'] as String).isEmpty,
        isFalse,
        reason: '$locale 文案为空',
      );
    }
    final zh = jsonDecode(
      File('assets/i18n/zh.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(zh['rss_source_manage'], '订阅源管理');
  });

  test('我的页入口与订阅源管理页标题都走新 key', () {
    final myPage = File(
      'lib/ui/main/my/my_page.dart',
    ).readAsStringSync();
    expect(myPage.contains("titleKey: 'rss_source_manage'"), isTrue);
    expect(myPage.contains("titleKey: 'rss_source'"), isFalse);

    final manage = File(
      'lib/ui/rss/source/manage/rss_source_activity.dart',
    ).readAsStringSync();
    expect(
      manage.contains("title: Text('rss_source_manage'.getString(context))"),
      isTrue,
    );
  });

  test('源类型名/分享主题/订阅规则标签仍用 rss_source', () {
    const keep = <String>[
      'lib/constants/source_type.dart',
      'lib/ui/rss/subscription/rule_sub_activity.dart',
      'lib/ui/rss/subscription/rule_sub_adapter.dart',
    ];
    for (final path in keep) {
      final src = File(path).readAsStringSync();
      expect(src.contains("'rss_source'"), isTrue, reason: path);
    }
    final manage = File(
      'lib/ui/rss/source/manage/rss_source_activity.dart',
    ).readAsStringSync();
    expect(manage.contains("subject: AppI18n.t('rss_source')"), isTrue);
  });
}
