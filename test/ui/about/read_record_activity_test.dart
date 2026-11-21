import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 上游阅读记录统计只有「总时长 + 书本数 + 前三封面」；
/// todayTime / activeDays 是本端臆造且口径错误（read_time 是累计值），已移除。
void main() {
  test('统计页不再有今日阅读/已坚持', () {
    final page = File('lib/ui/about/read_record_activity.dart')
        .readAsStringSync();
    expect(page.contains('read_record_today\''), isFalse);
    expect(page.contains('read_record_days\''), isFalse);
    expect(page.contains('_todayTime'), isFalse);
    expect(page.contains('_activeDays'), isFalse);
    expect(page.contains('formatReadDuration('), isTrue);
  });

  test('DAO 不再提供 todayTime/activeDays', () {
    final dao = File('lib/data/dao/read_record_dao.dart').readAsStringSync();
    expect(dao.contains('get todayTime'), isFalse);
    expect(dao.contains('get activeDays'), isFalse);
    expect(dao.contains('get allTime'), isTrue);
  });

  test('8 语言已移除臆造统计文案，保留日期分组标签', () {
    for (final locale in [
      'zh',
      'zh_TW',
      'zh_HK',
      'en',
      'ja',
      'pt',
      'es',
      'vi',
    ]) {
      final map = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(map.containsKey('read_record_today'), isFalse, reason: locale);
      expect(map.containsKey('read_record_days'), isFalse, reason: locale);
      expect(
        map.containsKey('read_record_today_label'),
        isTrue,
        reason: '$locale 日期分组标签不应被误删',
      );
    }
  });
}
