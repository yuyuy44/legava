import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/config/config_tag.dart';
import 'package:legava/ui/config/settings_search_index.dart';

/// 设置搜索索引护栏：索引是手工维护的静态表，必须与设置页控件保持同源。
///
/// 此前发现：幽灵键 `pt_default_read`（UI 实际用 default_open_last_read）、
/// `set_local_password` 分类错（控件在备份页）、副标题被当成标题登记、
/// 20+ 个实际控件漏登记。这些都无法靠人工 review 发现，故用源码交叉校验。
const Map<String, List<String>> _sources = {
  ConfigTag.otherConfig: [
    'lib/ui/config/other_config_fragment.dart',
    'lib/ui/config/other_config_fragment_parts.dart',
  ],
  ConfigTag.themeConfig: [
    'lib/ui/config/theme_config_fragment.dart',
    'lib/ui/config/theme_config_fragment_parts.dart',
  ],
  ConfigTag.backupConfig: [
    'lib/ui/config/backup_config_fragment.dart',
    'lib/ui/config/backup_config_fragment_parts.dart',
  ],
  ConfigTag.coverConfig: [
    'lib/ui/config/cover_config_fragment.dart',
    'lib/ui/config/cover_font_config_fragment.dart',
  ],
  ConfigTag.coverFontConfig: [
    'lib/ui/config/cover_font_config_fragment.dart',
  ],
  ConfigTag.welcomeConfig: [
    'lib/ui/config/welcome_config_fragment.dart',
  ],
};

void main() {
  final zh = jsonDecode(
    File('assets/i18n/zh.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  String sourceOf(String tag) => (_sources[tag] ?? const <String>[])
      .map((f) => File(f).readAsStringSync())
      .join('\n');

  test('索引所有标题与摘要都有中文文案（禁止幽灵键）', () {
    for (final entry in settingsSearchIndex) {
      expect(zh.containsKey(entry.titleKey), isTrue,
          reason: '${entry.titleKey} 不在 i18n 里');
      final subtitle = entry.subtitleKey;
      if (subtitle != null) {
        expect(zh.containsKey(subtitle), isTrue,
            reason: '$subtitle 不在 i18n 里');
      }
    }
  });

  test('索引条目的分类与控件所在设置页一致', () {
    final allSources = _sources.values
        .expand((files) => files)
        .map((f) => File(f).readAsStringSync())
        .join('\n');
    for (final entry in settingsSearchIndex) {
      expect(sourceOf(entry.configTag).contains("'${entry.titleKey}'"), isTrue,
          reason: '${entry.titleKey} 不在 ${entry.configTag} 对应页面里');
      expect(allSources.contains("'${entry.titleKey}'"), isTrue,
          reason: '${entry.titleKey} 在任何设置页里都找不到');
    }
  });

  test('同一设置页内没有重复条目', () {
    final seen = <String>{};
    for (final entry in settingsSearchIndex) {
      final id = '${entry.configTag}/${entry.titleKey}';
      expect(seen.add(id), isTrue, reason: '$id 重复登记');
    }
  });

  test('关键设置项均已登记', () {
    final keys = settingsSearchIndex.map((e) => e.titleKey).toSet();
    for (final key in [
      'default_open_last_read',
      'set_local_password',
      'switch_theme_mode',
      'cover_font_config',
      'backup_scope',
      'record_http_log',
      'cover_custom_font_size',
      'webdav_book_auto_restore_t',
    ]) {
      expect(keys, contains(key), reason: '$key 未被搜索索引登记');
    }
  });

  test('本地密码归属备份页，启动页副标题不再被当标题', () {
    final localPassword = settingsSearchIndex.firstWhere(
      (e) => e.titleKey == 'set_local_password',
    );
    expect(localPassword.configTag, ConfigTag.backupConfig);
    expect(
      settingsSearchIndex.where((e) => e.titleKey == 'welcome_text'),
      isEmpty,
    );
    expect(
      settingsSearchIndex.where((e) => e.titleKey == 'show_default_book_icon'),
      isEmpty,
    );
  });
}
