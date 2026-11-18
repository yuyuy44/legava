import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// RSS 阅读记录字段按源对齐（审查报告维度1.2 + 维度4.2）
/// 上游 RssReadRecord.kt 有 10 字段；原端只有 4，导致按源筛选失效、
/// 清空误删其它源记录、记录项无法还原文章。
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('实体含上游全部 10 字段与 toRssArticle', () {
    final entity = read('lib/data/entities/rss_read_record.dart');
    for (final field in [
      'record',
      'title',
      'readTime',
      'read',
      'origin',
      'sort',
      'image',
      'type',
      'durPos',
      'pubDate',
    ]) {
      expect(entity.contains('this.$field'), isTrue, reason: field);
    }
    expect(entity.contains('RssArticle toRssArticle()'), isTrue);
  });

  test('DAO 提供按源查询/计数/删除方法', () {
    final dao = read('lib/data/dao/rss_read_record_dao.dart');
    for (final method in [
      'getRecordsByOrigin(',
      'getRecord(',
      'countRecordsByOrigin(',
      'deleteRecordsByOrigin(',
    ]) {
      expect(dao.contains(method), isTrue, reason: method);
    }
    final map = dao.substring(
      dao.lastIndexOf('_mapToRssReadRecord('),
      dao.lastIndexOf('_rssReadRecordToCompanion('),
    );
    expect(map.contains('row.origin'), isTrue);
    expect(map.contains('row.durPos'), isTrue);
  });

  test('对话框接收 origin 且清空/加载都按源筛选', () {
    final dialog = read('lib/ui/rss/article/read_record_dialog.dart');
    expect(dialog.contains('final String origin;'), isTrue);
    final load = dialog.substring(
      dialog.indexOf('Future<void> _loadRecords()'),
      dialog.indexOf('Future<void> _clearRecords()'),
    );
    expect(load.contains('origin: widget.origin'), isTrue);
    final clear = dialog.substring(
      dialog.indexOf('Future<void> _clearRecords()'),
    );
    expect(clear.contains('origin: widget.origin'), isTrue);
    // 记录项可点
    expect(clear.contains('widget.onRecordTap?.call(record)'), isTrue);
  });

  test('readArticle 写入全字段，数据库迁移补齐列', () {
    final vm = read('lib/ui/rss/article/rss_read_record_view_model.dart');
    final start = vm.indexOf('Future<void> readArticle(');
    final body = vm.substring(start, start + 950);
    for (final key in ['origin', 'sort', 'image', 'type', 'durPos', 'pubDate']) {
      expect(body.contains('$key:'), isTrue, reason: key);
    }

    final migration = read('lib/data/database_migrations.dart');
    final m = migration.lastIndexOf('_migration_90_91');
    final mb = migration.substring(m, (m + 3200).clamp(0, migration.length));
    for (final col in [
      'dur_pos',
      'pub_date',
      'silent_update',
      'source_url',
    ]) {
      expect(mb.contains(col), isTrue, reason: col);
    }
  });
}
