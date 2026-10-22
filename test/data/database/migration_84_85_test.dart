import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/database_migrations.dart';

/// 迁移 84 → 85：修正 rssSources 的列名（camelCase → snake_case）
///
/// 历史迁移用 Dart 字段名建列（`cacheFirst`），而 Drift 生成的行映射按
/// snake_case 取值（`cache_first`）。列名对不上时取到 null，而 `cacheFirst`
/// 是 `INTEGER NOT NULL`，`!` 直接抛
/// `Null check operator used on a null value`（`$RssSourcesTable.map`）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('补齐 snake_case 列并从 camelCase 列搬数据', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    // Drift 建表后，把表改回「被旧迁移改坏」的形态：
    // camelCase 列存在，snake_case 列缺失。
    await db.customStatement(
      'ALTER TABLE rssSources ADD COLUMN cacheFirst INTEGER NOT NULL DEFAULT 0',
    );
    await db.customStatement(
      'ALTER TABLE rssSources ADD COLUMN startHtml TEXT',
    );
    await db.customStatement(
      'INSERT INTO rssSources (source_url, source_name, source_icon, enabled, '
      'single_url, article_style, type, cache_first, enable_js, '
      'load_with_base_url, last_update_time, custom_order) '
      "VALUES ('https://a.com', '源A', '', 1, 0, 0, 1, 0, 1, 1, 0, 0)",
    );
    await db.customStatement(
      "UPDATE rssSources SET cacheFirst = 1, startHtml = '<html>A</html>'",
    );
    // SQLite 3.35+ 支持 DROP COLUMN
    await db.customStatement('ALTER TABLE rssSources DROP COLUMN cache_first');
    await db.customStatement('ALTER TABLE rssSources DROP COLUMN start_html');

    await DatabaseMigrations.migrate(db, 84, 85);

    final cols = (await db.customSelect('PRAGMA table_info(rssSources)').get())
        .map((r) => r.read<String>('name'))
        .toSet();
    expect(cols, containsAll(<String>['cache_first', 'start_html']));

    final row = await db
        .customSelect(
          'SELECT * FROM rssSources WHERE source_url = ?',
          variables: [const Variable<String>('https://a.com')],
        )
        .getSingle();
    // 旧列的值被搬到新列（否则用户的缓存开关 / 启动页配置会“变没”）
    expect(row.data['cache_first'], 1);
    expect(row.data['start_html'], '<html>A</html>');
  });

  test('列已存在时重复执行不报错（幂等）', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.customStatement(
      'INSERT INTO rssSources (source_url, source_name, source_icon, enabled, '
      'single_url, article_style, type, cache_first, enable_js, '
      'load_with_base_url, last_update_time, custom_order) '
      "VALUES ('https://b.com', '源B', '', 1, 0, 0, 1, 0, 1, 1, 0, 0)",
    );

    await DatabaseMigrations.migrate(db, 84, 85);
    await DatabaseMigrations.migrate(db, 84, 85);

    final row = await db
        .customSelect(
          'SELECT * FROM rssSources WHERE source_url = ?',
          variables: [const Variable<String>('https://b.com')],
        )
        .getSingle();
    expect(row.data['cache_first'], 0);
    expect(row.data['enable_js'], 1);
  });
}
