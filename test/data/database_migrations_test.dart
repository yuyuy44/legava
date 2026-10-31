import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/database_migrations.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

// 打开数据库会触发 beforeOpen（写入默认键盘助手等），需要 asset bundle
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  mainTests();
}

/// 已知被跨版本迁移覆盖、从未作为 schemaVersion 发布的版本号。
///
/// 依据：原版 DatabaseMigrations.kt 中是 `Migration(15, 17)`（见该文件
/// L16 的迁移列表与 L73 的定义），即版本 16 从未发布过，
/// 用户的数据库不可能处于 16，因此不存在 16 的迁移分支属于预期行为。
const Set<int> kSkippedVersions = {16};

void mainTests() {
  group('DatabaseMigrations 迁移链完整性', () {
    late AppDatabase db;

    setUp(() {
      db = createTestDb();
      AppLog().clear();
    });

    tearDown(() async {
      await db.close();
      AppLog().clear();
    });

    test('版本 10 → 77 每个版本都有迁移路径（不落到 default 静默放行）', () async {
      // DatabaseMigrations.migrate() 以 switch (fromVersion) 分派。
      // 未覆盖的版本会落到 default：仅记一条日志、不抛异常。
      // 这会让「表结构与实体字段不一致」的问题潜伏，后续查询以难以定位的方式崩溃，
      // 因此这里显式断言每个版本都有迁移分支。
      final missing = <int>[];

      for (var version = 10; version <= 77; version++) {
        AppLog().clear();
        try {
          await DatabaseMigrations.migrate(db, version, version + 1);
        } catch (_) {
          // 抛异常说明确实进入了具体的迁移分支（该版本已被覆盖），
          // 只是其 SQL 面向旧 schema，在当前最新 schema 的内存库上不兼容。
          // 这属于预期现象，不代表缺少迁移路径，故跳过。
          continue;
        }

        final hitDefault = AppLog().logs.any(
          (entry) => entry.message.contains('未覆盖的版本'),
        );
        if (hitDefault && !kSkippedVersions.contains(version)) {
          missing.add(version);
        }
      }

      expect(
        missing,
        isEmpty,
        reason: '以下版本没有迁移分支，会静默放行导致表结构与实体不一致: $missing',
      );
    });

    test('当前 schemaVersion 与迁移链末端一致', () async {
      expect(db.schemaVersion, 86, reason: 'schemaVersion 与迁移链末端应保持同步');

      // 末端 85 → 86（TXT 目录规则净化脚本 + 阅读记录展示元数据）必须已覆盖
      AppLog().clear();
      try {
        await DatabaseMigrations.migrate(db, 85, 86);
      } catch (_) {
        // 抛异常说明已进入 85→86 的具体迁移分支
      }

      expect(
        AppLog().logs.any((entry) => entry.message.contains('未覆盖的版本')),
        isFalse,
        reason: '85→86 缺少迁移分支',
      );

      // 84 → 85 必须已覆盖
      AppLog().clear();
      try {
        await DatabaseMigrations.migrate(db, 84, 85);
      } catch (_) {
        // 抛异常说明已进入 84→85 的具体迁移分支
      }

      expect(
        AppLog().logs.any((entry) => entry.message.contains('未覆盖的版本')),
        isFalse,
        reason: '84→85 缺少迁移分支',
      );

      // 83 → 84 必须已覆盖，否则升级到最新版的库会出现结构不一致
      AppLog().clear();
      try {
        await DatabaseMigrations.migrate(db, 83, 84);
      } catch (_) {
        // 同上：抛异常说明已进入 83→84 的具体迁移分支
      }

      expect(
        AppLog().logs.any((entry) => entry.message.contains('未覆盖的版本')),
        isFalse,
        reason: '83→84 缺少迁移分支',
      );

      // 81 → 82（阅读记录作者维度）同样必须覆盖
      AppLog().clear();
      try {
        await DatabaseMigrations.migrate(db, 81, 82);
      } catch (_) {
        // 抛异常说明已进入 81→82 的具体迁移分支
      }

      expect(
        AppLog().logs.any((entry) => entry.message.contains('未覆盖的版本')),
        isFalse,
        reason: '81→82 缺少迁移分支',
      );

      // 末端 80 → 81 必须已覆盖，否则升级到最新版的库会出现结构不一致
      AppLog().clear();
      try {
        await DatabaseMigrations.migrate(db, 80, 81);
      } catch (_) {
        // 同上：抛异常说明已进入 80→81 的具体迁移分支
      }

      expect(
        AppLog().logs.any((entry) => entry.message.contains('未覆盖的版本')),
        isFalse,
        reason: '80→81 缺少迁移分支',
      );

      // 79 → 80（书源 main_js 列）同样必须覆盖
      AppLog().clear();
      try {
        await DatabaseMigrations.migrate(db, 79, 80);
      } catch (_) {
        // 抛异常说明已进入 79→80 的具体迁移分支
      }
      expect(
        AppLog().logs.any((entry) => entry.message.contains('未覆盖的版本')),
        isFalse,
        reason: '79→80 缺少迁移分支',
      );
    });

    test('83 → 84 补齐 RSS 订阅源/文章字段', () async {
      // 构造 v83 的 rssSources / rssArticles 表（不含新字段），
      // 跑迁移后应补齐，且可正常写入/读取新字段。
      await db.customStatement('DROP TABLE IF EXISTS rssSources');
      await db.customStatement('DROP TABLE IF EXISTS rssArticles');
      await db.customStatement('''
        CREATE TABLE rssSources (
          sourceUrl TEXT NOT NULL,
          sourceName TEXT NOT NULL,
          sourceIcon TEXT NOT NULL,
          PRIMARY KEY (sourceUrl)
        )
      ''');
      await db.customStatement('''
        CREATE TABLE rssArticles (
          origin TEXT NOT NULL,
          sort TEXT NOT NULL,
          title TEXT NOT NULL,
          `order` INTEGER NOT NULL,
          link TEXT NOT NULL,
          `group` TEXT NOT NULL DEFAULT '默认分组',
          read INTEGER NOT NULL,
          PRIMARY KEY (origin, link)
        )
      ''');

      await DatabaseMigrations.migrate(db, 83, 84);

      Future<Set<String>> columns(String table) async {
        final rows = await db.customSelect('PRAGMA table_info($table)').get();
        return rows.map((row) => row.read<String>('name')).toSet();
      }

      final sourceColumns = await columns('rssSources');
      for (final column in const [
        'startStyle',
        'startHtml',
        'startJs',
        'preloadJs',
        'searchUrl',
        'nextContentUrl',
        'type',
        'cacheFirst',
      ]) {
        expect(
          sourceColumns,
          contains(column),
          reason: 'rssSources 缺少 $column',
        );
      }

      expect(await columns('rssArticles'), contains('type'));

      // 迁移幂等：再跑一次不应抛错
      await DatabaseMigrations.migrate(db, 83, 84);
    });
  });
}
