import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';

/// 上游 BookSource.kt:101-103 的 eventListener / customButton
void main() {
  test('默认值均为 false（对齐上游 @ColumnInfo(defaultValue = "0")）', () {
    final source = BookSource(bookSourceUrl: 'https://example.com');
    expect(source.eventListener, isFalse);
    expect(source.customButton, isFalse);
  });

  test('camelCase 上游 JSON 能正确导入', () {
    final source = BookSource.fromJson(<String, dynamic>{
      'bookSourceUrl': 'https://example.com',
      'bookSourceName': '测试源',
      'eventListener': true,
      'customButton': true,
    });
    expect(source.eventListener, isTrue);
    expect(source.customButton, isTrue);
  });

  test('snake_case 数据库格式也能导入', () {
    final source = BookSource.fromJson(<String, dynamic>{
      'book_source_url': 'https://example.com',
      'event_listener': true,
      'custom_button': true,
    });
    expect(source.eventListener, isTrue);
    expect(source.customButton, isTrue);
  });

  test('JSON 往返不丢字段（导出/分享场景）', () {
    final source = BookSource(
      bookSourceUrl: 'https://example.com',
      eventListener: true,
      customButton: true,
    );
    final json = source.toJson();
    expect(json['event_listener'], isTrue);
    expect(json['custom_button'], isTrue);
    final restored = BookSource.fromJson(json);
    expect(restored.eventListener, isTrue);
    expect(restored.customButton, isTrue);
  });

  test('copyWith 保留/覆盖', () {
    final source = BookSource(
      bookSourceUrl: 'https://example.com',
      eventListener: true,
    );
    expect(source.copyWith().eventListener, isTrue);
    expect(source.copyWith(eventListener: false).eventListener, isFalse);
    expect(source.copyWith(customButton: true).customButton, isTrue);
  });

  group('数据库列与迁移', () {
    test('schema 版本为 91 且书源表声明两列', () {
      final schema = File('lib/data/app_database_schema.dart')
          .readAsStringSync();
      expect(schema.contains('int get schemaVersion => 91'), isTrue);
      expect(schema.contains('IntColumn get eventListener'), isTrue);
      expect(schema.contains('IntColumn get customButton'), isTrue);
      expect(schema.contains("integer().withDefault(const Constant(0))()"),
          isTrue);
    });

    test('88→89 迁移已注册且带幂等 ALTER', () {
      final migrations =
          File('lib/data/database_migrations.dart').readAsStringSync();
      expect(migrations.contains('await _migration_88_89(db)'), isTrue);
      expect(migrations.contains("await addColumn('event_listener')"), isTrue);
      expect(migrations.contains("await addColumn('custom_button')"), isTrue);
      expect(migrations.contains('PRAGMA table_info'), isTrue);
    });

    test('DAO 读写两列', () {
      final dao =
          File('lib/data/dao/book_source_dao.dart').readAsStringSync();
      expect(dao.contains('row.eventListener as int?'), isTrue);
      expect(dao.contains('row.customButton as int?'), isTrue);
      expect(dao.contains('eventListener: Value(bookSource.eventListener ? 1 : 0)'),
          isTrue);
      expect(dao.contains('customButton: Value(bookSource.customButton ? 1 : 0)'),
          isTrue);
    });

    test('drift 生成文件已包含新列', () {
      final generated = File('lib/data/app_database_schema.g.dart')
          .readAsStringSync();
      expect(generated.contains("'event_listener'"), isTrue);
      expect(generated.contains("'custom_button'"), isTrue);
    });
  });
}
