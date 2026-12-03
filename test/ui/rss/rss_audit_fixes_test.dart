import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// RSS 六维度审查剩余缺口的回归护栏：
/// 菜单入口（1.1/1.3/1.4/1.5）、导入替换（6.1）、大变量与常量（附注/维度2）。
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('RSS 主页面有阅读记录入口', () {
    final source = read('lib/ui/main/rss/rss_page.dart');
    final actions = source.substring(
      source.indexOf('actions: ['),
      source.indexOf('actions: [') + 1200,
    );
    expect(actions.contains('Icons.history'), isTrue);
    // 对话框现在带 onRecordTap 参数，不再是空参构造
    expect(actions.contains('ReadRecordDialog('), isTrue);
  });

  test('主阅读页有阅读记录/编辑源/日志三项 MenuItem', () {
    final source = read('lib/ui/rss/read/read_rss_activity.dart');
    final start = source.indexOf("value: 'read_record'");
    final menu = source.substring(start, start + 2600);
    expect(menu.contains("case 'read_record':"), isTrue);
    expect(menu.contains("case 'edit_source':"), isTrue);
    expect(menu.contains("case 'log':"), isTrue);
    expect(menu.contains('RssSourceEditActivity('), isTrue);
    expect(menu.contains('AppLogDialog()'), isTrue);
  });

  test('阅读记录对话框按源筛选且记录项可点打开阅读页', () {
    final sort = read('lib/ui/rss/article/rss_sort_activity.dart');
    final start = sort.indexOf("case 'read_record':");
    // 阅读记录分支现在还传 sourceLookup，片段变长
    final body = sort.substring(start, (start + 1500).clamp(0, sort.length));
    expect(body.contains('origin: state.rssSource?.sourceUrl'), isTrue);
    expect(body.contains('onRecordTap:'), isTrue);
    // 打开阅读页已抽到 navigator（由 rss_video_stage2_test 覆盖）
    final navigator = read('lib/ui/rss/article/rss_read_record_navigator.dart');
    expect(navigator.contains('ReadRssActivity('), isTrue);
  });

  test('RSS 导入接入替换规则且改为批量查询', () {
    final source = read('lib/ui/association/import_rss_source_view_model.dart');
    expect(source.contains('matchesSourceImport('), isTrue);
    expect(source.contains('applySourceImportReplacement('), isTrue);
    expect(source.contains('getRssSources('), isTrue);
    expect(source.contains('importReplaceSource'), isTrue);
    // 替换失败不导入
    expect(source.contains('replacementError == null'), isTrue);
  });

  test('RssArticle 大变量走 RuleBigDataHelp，与 RssStar 对称', () {
    final article = read('lib/data/entities/rss_article.dart');
    expect(article.contains('RuleBigDataHelp.putRssVariable'), isTrue);
    expect(article.contains('RuleBigDataHelp.getRssVariable'), isTrue);
    final star = read('lib/data/entities/rss_star.dart');
    expect(star.contains('RuleBigDataHelp.putRssVariable'), isTrue);
  });

  test('enableRssReadRecord 使用 PreferKey 常量', () {
    final key = read('lib/constants/prefer_key.dart');
    expect(key.contains("enableRssReadRecord = 'enableRssReadRecord'"), isTrue);
    final config = read('lib/helpers/config/app_config.dart');
    expect(config.contains('PreferKey.enableRssReadRecord'), isTrue);
  });

  test('数据库 schema 升到 91 且三张表新字段齐备', () {
    final schema = read('lib/data/app_database_schema.dart');
    expect(schema.contains('schemaVersion => 92'), isTrue);
    for (final field in [
      'TextColumn get origin => text()',
      'IntColumn get durPos => integer()',
      'IntColumn get silentUpdate => integer()',
      'TextColumn get sourceUrl => text()',
    ]) {
      expect(schema.contains(field), isTrue, reason: field);
    }
  });
}
