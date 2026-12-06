/// 数据库迁移类 - 完整对应原 Android 项目的 DatabaseMigrations.kt
///
/// 包含：
/// 1. 33个手动迁移（version 10 → 43）
/// 2. 2个自动迁移逻辑（54→55, 64→65）
library;

import 'package:drift/drift.dart'; // Variable

import '../constants/app_log.dart'; // AppLog
import '../constants/book_type.dart'; // BookType
import '../utils/file_utils.dart'; // FileUtils
import 'app_database_schema.dart'; // AppDatabase

class DatabaseMigrations {
  /// 执行单个版本迁移
  static Future<void> migrate(
    AppDatabase db,
    int fromVersion,
    int toVersion,
  ) async {
    switch (fromVersion) {
      case 10:
        await _migration_10_11(db);
        break;
      case 11:
        await _migration_11_12(db);
        break;
      case 12:
        await _migration_12_13(db);
        break;
      case 13:
        await _migration_13_14(db);
        break;
      case 14:
        await _migration_14_15(db);
        break;
      case 15:
        await _migration_15_17(db);
        break;
      case 17:
        await _migration_17_18(db);
        break;
      case 18:
        await _migration_18_19(db);
        break;
      case 19:
        await _migration_19_20(db);
        break;
      case 20:
        await _migration_20_21(db);
        break;
      case 21:
        await _migration_21_22(db);
        break;
      case 22:
        await _migration_22_23(db);
        break;
      case 23:
        await _migration_23_24(db);
        break;
      case 24:
        await _migration_24_25(db);
        break;
      case 25:
        await _migration_25_26(db);
        break;
      case 26:
        await _migration_26_27(db);
        break;
      case 27:
        await _migration_27_28(db);
        break;
      case 28:
        await _migration_28_29(db);
        break;
      case 29:
        await _migration_29_30(db);
        break;
      case 30:
        await _migration_30_31(db);
        break;
      case 31:
        await _migration_31_32(db);
        break;
      case 32:
        await _migration_32_33(db);
        break;
      case 33:
        await _migration_33_34(db);
        break;
      case 34:
        await _migration_34_35(db);
        break;
      case 35:
        await _migration_35_36(db);
        break;
      case 36:
        await _migration_36_37(db);
        break;
      case 37:
        await _migration_37_38(db);
        break;
      case 38:
        await _migration_38_39(db);
        break;
      case 39:
        await _migration_39_40(db);
        break;
      case 40:
        await _migration_40_41(db);
        break;
      case 41:
        await _migration_41_42(db);
        break;
      case 42:
        await _migration_42_43(db);
        break;

      // 自动迁移部分（43 → 75）
      case 43:
      case 44:
      case 45:
      case 46:
      case 47:
      case 48:
      case 49:
      case 50:
      case 51:
      case 52:
      case 53:
        // AutoMigration 43→54，无需特殊处理
        break;

      case 54:
        await _migration_54_55(db);
        break;

      case 55:
      case 56:
      case 57:
      case 58:
      case 59:
      case 60:
      case 61:
      case 62:
      case 63:
        // AutoMigration 55→64，无需特殊处理
        break;

      case 64:
        await _migration_64_65(db);
        break;

      case 65:
      case 66:
      case 67:
      case 68:
      case 69:
      case 70:
      case 71:
      case 72:
      case 73:
      case 74:
        // AutoMigration 65→75，无需特殊处理
        break;

      case 75:
        await _migration_75_76(db);
        break;

      case 76:
        await _migration_76_77(db);
        break;

      case 77:
        await _migration_77_78(db);
        break;

      case 78:
        await _migration_78_79(db);
        break;

      case 79:
        await _migration_79_80(db);
        break;

      case 80:
        await _migration_80_81(db);
        break;

      case 81:
        await _migration_81_82(db);
        break;

      case 82:
        await _migration_82_83(db);
        break;

      case 83:
        await _migration_83_84(db);
        break;

      case 84:
        await _migration_84_85(db);
        break;

      case 85:
        await _migration_85_86(db);
        break;

      case 86:
        await _migration_86_87(db);
        break;
      case 87:
        await _migration_87_88(db);
        break;
      case 88:
        await _migration_88_89(db);
        break;
      case 89:
        await _migration_89_90(db);
        break;
      case 90:
        await _migration_90_91(db);
        break;
      case 91:
        await _migration_91_92(db);
        break;
      case 92:
        await _migration_92_93(db);
        break;
      case 93:
        await _migration_93_94(db);
        break;

      default:
        // 版本低于 10（v1~v9 的旧库）或高于当前支持范围：
        // 没有可执行的迁移路径，直接放行会导致「表结构与实体字段不一致」，
        // 后续查询会以难以定位的方式崩溃。这里改为显式告警，便于上报与排查。
        AppLog().put(
          '数据库迁移: 未覆盖的版本 $fromVersion → $toVersion，未执行任何迁移',
          error: UnsupportedError(
            'No migration path from $fromVersion to $toVersion',
          ),
        );
        break;
    }
  }

  /// Migration 79 → 80: 书源表新增 main_js 列（JS 单文件书源，对应上游 2026/07）
  static Future<void> _migration_79_80(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE book_sources ADD COLUMN main_js TEXT',
    );
  }

  /// Migration 81 → 82: 阅读记录增加作者维度与阅读快照（D1 阅读记录增强）
  ///
  /// 主键从 (device_id, book_name) 扩展为 (device_id, book_name, author)，
  /// 因此不能直接 ALTER TABLE，只能重建表并搬运旧数据（旧数据 author 为空串）。
  static Future<void> _migration_81_82(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS read_records_new (
        device_id TEXT NOT NULL,
        book_name TEXT NOT NULL,
        author TEXT NOT NULL DEFAULT '',
        read_time INTEGER NOT NULL DEFAULT 0,
        last_read INTEGER NOT NULL DEFAULT 0,
        last_chapter_title TEXT,
        last_chapter_index INTEGER NOT NULL DEFAULT -1,
        last_chapter_pos INTEGER NOT NULL DEFAULT 0,
        cover_url TEXT,
        PRIMARY KEY (device_id, book_name, author)
      )
    ''');
    await db.customStatement('''
      INSERT OR IGNORE INTO read_records_new
        (device_id, book_name, author, read_time, last_read)
      SELECT device_id, book_name, '', read_time, last_read FROM read_records
    ''');
    await db.customStatement('DROP TABLE read_records');
    await db.customStatement(
      'ALTER TABLE read_records_new RENAME TO read_records',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_read_records_book_name ON read_records (book_name)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_read_records_snapshot ON read_records (book_name, author, last_read)',
    );
  }

  /// Migration 82 → 83: 阅读记录新增 resolved_author 列（D1 修复）
  ///
  /// 旧数据 author 为空串；用户以真实作者重读时回填该列，聚合查询据此
  /// 把空作者行归并到真实作者分组（对应上游 resolvedAuthor）。
  static Future<void> _migration_82_83(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE read_records ADD COLUMN resolved_author TEXT',
    );
  }

  /// Migration 80 → 81: 新增定时任务规则表（对应上游 2026/09 持久化定时任务）
  static Future<void> _migration_80_81(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS auto_task_rules (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL DEFAULT '',
        enable INTEGER NOT NULL DEFAULT 1,
        cron TEXT DEFAULT '*/30 * * * *',
        login_url TEXT,
        login_ui TEXT,
        login_check_js TEXT,
        comment TEXT,
        script TEXT NOT NULL DEFAULT '',
        header TEXT,
        js_lib TEXT,
        concurrent_rate TEXT,
        enabled_cookie_jar INTEGER NOT NULL DEFAULT 1,
        custom_order INTEGER NOT NULL DEFAULT 0,
        last_run_at INTEGER NOT NULL DEFAULT 0,
        last_result TEXT,
        last_error TEXT,
        last_log TEXT
      )
    ''');
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_auto_task_rules_enable_order '
      'ON auto_task_rules (enable, custom_order)',
    );
  }

  /// Migration 75 → 76: 添加与 Room 对齐的数据库索引
  static Future<void> _migration_75_76(AppDatabase db) async {
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_books_name_author ON books (name, author)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_book_sources_bookSourceUrl ON book_sources (book_source_url)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_chapters_bookUrl ON chapters (book_url)',
    );
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_chapters_bookUrl_index ON chapters (book_url, `index`)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_replace_rules_id ON replace_rules (id)',
    );
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_search_books_bookUrl ON search_books (book_url)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_search_books_origin ON search_books (origin)',
    );
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_search_keywords_word ON search_keywords (word)',
    );
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_cookies_url ON cookies (url)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_rss_sources_sourceUrl ON rss_sources (source_url)',
    );
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_bookmarks_bookName_bookAuthor ON bookmarks (book_name, book_author)',
    );
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_caches_key ON caches (`key`)',
    );
    AppLog().put('数据库迁移 75→76: 索引创建完成');
  }

  /// Migration 76 → 77: 重命名 RSS 相关表为 camelCase（与原项目 Android 一致）
  ///
  /// 对应原项目表名:
  /// - rssSources (Android) vs rss_sources (旧 Flutter)
  /// - rssArticles (Android) vs rss_articles (旧 Flutter)
  /// - rssStars (Android) vs rss_stars (旧 Flutter)
  /// - rssReadRecords (Android) vs rss_read_records (旧 Flutter)
  ///
  /// 使用 ALTER TABLE ... RENAME TO ... 重命名表，保留数据和索引。
  /// 索引名保持不变（index_rss_sources_sourceUrl），因为索引名在数据库内唯一，
  /// 重命名表后索引自动跟随。
  static Future<void> _migration_76_77(AppDatabase db) async {
    // SQLite 不支持 ALTER TABLE IF EXISTS，需要先检查表是否存在
    // 检查旧表是否存在，存在则重命名
    await _renameTableIfExists(db, 'rss_sources', 'rssSources');
    await _renameTableIfExists(db, 'rss_articles', 'rssArticles');
    await _renameTableIfExists(db, 'rss_stars', 'rssStars');
    await _renameTableIfExists(db, 'rss_read_records', 'rssReadRecords');
    AppLog().put('数据库迁移 76→77: RSS 表名重命名为 camelCase');
  }

  /// Migration 77 → 78: 补充高频查询缺失的索引
  ///
  /// 索引清单与 [Books]/[SearchBooks]/[RssArticles]/[RssStars]/[ReadRecords]
  /// 上的 `@TableIndex` 声明一一对应，新增索引时请同步两边。
  ///
  /// 全部使用 `IF NOT EXISTS`，重复执行安全（幂等）。
  /// 78 → 79：新增正文高亮的两张表（自动规则 + 手动标注）
  ///
  /// 列名必须与 drift 由 getter 名推导出的 snake_case 完全一致，否则迁移后
  /// 查询会报 "no such column"。
  static Future<void> _migration_78_79(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS highlightRules (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL,
        name TEXT NOT NULL DEFAULT '',
        pattern TEXT NOT NULL DEFAULT '',
        is_regex INTEGER NOT NULL DEFAULT 0,
        scope TEXT,
        is_enabled INTEGER NOT NULL DEFAULT 1,
        style TEXT NOT NULL DEFAULT '',
        sort_order INTEGER NOT NULL DEFAULT -2147483648,
        timeout_millisecond INTEGER NOT NULL DEFAULT 3000,
        "group" TEXT,
        apply_to_title INTEGER NOT NULL DEFAULT 0,
        apply_to_body INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_highlightRules_uuid '
      'ON highlightRules (uuid)',
    );
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS highlights (
        time INTEGER NOT NULL PRIMARY KEY,
        book_url TEXT NOT NULL DEFAULT '',
        chapter_url TEXT NOT NULL DEFAULT '',
        book_name TEXT NOT NULL DEFAULT '',
        book_author TEXT NOT NULL DEFAULT '',
        chapter_index INTEGER NOT NULL DEFAULT 0,
        chapter_pos INTEGER NOT NULL DEFAULT 0,
        chapter_pos_end INTEGER NOT NULL DEFAULT 0,
        layout_title_length INTEGER NOT NULL DEFAULT -1,
        chapter_name TEXT NOT NULL DEFAULT '',
        book_text TEXT NOT NULL DEFAULT '',
        style TEXT NOT NULL DEFAULT '',
        note TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_highlights_bookUrl '
      'ON highlights (book_url)',
    );
  }

  static Future<void> _migration_77_78(AppDatabase db) async {
    // books: 书架列表几乎都以 durChapterTime 降序排序（book_dao 中 15+ 处）
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_books_dur_chapter_time ON books (dur_chapter_time)',
    );
    // books: 按书源维度查询/更新
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_books_origin ON books (origin)',
    );
    // search_books: 搜索结果按「书名 + 作者」去重/查询
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_search_books_name_author ON search_books (name, author)',
    );
    // rssArticles: 文章列表主查询 WHERE origin=? AND sort=? ORDER BY `order` DESC
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_rss_articles_origin_sort_order ON rssArticles (origin, sort, "order")',
    );
    // rssStars: 收藏列表查询 WHERE `group`=? ORDER BY star_time DESC
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_rss_stars_group_star_time ON rssStars ("group", star_time)',
    );
    // read_records: 按书名统计阅读时长
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_read_records_book_name ON read_records (book_name)',
    );
    AppLog().put('数据库迁移 77→78: 补充查询索引完成');
  }

  /// 辅助方法：检查旧表是否存在，存在则重命名
  ///
  /// SQLite 不支持 ALTER TABLE IF EXISTS 语法，需要先查询 sqlite_master
  static Future<void> _renameTableIfExists(
    AppDatabase db,
    String oldName,
    String newName,
  ) async {
    final result = await db
        .customSelect(
          'SELECT COUNT(*) AS count FROM sqlite_master WHERE type = ? AND name = ?',
          variables: [
            Variable.withString('table'),
            Variable.withString(oldName),
          ],
        )
        .getSingle();
    final count = result.data['count'] as int? ?? 0;
    if (count > 0) {
      await db.customStatement('ALTER TABLE "$oldName" RENAME TO "$newName"');
    }
  }

  // ==================== 手动迁移实现（10 → 43）====================

  /// Migration 10 → 11: 重建 txtTocRules 表
  static Future<void> _migration_10_11(AppDatabase db) async {
    await db.customStatement('DROP TABLE IF EXISTS txtTocRules');
    await db.customStatement('''
      CREATE TABLE txtTocRules (
        id INTEGER NOT NULL,
        name TEXT NOT NULL,
        rule TEXT NOT NULL,
        serialNumber INTEGER NOT NULL,
        enable INTEGER NOT NULL,
        PRIMARY KEY (id)
      )
    ''');
  }

  /// Migration 11 → 12: rssSources 添加 style 字段
  static Future<void> _migration_11_12(AppDatabase db) async {
    await db.customStatement('ALTER TABLE rssSources ADD COLUMN style TEXT');
  }

  /// Migration 12 → 13: rssSources 添加 articleStyle 字段
  static Future<void> _migration_12_13(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE rssSources ADD COLUMN articleStyle INTEGER NOT NULL DEFAULT 0',
    );
  }

  /// Migration 13 → 14: 重建 books 表（添加多个字段）
  static Future<void> _migration_13_14(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE books_new (
        bookUrl TEXT NOT NULL,
        tocUrl TEXT NOT NULL,
        origin TEXT NOT NULL,
        originName TEXT NOT NULL,
        name TEXT NOT NULL,
        author TEXT NOT NULL,
        kind TEXT,
        customTag TEXT,
        coverUrl TEXT,
        customCoverUrl TEXT,
        intro TEXT,
        customIntro TEXT,
        charset TEXT,
        type INTEGER NOT NULL,
        `group` INTEGER NOT NULL,
        latestChapterTitle TEXT,
        latestChapterTime INTEGER NOT NULL,
        lastCheckTime INTEGER NOT NULL,
        lastCheckCount INTEGER NOT NULL,
        totalChapterNum INTEGER NOT NULL,
        durChapterTitle TEXT,
        durChapterIndex INTEGER NOT NULL,
        durChapterPos INTEGER NOT NULL,
        durChapterTime INTEGER NOT NULL,
        wordCount TEXT,
        canUpdate INTEGER NOT NULL,
        `order` INTEGER NOT NULL,
        originOrder INTEGER NOT NULL,
        useReplaceRule INTEGER NOT NULL,
        variable TEXT,
        PRIMARY KEY (bookUrl)
      )
    ''');
    await db.customStatement('INSERT INTO books_new SELECT * FROM books');
    await db.customStatement('DROP TABLE books');
    await db.customStatement('ALTER TABLE books_new RENAME TO books');
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_books_name_author ON books (name, author)',
    );
  }

  /// Migration 14 → 15: bookmarks 添加 bookAuthor 字段
  static Future<void> _migration_14_15(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE bookmarks ADD COLUMN bookAuthor TEXT NOT NULL DEFAULT \'\'',
    );
  }

  /// Migration 15 → 17: 创建 readRecord 表
  static Future<void> _migration_15_17(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS readRecord (
        bookName TEXT NOT NULL,
        readTime INTEGER NOT NULL,
        PRIMARY KEY (bookName)
      )
    ''');
  }

  /// Migration 17 → 18: 创建 httpTTS 表
  static Future<void> _migration_17_18(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS httpTTS (
        id INTEGER NOT NULL,
        name TEXT NOT NULL,
        url TEXT NOT NULL,
        PRIMARY KEY (id)
      )
    ''');
  }

  /// Migration 18 → 19: 重建 readRecord 表（添加 androidId）
  static Future<void> _migration_18_19(AppDatabase db) async {
    // Flutter 优化实现：使用空字符串作为 androidId
    // 原项目使用 Android 系统的 Settings.Secure.ANDROID_ID
    const androidId = '';

    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS readRecordNew (
        androidId TEXT NOT NULL,
        bookName TEXT NOT NULL,
        readTime INTEGER NOT NULL,
        PRIMARY KEY (androidId, bookName)
      )
    ''');
    await db.customStatement(
      "INSERT INTO readRecordNew(androidId, bookName, readTime) SELECT '$androidId' as androidId, bookName, readTime FROM readRecord",
    );
    await db.customStatement('DROP TABLE readRecord');
    await db.customStatement('ALTER TABLE readRecordNew RENAME TO readRecord');
  }

  /// Migration 19 → 20: bookSources 添加 bookSourceComment 字段
  static Future<void> _migration_19_20(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE bookSources ADD COLUMN bookSourceComment TEXT',
    );
  }

  /// Migration 20 → 21: bookGroups 添加 show 字段
  static Future<void> _migration_20_21(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE bookGroups ADD COLUMN show INTEGER NOT NULL DEFAULT 1',
    );
  }

  /// Migration 21 → 22: 重建 books 表（添加 readConfig 字段）
  static Future<void> _migration_21_22(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE books_new (
        bookUrl TEXT NOT NULL,
        tocUrl TEXT NOT NULL,
        origin TEXT NOT NULL,
        originName TEXT NOT NULL,
        name TEXT NOT NULL,
        author TEXT NOT NULL,
        kind TEXT,
        customTag TEXT,
        coverUrl TEXT,
        customCoverUrl TEXT,
        intro TEXT,
        customIntro TEXT,
        charset TEXT,
        type INTEGER NOT NULL,
        `group` INTEGER NOT NULL,
        latestChapterTitle TEXT,
        latestChapterTime INTEGER NOT NULL,
        lastCheckTime INTEGER NOT NULL,
        lastCheckCount INTEGER NOT NULL,
        totalChapterNum INTEGER NOT NULL,
        durChapterTitle TEXT,
        durChapterIndex INTEGER NOT NULL,
        durChapterPos INTEGER NOT NULL,
        durChapterTime INTEGER NOT NULL,
        wordCount TEXT,
        canUpdate INTEGER NOT NULL,
        `order` INTEGER NOT NULL,
        originOrder INTEGER NOT NULL,
        variable TEXT,
        readConfig TEXT,
        PRIMARY KEY (bookUrl)
      )
    ''');
    await db.customStatement('''
      INSERT INTO books_new SELECT 
        bookUrl, tocUrl, origin, originName, name, author, kind, customTag, coverUrl,
        customCoverUrl, intro, customIntro, charset, type, `group`, latestChapterTitle, latestChapterTime, lastCheckTime,
        lastCheckCount, totalChapterNum, durChapterTitle, durChapterIndex, durChapterPos, durChapterTime, wordCount, canUpdate,
        `order`, originOrder, variable, NULL
      FROM books
    ''');
    await db.customStatement('DROP TABLE books');
    await db.customStatement('ALTER TABLE books_new RENAME TO books');
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_books_name_author ON books (name, author)',
    );
  }

  /// Migration 22 → 23: chapters 添加 baseUrl 字段
  static Future<void> _migration_22_23(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE chapters ADD COLUMN baseUrl TEXT NOT NULL DEFAULT \'\'',
    );
  }

  /// Migration 23 → 24: 创建 caches 表
  static Future<void> _migration_23_24(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS caches (
        key TEXT NOT NULL,
        value TEXT,
        deadline INTEGER NOT NULL,
        PRIMARY KEY (key)
      )
    ''');
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_caches_key ON caches (`key`)',
    );
  }

  /// Migration 24 → 25: 创建 sourceSubs 表
  static Future<void> _migration_24_25(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS sourceSubs (
        id INTEGER NOT NULL,
        name TEXT NOT NULL,
        url TEXT NOT NULL,
        type INTEGER NOT NULL,
        customOrder INTEGER NOT NULL,
        PRIMARY KEY (id)
      )
    ''');
  }

  /// Migration 25 → 26: 重命名 sourceSubs 为 ruleSubs
  static Future<void> _migration_25_26(AppDatabase db) async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS ruleSubs (
        id INTEGER NOT NULL,
        name TEXT NOT NULL,
        url TEXT NOT NULL,
        type INTEGER NOT NULL,
        customOrder INTEGER NOT NULL,
        autoUpdate INTEGER NOT NULL,
        update INTEGER NOT NULL,
        PRIMARY KEY (id)
      )
    ''');
    await db.customStatement(
      'INSERT INTO ruleSubs SELECT *, 0, 0 FROM sourceSubs',
    );
    await db.customStatement('DROP TABLE sourceSubs');
  }

  /// Migration 26 → 27: rssSources 添加 singleUrl，重建 bookmarks 表
  static Future<void> _migration_26_27(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE rssSources ADD COLUMN singleUrl INTEGER NOT NULL DEFAULT 0',
    );

    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS bookmarks1 (
        time INTEGER NOT NULL,
        bookUrl TEXT NOT NULL,
        bookName TEXT NOT NULL,
        bookAuthor TEXT NOT NULL,
        chapterIndex INTEGER NOT NULL,
        chapterPos INTEGER NOT NULL,
        chapterName TEXT NOT NULL,
        bookText TEXT NOT NULL,
        content TEXT NOT NULL,
        PRIMARY KEY (time)
      )
    ''');
    await db.customStatement('''
      INSERT INTO bookmarks1 
      SELECT time, bookUrl, bookName, bookAuthor, chapterIndex, pageIndex, chapterName, '', content 
      FROM bookmarks
    ''');
    await db.customStatement('DROP TABLE bookmarks');
    await db.customStatement('ALTER TABLE bookmarks1 RENAME TO bookmarks');
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_bookmarks_time ON bookmarks (time)',
    );
  }

  /// Migration 27 → 28: rssArticles 和 rssStars 添加 variable 字段
  static Future<void> _migration_27_28(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE rssArticles ADD COLUMN variable TEXT',
    );
    await db.customStatement('ALTER TABLE rssStars ADD COLUMN variable TEXT');
  }

  /// Migration 28 → 29: rssSources 添加 sourceComment 字段
  static Future<void> _migration_28_29(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE rssSources ADD COLUMN sourceComment TEXT',
    );
  }

  /// Migration 29 → 30: chapters 添加 fragmentId，创建 epubChapters 表
  static Future<void> _migration_29_30(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE chapters ADD COLUMN startFragmentId TEXT',
    );
    await db.customStatement(
      'ALTER TABLE chapters ADD COLUMN endFragmentId TEXT',
    );

    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS epubChapters (
        bookUrl TEXT NOT NULL,
        href TEXT NOT NULL,
        parentHref TEXT,
        PRIMARY KEY (bookUrl, href),
        FOREIGN KEY (bookUrl) REFERENCES books (bookUrl) ON DELETE NO ACTION ON UPDATE NO ACTION
      )
    ''');
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_epubChapters_bookUrl ON epubChapters (bookUrl)',
    );
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_epubChapters_bookUrl_href ON epubChapters (bookUrl, href)',
    );
  }

  /// Migration 30 → 31: 重命名 readRecord 字段 androidId → deviceId
  static Future<void> _migration_30_31(AppDatabase db) async {
    await db.customStatement('ALTER TABLE readRecord RENAME TO readRecord1');
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS readRecord (
        deviceId TEXT NOT NULL,
        bookName TEXT NOT NULL,
        readTime INTEGER NOT NULL,
        PRIMARY KEY (deviceId, bookName)
      )
    ''');
    await db.customStatement(
      'INSERT INTO readRecord (deviceId, bookName, readTime) SELECT androidId, bookName, readTime FROM readRecord1',
    );
  }

  /// Migration 31 → 32: 删除 epubChapters 表
  static Future<void> _migration_31_32(AppDatabase db) async {
    await db.customStatement('DROP TABLE IF EXISTS epubChapters');
  }

  /// Migration 32 → 33: 重建 bookmarks 表（移除 bookUrl，添加索引）
  static Future<void> _migration_32_33(AppDatabase db) async {
    await db.customStatement('ALTER TABLE bookmarks RENAME TO bookmarks_old');
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS bookmarks (
        time INTEGER NOT NULL,
        bookName TEXT NOT NULL,
        bookAuthor TEXT NOT NULL,
        chapterIndex INTEGER NOT NULL,
        chapterPos INTEGER NOT NULL,
        chapterName TEXT NOT NULL,
        bookText TEXT NOT NULL,
        content TEXT NOT NULL,
        PRIMARY KEY (time)
      )
    ''');
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_bookmarks_bookName_bookAuthor ON bookmarks (bookName, bookAuthor)',
    );
    await db.customStatement('''
      INSERT INTO bookmarks (time, bookName, bookAuthor, chapterIndex, chapterPos, chapterName, bookText, content)
      SELECT time, IFNULL(b.name, bookName) bookName, IFNULL(b.author, bookAuthor) bookAuthor,
        chapterIndex, chapterPos, chapterName, bookText, content FROM bookmarks_old o
      LEFT JOIN books b ON o.bookUrl = b.bookUrl
    ''');
  }

  /// Migration 33 → 34: bookGroups 添加 cover 字段
  static Future<void> _migration_33_34(AppDatabase db) async {
    await db.customStatement('ALTER TABLE bookGroups ADD COLUMN cover TEXT');
  }

  /// Migration 34 → 35: bookSources 添加 concurrentRate 字段
  static Future<void> _migration_34_35(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE bookSources ADD COLUMN concurrentRate TEXT',
    );
  }

  /// Migration 35 → 36: bookSources 添加 loginUi 和 loginCheckJs 字段
  static Future<void> _migration_35_36(AppDatabase db) async {
    await db.customStatement('ALTER TABLE bookSources ADD COLUMN loginUi TEXT');
    await db.customStatement(
      'ALTER TABLE bookSources ADD COLUMN loginCheckJs TEXT',
    );
  }

  /// Migration 36 → 37: rssSources 添加登录相关字段
  static Future<void> _migration_36_37(AppDatabase db) async {
    await db.customStatement('ALTER TABLE rssSources ADD COLUMN loginUrl TEXT');
    await db.customStatement('ALTER TABLE rssSources ADD COLUMN loginUi TEXT');
    await db.customStatement(
      'ALTER TABLE rssSources ADD COLUMN loginCheckJs TEXT',
    );
  }

  /// Migration 37 → 38: bookSources 添加 respondTime 字段
  static Future<void> _migration_37_38(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE bookSources ADD COLUMN respondTime INTEGER NOT NULL DEFAULT 180000',
    );
  }

  /// Migration 38 → 39: rssSources 添加 concurrentRate 字段
  static Future<void> _migration_38_39(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE rssSources ADD COLUMN concurrentRate TEXT',
    );
  }

  /// Migration 39 → 40: chapters 添加 isVip 和 isPay 字段
  static Future<void> _migration_39_40(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE chapters ADD COLUMN isVip INTEGER NOT NULL DEFAULT 0',
    );
    await db.customStatement(
      'ALTER TABLE chapters ADD COLUMN isPay INTEGER NOT NULL DEFAULT 0',
    );
  }

  /// Migration 40 → 41: httpTTS 添加登录和配置字段
  static Future<void> _migration_40_41(AppDatabase db) async {
    await db.customStatement('ALTER TABLE httpTTS ADD COLUMN loginUrl TEXT');
    await db.customStatement('ALTER TABLE httpTTS ADD COLUMN loginUi TEXT');
    await db.customStatement(
      'ALTER TABLE httpTTS ADD COLUMN loginCheckJs TEXT',
    );
    await db.customStatement('ALTER TABLE httpTTS ADD COLUMN header TEXT');
    await db.customStatement(
      'ALTER TABLE httpTTS ADD COLUMN concurrentRate TEXT',
    );
  }

  /// Migration 41 → 42: httpTTS 添加 contentType 字段
  static Future<void> _migration_41_42(AppDatabase db) async {
    await db.customStatement('ALTER TABLE httpTTS ADD COLUMN contentType TEXT');
  }

  /// Migration 42 → 43: chapters 添加 isVolume 字段
  static Future<void> _migration_42_43(AppDatabase db) async {
    await db.customStatement(
      'ALTER TABLE chapters ADD COLUMN isVolume INTEGER NOT NULL DEFAULT 0',
    );
  }

  // ==================== 自动迁移实现（43 → 75）====================

  /// Migration 54 → 55: 更新 books 表 type 字段（对应 Migration_54_55）
  ///
  /// 将 BookSourceType 转换为 BookType：
  /// - audio (1) → BookType.audio (32)
  /// - image (2) → BookType.image (64)
  /// - file (3) → BookType.webFile (128)
  /// - default (0) → BookType.text (8)
  /// - 标记本地书籍（local/webDav）：type = type | BookType.local (256)
  static Future<void> _migration_54_55(AppDatabase db) async {
    AppLog().put('执行数据库迁移 54 → 55: 更新 books 表 type 字段');

    // 更新音频类型：BookSourceType.audio (1) → BookType.audio (32)
    await db.customStatement('UPDATE books SET type = 32 WHERE type = 1');
    AppLog().put('  - 更新音频类型: type=1 → type=32');

    // 更新图片类型：BookSourceType.image (2) → BookType.image (64)
    await db.customStatement('UPDATE books SET type = 64 WHERE type = 2');
    AppLog().put('  - 更新图片类型: type=2 → type=64');

    // 更新网络文件类型：BookSourceType.file (3) → BookType.webFile (128)
    await db.customStatement('UPDATE books SET type = 128 WHERE type = 3');
    AppLog().put('  - 更新网络文件类型: type=3 → type=128');

    // 更新默认文本类型：BookSourceType.default (0) → BookType.text (8)
    await db.customStatement('UPDATE books SET type = 8 WHERE type = 0');
    AppLog().put('  - 更新默认文本类型: type=0 → type=8');

    // 标记本地书籍（origin 以 loc_book: 或 webDav:: 开头）
    // type = type | BookType.local (256)
    await db.customStatement(
      "UPDATE books SET type = type | 256 WHERE origin LIKE 'loc_book:%' OR origin LIKE 'webDav::%'",
    );
    AppLog().put('  - 标记本地书籍: type = type | 256');

    AppLog().put('数据库迁移 54 → 55 完成');
  }

  /// Migration 64 → 65: 删除 bookSources 表的 enabledReview 字段（对应 Migration_64_65）
  ///
  /// 注意：SQLite 不支持直接删除列，需要重建表
  static Future<void> _migration_64_65(AppDatabase db) async {
    AppLog().put('执行数据库迁移 64 → 65: 删除 bookSources 表的 enabledReview 字段');

    // 检查 enabledReview 字段是否存在
    final columns = await db
        .customSelect('PRAGMA table_info(book_sources)')
        .get();
    final hasEnabledReview = columns.any(
      (col) => col.read<String>('name') == 'enabledReview',
    );

    if (hasEnabledReview) {
      AppLog().put('  - 检测到 enabledReview 字段，开始重建表');

      // 重建表（不包含 enabledReview 字段）
      // 注意：使用 CREATE TABLE ... AS SELECT 会丢失索引和主键约束
      // 更好的方式是先创建新表结构，然后复制数据
      await db.customStatement('''
        CREATE TABLE book_sources_new (
          bookSourceUrl TEXT NOT NULL,
          bookSourceName TEXT NOT NULL,
          bookSourceGroup TEXT,
          bookSourceType INTEGER NOT NULL,
          bookUrlPattern TEXT,
          customOrder INTEGER NOT NULL,
          enabled INTEGER NOT NULL,
          enabledExplore INTEGER NOT NULL,
          jsLib TEXT,
          enabledCookieJar INTEGER NOT NULL,
          concurrentRate TEXT,
          header TEXT,
          loginUrl TEXT,
          loginUi TEXT,
          loginCheckJs TEXT,
          coverDecodeJs TEXT,
          bookSourceComment TEXT,
          variableComment TEXT,
          lastUpdateTime INTEGER NOT NULL,
          respondTime INTEGER NOT NULL,
          weight INTEGER NOT NULL,
          exploreUrl TEXT,
          exploreScreen TEXT,
          ruleExplore TEXT,
          searchUrl TEXT,
          ruleSearch TEXT,
          ruleBookInfo TEXT,
          ruleToc TEXT,
          ruleContent TEXT,
          ruleReview TEXT,
          PRIMARY KEY (bookSourceUrl)
        )
      ''');

      await db.customStatement('''
        INSERT INTO book_sources_new 
        SELECT bookSourceUrl, bookSourceName, bookSourceGroup, bookSourceType, bookUrlPattern,
          customOrder, enabled, enabledExplore, jsLib, enabledCookieJar, concurrentRate,
          header, loginUrl, loginUi, loginCheckJs, coverDecodeJs, bookSourceComment,
          variableComment, lastUpdateTime, respondTime, weight, exploreUrl, exploreScreen,
          ruleExplore, searchUrl, ruleSearch, ruleBookInfo, ruleToc, ruleContent, ruleReview
        FROM book_sources
      ''');

      await db.customStatement('DROP TABLE book_sources');
      await db.customStatement(
        'ALTER TABLE book_sources_new RENAME TO book_sources',
      );

      // 重新创建索引（如果原表有索引）
      await db.customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS index_book_sources_url ON book_sources (bookSourceUrl)',
      );

      AppLog().put('  - 表重建完成，enabledReview 字段已删除');
    } else {
      AppLog().put('  - enabledReview 字段不存在，跳过迁移');
    }

    AppLog().put('数据库迁移 64 → 65 完成');
  }

  /// Migration 83 → 84：补齐订阅源/文章缺失字段（对应上游 RssSource / RssArticle）
  ///
  /// - rssSources：startStyle / startHtml / startJs / preloadJs / searchUrl /
  ///   nextContentUrl / type / cacheFirst
  /// - rssArticles：type
  ///
  /// 幂等：只对不存在的列执行 `ADD COLUMN`。
  static Future<void> _migration_83_84(AppDatabase db) async {
    AppLog().put('执行数据库迁移 83 → 84: 补齐 RSS 订阅源/文章字段');

    Future<void> addIfMissing(String table, String column, String ddl) async {
      final columns = await db.customSelect('PRAGMA table_info($table)').get();
      final exists = columns.any((col) => col.read<String>('name') == column);
      if (!exists) {
        await db.customStatement(ddl);
      }
    }

    await addIfMissing(
      'rssSources',
      'startStyle',
      'ALTER TABLE rssSources ADD COLUMN startStyle TEXT',
    );
    await addIfMissing(
      'rssSources',
      'startHtml',
      'ALTER TABLE rssSources ADD COLUMN startHtml TEXT',
    );
    await addIfMissing(
      'rssSources',
      'startJs',
      'ALTER TABLE rssSources ADD COLUMN startJs TEXT',
    );
    await addIfMissing(
      'rssSources',
      'preloadJs',
      'ALTER TABLE rssSources ADD COLUMN preloadJs TEXT',
    );
    await addIfMissing(
      'rssSources',
      'searchUrl',
      'ALTER TABLE rssSources ADD COLUMN searchUrl TEXT',
    );
    await addIfMissing(
      'rssSources',
      'nextContentUrl',
      'ALTER TABLE rssSources ADD COLUMN nextContentUrl TEXT',
    );
    await addIfMissing(
      'rssSources',
      'type',
      'ALTER TABLE rssSources ADD COLUMN type INTEGER NOT NULL DEFAULT 0',
    );
    await addIfMissing(
      'rssSources',
      'cacheFirst',
      'ALTER TABLE rssSources ADD COLUMN cacheFirst INTEGER NOT NULL DEFAULT 0',
    );
    await addIfMissing(
      'rssArticles',
      'type',
      'ALTER TABLE rssArticles ADD COLUMN type INTEGER NOT NULL DEFAULT 0',
    );

    AppLog().put('数据库迁移 83 → 84 完成');
  }

  /// Migration 84 → 85: 修正 rssSources 的列名（camelCase → snake_case）
  ///
  /// 历史迁移用的是 Dart 字段名（`ADD COLUMN cacheFirst ...`），而 Drift
  /// 生成的行映射按 **snake_case** 取值（`data['cache_first']`）：
  ///
  /// - 列名对不上时 `data['cache_first']` 为 null，而 `cacheFirst` 是
  ///   `INTEGER NOT NULL`，`!` 直接抛
  ///   `Null check operator used on a null value`（`$RssSourcesTable.map`）；
  /// - 老数据还留在 camelCase 列里，直接补新列会把用户数据“变没”（例如
  ///   `startHtml` 配置读不出来），所以补列后要把旧列的值搬过来。
  static Future<void> _migration_84_85(AppDatabase db) async {
    AppLog().put('执行数据库迁移 84 → 85: 修正 rssSources 列名');

    final rows = await db.customSelect('PRAGMA table_info(rssSources)').get();
    final existing = rows.map((r) => r.read<String>('name')).toSet();

    Future<void> ensure(String column, String ddl, {String? legacy}) async {
      if (!existing.contains(column)) {
        await db.customStatement(
          'ALTER TABLE rssSources ADD COLUMN $column $ddl',
        );
      }
      if (legacy != null && existing.contains(legacy)) {
        // 旧列有值时覆盖新列（新列此时要么刚建、要么一直是 NULL）
        await db.customStatement(
          'UPDATE rssSources SET $column = $legacy '
          'WHERE $legacy IS NOT NULL',
        );
      }
    }

    // 非空整数列：缺失或为 NULL 都会让行映射崩在 `!` 上
    await ensure(
      'cache_first',
      'INTEGER NOT NULL DEFAULT 0',
      legacy: 'cacheFirst',
    );
    await ensure('enable_js', 'INTEGER NOT NULL DEFAULT 1', legacy: 'enableJs');
    await ensure(
      'load_with_base_url',
      'INTEGER NOT NULL DEFAULT 1',
      legacy: 'loadWithBaseUrl',
    );
    await ensure('type', 'INTEGER NOT NULL DEFAULT 0');
    await ensure(
      'single_url',
      'INTEGER NOT NULL DEFAULT 0',
      legacy: 'singleUrl',
    );
    await ensure(
      'article_style',
      'INTEGER NOT NULL DEFAULT 0',
      legacy: 'articleStyle',
    );
    await ensure(
      'last_update_time',
      'INTEGER NOT NULL DEFAULT 0',
      legacy: 'lastUpdateTime',
    );
    await ensure(
      'custom_order',
      'INTEGER NOT NULL DEFAULT 0',
      legacy: 'customOrder',
    );
    await ensure('enabled', 'INTEGER NOT NULL DEFAULT 0');

    // 可空文本列：同样可能只存在于 camelCase 列中
    await ensure('start_style', 'TEXT', legacy: 'startStyle');
    await ensure('start_html', 'TEXT', legacy: 'startHtml');
    await ensure('start_js', 'TEXT', legacy: 'startJs');
    await ensure('preload_js', 'TEXT', legacy: 'preloadJs');
    await ensure('search_url', 'TEXT', legacy: 'searchUrl');
    await ensure('next_content_url', 'TEXT', legacy: 'nextContentUrl');

    // 兜底：历史脏数据里这些列可能是 NULL（NOT NULL 约束是新加的）
    for (final entry in const {
      'cache_first': '0',
      'enable_js': '1',
      'load_with_base_url': '1',
      'type': '0',
      'single_url': '0',
      'article_style': '0',
      'last_update_time': '0',
      'custom_order': '0',
      'enabled': '0',
    }.entries) {
      await db.customStatement(
        'UPDATE rssSources SET ${entry.key} = ${entry.value} '
        'WHERE ${entry.key} IS NULL',
      );
    }

    AppLog().put('数据库迁移 84 → 85 完成');
  }

  /// 85 → 86：TXT 目录规则补净化脚本，阅读记录补展示元数据
  ///
  /// - `txtTocRules.replacement`：标题净化 JS（对应上游 `TxtTocRule.replacement`）
  /// - `readRecords.display_book_name` / `display_author`：用户手动改的展示名。
  ///   与身份键（book_name/author）分开，改名不会把同一条记录拆成两条
  /// - `readRecords.metadata_edited_at`：编辑时间，恢复/合并时取较新的一侧
  ///
  /// 展示列必须回填，否则老记录在列表里会显示成空书名。
  static Future<void> _migration_85_86(AppDatabase db) async {
    AppLog().put('执行数据库迁移 85 → 86: TXT 目录规则净化脚本 / 阅读记录展示元数据');

    // 解析实际表名。
    //
    // drift 建库用 snake_case（txt_toc_rules / read_records），从 Android 导入的
    // 老库可能仍是 camelCase（txtTocRules / readRecords）。写死一个名字会在另一种
    // 库上直接 `no such table`，让整个升级中断（启动即崩）。表不存在则跳过。
    Future<String?> resolveTable(List<String> candidates) async {
      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            'AND name IN (${List.filled(candidates.length, '?').join(',')})',
            variables: candidates.map(Variable.withString).toList(),
          )
          .get();
      if (rows.isEmpty) return null;
      final found = rows.map((row) => row.read<String>('name')).toSet();
      for (final candidate in candidates) {
        if (found.contains(candidate)) return candidate;
      }
      return null;
    }

    Future<Set<String>> columnsOf(String table) async {
      final rows = await db.customSelect('PRAGMA table_info($table)').get();
      return rows.map((row) => row.read<String>('name')).toSet();
    }

    Future<void> addIfMissing(
      String table,
      String column,
      String ddlType,
    ) async {
      final columns = await columnsOf(table);
      if (columns.contains(column)) return;
      await db.customStatement(
        'ALTER TABLE $table ADD COLUMN $column $ddlType',
      );
    }

    final tocTable = await resolveTable(const ['txt_toc_rules', 'txtTocRules']);
    if (tocTable != null) {
      await addIfMissing(tocTable, 'replacement', "TEXT NOT NULL DEFAULT ''");
    }

    final recordTable = await resolveTable(const [
      'read_records',
      'readRecords',
    ]);
    if (recordTable != null) {
      await addIfMissing(
        recordTable,
        'display_book_name',
        "TEXT NOT NULL DEFAULT ''",
      );
      await addIfMissing(
        recordTable,
        'display_author',
        "TEXT NOT NULL DEFAULT ''",
      );
      await addIfMissing(
        recordTable,
        'metadata_edited_at',
        'INTEGER NOT NULL DEFAULT 0',
      );

      // 回填：书名直接取身份键；作者为空时退回 resolved_author
      // （极老的库没有 resolved_author 列，退回 author 本身）
      final columns = await columnsOf(recordTable);
      final authorExpr = columns.contains('resolved_author')
          ? "CASE WHEN author = '' THEN COALESCE(resolved_author, '') ELSE author END"
          : 'author';
      await db.customStatement(
        'UPDATE $recordTable SET display_book_name = book_name '
        "WHERE display_book_name = ''",
      );
      await db.customStatement(
        'UPDATE $recordTable SET display_author = $authorExpr '
        "WHERE display_author = ''",
      );
    }

    AppLog().put('数据库迁移 85 → 86 完成');
  }

  /// 86 → 87：替换规则新增「作用域：书源」
  ///
  /// 对应原项目 `ReplaceRule.scopeSource`（默认 `false`）。
  /// 导入书源时，只有 `scopeSource = true` 且作用域匹配的规则才会被
  /// 应用到书源 JSON 上做替换（`BookSourceImport.kt` 的
  /// `prepareBookSourceImportCandidate`）。
  static Future<void> _migration_86_87(AppDatabase db) async {
    AppLog().put('执行数据库迁移 86 → 87: 替换规则新增 scope_source');

    // 表名探测：drift 建库是 replace_rules，Android 导入的老库可能是 replaceRules
    Future<String?> resolveTable(List<String> candidates) async {
      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            'AND name IN (${List.filled(candidates.length, '?').join(',')})',
            variables: candidates.map(Variable.withString).toList(),
          )
          .get();
      if (rows.isEmpty) return null;
      final found = rows.map((row) => row.read<String>('name')).toSet();
      for (final candidate in candidates) {
        if (found.contains(candidate)) return candidate;
      }
      return null;
    }

    final table = await resolveTable(['replace_rules', 'replaceRules']);
    if (table == null) {
      AppLog().put('数据库迁移 86 → 87: 未找到替换规则表，跳过');
      return;
    }

    // 列已存在则跳过（同一迁移被重复执行时保持幂等）
    final columns = await db.customSelect('PRAGMA table_info($table)').get();
    final exists = columns.any(
      (row) => row.read<String>('name') == 'scope_source',
    );
    if (exists) {
      AppLog().put('数据库迁移 86 → 87: scope_source 已存在，跳过');
      return;
    }

    await db.customStatement(
      'ALTER TABLE $table ADD COLUMN scope_source INTEGER NOT NULL DEFAULT 0',
    );
    AppLog().put('数据库迁移 86 → 87 完成');
  }

  /// Migration 87 → 88: 补齐上游实体里有、本端此前缺失的持久化字段
  ///
  /// 这些列在导入上游备份/恢复时会用到；缺列会让 `fromJson` 后的字段无处可写，
  /// 造成「恢复后分卷位置/章节配图/RSS 开关全部丢失」。
  ///
  /// - books：persisted_cover_url / dur_volume_index / chapter_in_volume_index
  /// - chapters：img_url
  /// - rssSources：preload / enable_read_record / show_web_log
  /// - rssArticles：dur_pos
  /// - book_groups：only_update_read
  static Future<void> _migration_87_88(AppDatabase db) async {
    AppLog().put('执行数据库迁移 87 → 88: 补齐缺失的实体字段');

    // 表名探测：drift 建库是 snake_case，Android 导入的老库可能是 camelCase
    Future<String?> resolveTable(List<String> candidates) async {
      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            'AND name IN (${List.filled(candidates.length, '?').join(',')})',
            variables: candidates.map(Variable.withString).toList(),
          )
          .get();
      if (rows.isEmpty) return null;
      final found = rows.map((row) => row.read<String>('name')).toSet();
      for (final candidate in candidates) {
        if (found.contains(candidate)) return candidate;
      }
      return null;
    }

    Future<void> addColumn(
      List<String> tableCandidates,
      String column,
      String ddl,
    ) async {
      final table = await resolveTable(tableCandidates);
      if (table == null) {
        AppLog().put('数据库迁移 87 → 88: 未找到表 $tableCandidates，跳过 $column');
        return;
      }
      // 幂等：列已存在就跳过
      final columns = await db.customSelect('PRAGMA table_info($table)').get();
      final exists = columns.any((row) => row.read<String>('name') == column);
      if (exists) return;
      await db.customStatement('ALTER TABLE $table ADD COLUMN $ddl');
    }

    await addColumn(
      ['books'],
      'persisted_cover_url',
      'persisted_cover_url TEXT',
    );
    await addColumn(
      ['books'],
      'dur_volume_index',
      'dur_volume_index INTEGER NOT NULL DEFAULT 0',
    );
    await addColumn(
      ['books'],
      'chapter_in_volume_index',
      'chapter_in_volume_index INTEGER NOT NULL DEFAULT 0',
    );
    await addColumn(['chapters'], 'img_url', 'img_url TEXT');
    await addColumn(
      ['rssSources', 'rss_sources'],
      'preload',
      'preload INTEGER NOT NULL DEFAULT 0',
    );
    await addColumn(
      ['rssSources', 'rss_sources'],
      'enable_read_record',
      'enable_read_record INTEGER NOT NULL DEFAULT 1',
    );
    await addColumn(
      ['rssSources', 'rss_sources'],
      'show_web_log',
      'show_web_log INTEGER NOT NULL DEFAULT 0',
    );
    await addColumn(
      ['rssArticles', 'rss_articles'],
      'dur_pos',
      'dur_pos INTEGER NOT NULL DEFAULT 0',
    );
    await addColumn(
      ['book_groups'],
      'only_update_read',
      'only_update_read INTEGER NOT NULL DEFAULT 0',
    );
  }

  /// Migration 88 → 89: 书源表新增 event_listener / custom_button
  ///
  /// 对应上游 BookSource.kt:101-103 的两个开关。导入书源时缺列会让
  /// `fromJson` 读到的值无处可写，导出/分享时又静默丢失。
  static Future<void> _migration_88_89(AppDatabase db) async {
    AppLog().put('执行数据库迁移 88 → 89: 书源新增事件监听/自定义按钮字段');

    Future<void> addColumn(String column) async {
      // drift 建库是 snake_case，Android 导入的老库可能是 camelCase
      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name IN ('book_sources', 'bookSources')",
          )
          .get();
      if (rows.isEmpty) {
        AppLog().put('数据库迁移 88 → 89: 未找到书源表，跳过');
        return;
      }
      final found = rows.map((row) => row.read<String>('name')).toSet();
      final table = found.contains('book_sources')
          ? 'book_sources'
          : (found.contains('bookSources') ? 'bookSources' : null);
      if (table == null) return;

      final columns = await db.customSelect('PRAGMA table_info($table)').get();
      final exists = columns.any((row) => row.read<String>('name') == column);
      if (exists) return;
      await db.customStatement(
        'ALTER TABLE $table ADD COLUMN $column INTEGER NOT NULL DEFAULT 0',
      );
    }

    await addColumn('event_listener');
    await addColumn('custom_button');
    AppLog().put('数据库迁移 88 → 89 完成');
  }

  /// Migration 89 → 90: 新增书籍备忘录表
  ///
  /// 对应原项目 `BookMemo.kt` 的 `@Entity(tableName = "book_memos")`
  /// 与 `DatabaseMigrations.kt:71` 的建表语句。
  ///
  /// 旧库（88 及以前）没有这张表，升级后 DAO 查询会直接报
  /// "no such table: book_memos"，所以必须建表。
  static Future<void> _migration_89_90(AppDatabase db) async {
    AppLog().put('执行数据库迁移 89 → 90: 新增书籍备忘录表');

    // 幂等：表已存在（重复执行迁移、或从含该表的库升级）时跳过
    final existing = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name IN ('book_memos', 'bookMemos')",
        )
        .get();
    if (existing.isNotEmpty) {
      AppLog().put('数据库迁移 89 → 90: book_memos 已存在，跳过');
      return;
    }

    // 列名跟随本端 drift snake_case 约定（备份导出走 JSON）
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS book_memos (
        book_url TEXT NOT NULL,
        content TEXT NOT NULL DEFAULT '',
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (book_url)
      )
    ''');
    AppLog().put('数据库迁移 89 → 90 完成');
  }

  /// Migration 90 → 91: RSS 实体字段补齐（对齐上游 RssReadRecord/RssStar/RuleSub）
  ///
  /// 上游这几张表比本端多若干列：阅读记录缺 origin/sort/image/type/durPos/pubDate，
  /// 收藏缺 type/durPos，规则订阅缺 updateInterval/silentUpdate/js/showRule/sourceUrl。
  /// 缺列会导致「记录无法按源筛选 / 清空误删其它源」「订阅自动更新配置存不下」。
  static Future<void> _migration_90_91(AppDatabase db) async {
    AppLog().put('执行数据库迁移 90 → 91: 补齐 RSS 实体字段');

    Future<void> addColumn(String table, String name, String definition) async {
      final rows = await db.customSelect("PRAGMA table_info('$table')").get();
      final exists = rows.any((row) => row.data['name'] == name);
      if (exists) return;
      await db.customStatement(
        'ALTER TABLE $table ADD COLUMN $name $definition',
      );
    }

    // rssReadRecords（drift 生成列名 snake_case）
    await addColumn('rssReadRecords', 'origin', "TEXT NOT NULL DEFAULT ''");
    await addColumn('rssReadRecords', 'sort', "TEXT NOT NULL DEFAULT ''");
    await addColumn('rssReadRecords', 'image', 'TEXT NULL');
    await addColumn('rssReadRecords', 'type', 'INTEGER NOT NULL DEFAULT 0');
    await addColumn('rssReadRecords', 'dur_pos', 'INTEGER NOT NULL DEFAULT 0');
    await addColumn('rssReadRecords', 'pub_date', 'TEXT NULL');

    // rssStars
    await addColumn('rssStars', 'type', 'INTEGER NOT NULL DEFAULT 0');
    await addColumn('rssStars', 'dur_pos', 'INTEGER NOT NULL DEFAULT 0');

    // ruleSubs
    // drift 为 RuleSubs 生成的表名是 snake_case：rule_subs
    await addColumn(
      'rule_subs',
      'update_interval',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await addColumn('rule_subs', 'silent_update', 'INTEGER NOT NULL DEFAULT 0');
    await addColumn('rule_subs', 'js', "TEXT NOT NULL DEFAULT ''");
    await addColumn('rule_subs', 'show_rule', 'TEXT NULL');
    await addColumn('rule_subs', 'source_url', "TEXT NOT NULL DEFAULT ''");

    AppLog().put('数据库迁移 90 → 91 完成');
  }

  /// 91 → 92：新建书源校验状态表（上游 book_source_check_states）
  ///
  /// 上游用这张表存 revision（乐观锁）、sourceRevision（规则指纹）、
  /// checkedAt、detail；本端此前只用 cache 模拟，缺 revision。
  static Future<void> _migration_91_92(AppDatabase db) async {
    AppLog().put('执行数据库迁移 91 → 92: 新建书源校验状态表');
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS book_source_check_states (
        book_source_url TEXT NOT NULL PRIMARY KEY,
        revision TEXT NOT NULL DEFAULT '',
        source_revision TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'NEEDS_CHECK',
        checked_at INTEGER NOT NULL DEFAULT 0,
        detail TEXT NOT NULL DEFAULT ''
      )
    ''');
    AppLog().put('数据库迁移 91 → 92 完成');
  }

  /// 92 → 93：RSS 文章主键从 (origin, link) 扩展为 (origin, link, sort)。
  ///
  /// 对齐上游 Migration_80_81：同一订阅源下同一 link 可以属于不同 sort，
  /// 旧主键会互相覆盖；必须重建表并搬运数据。
  static Future<void> _migration_92_93(AppDatabase db) async {
    AppLog().put('执行数据库迁移 92 → 93: 重建 rssArticles 复合主键');
    await db.customStatement(
      'CREATE TABLE IF NOT EXISTS rssArticles_new ('
      'origin TEXT NOT NULL DEFAULT \'\', '
      'sort TEXT NOT NULL DEFAULT \'\', '
      'title TEXT NOT NULL DEFAULT \'\', '
      '"order" INTEGER NOT NULL DEFAULT 0, '
      'link TEXT NOT NULL DEFAULT \'\', '
      'pub_date TEXT, '
      'description TEXT, '
      'content TEXT, '
      'image TEXT, '
      'type INTEGER NOT NULL DEFAULT 0, '
      '"group" TEXT NOT NULL DEFAULT \'默认分组\', '
      'read INTEGER NOT NULL DEFAULT 0, '
      'variable TEXT, '
      'dur_pos INTEGER NOT NULL DEFAULT 0, '
      'PRIMARY KEY (origin, link, sort))',
    );
    await db.customStatement(
      'INSERT OR REPLACE INTO rssArticles_new '
      '(origin, sort, title, "order", link, pub_date, description, content, '
      'image, type, "group", read, variable, dur_pos) '
      'SELECT origin, sort, title, "order", link, pub_date, description, content, '
      'image, type, "group", read, variable, dur_pos FROM rssArticles',
    );
    await db.customStatement('DROP TABLE rssArticles');
    await db.customStatement(
      'ALTER TABLE rssArticles_new RENAME TO rssArticles',
    );
    await db.customStatement(
      'CREATE INDEX index_rss_articles_origin_sort_order '
      'ON rssArticles (origin, sort, "order")',
    );
    AppLog().put('数据库迁移 92 → 93 完成');
  }

  /// 93 → 94：补齐上游已有的历史数据回填与阅读记录展示索引。
  static Future<void> _migration_93_94(AppDatabase db) async {
    AppLog().put('执行数据库迁移 93 → 94: 回填历史数据与补索引');

    // 上游 Migration_96_97：旧标注只存书名/作者，回填 bookUrl/chapterUrl。
    await db.customStatement(
      'UPDATE highlights SET book_url = COALESCE(('
      'SELECT books.book_url FROM books '
      'WHERE books.name = highlights.book_name '
      'AND books.author = highlights.book_author LIMIT 1), \'\') '
      "WHERE book_url = ''",
    );
    await db.customStatement(
      'UPDATE highlights SET chapter_url = COALESCE(('
      'SELECT chapters.url FROM chapters '
      'WHERE chapters.book_url = highlights.book_url '
      'AND chapters."index" = highlights.chapter_index '
      'AND chapters.title = highlights.chapter_name LIMIT 1), \'\') '
      "WHERE chapter_url = ''",
    );

    // 上游 Migration_98_99：书名在书架中唯一对应作者时回填阅读记录作者。
    await db.customStatement(
      'UPDATE read_records SET author = ('
      'SELECT MAX(books.author) FROM books '
      'WHERE books.name = read_records.book_name '
      'AND (books.type & ${BookType.notShelf}) = 0) '
      "WHERE author = '' AND ("
      'SELECT COUNT(DISTINCT books.author) FROM books '
      'WHERE books.name = read_records.book_name '
      'AND (books.type & ${BookType.notShelf}) = 0) = 1',
    );

    // 上游 Migration_101_102：旧版 customCoverUrl 实际上已经是持久化封面路径。
    final legacyCovers = await db
        .customSelect(
          'SELECT book_url, custom_cover_url FROM books '
          'WHERE custom_cover_url IS NOT NULL',
        )
        .get();
    final legacyName = RegExp(r'^[0-9a-fA-F]{32}\.cover$');
    for (final row in legacyCovers) {
      final url = row.read<String>('book_url');
      final cover = row.read<String?>('custom_cover_url');
      if (cover == null || !FileUtils.isAbsolutePath(cover)) continue;
      final segments = cover.replaceAll(r'\', '/').split('/');
      if (segments.length < 2 ||
          segments[segments.length - 2] != 'covers' ||
          !legacyName.hasMatch(segments.last)) {
        continue;
      }
      final escapedUrl = url.replaceAll("'", "''");
      final escapedCover = cover.replaceAll("'", "''");
      await db.customStatement(
        "UPDATE books SET persisted_cover_url = '$escapedCover', "
        "custom_cover_url = NULL WHERE book_url = '$escapedUrl' "
        "AND custom_cover_url IS '$escapedCover' "
        'AND persisted_cover_url IS NULL',
      );
    }

    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS index_read_records_snapshot_order '
      'ON read_records (book_name, last_read, device_id, author)',
    );
    AppLog().put('数据库迁移 93 → 94 完成');
  }
}
