import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 数据库迁移类 - 完整对应原 Android 项目的 DatabaseMigrations.kt
///
/// 包含：
/// 1. 33个手动迁移（version 10 → 43）
/// 2. 2个自动迁移逻辑（54→55, 64→65）
class DatabaseMigrations {
  /// 执行单个版本迁移
  static Future<void> migrate(
    Database db,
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

      default:
        // 未知版本，跳过
        break;
    }
  }

  // ==================== 手动迁移实现（10 → 43）====================

  /// Migration 10 → 11: 重建 txtTocRules 表
  static Future<void> _migration_10_11(Database db) async {
    await db.execute('DROP TABLE IF EXISTS txtTocRules');
    await db.execute('''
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
  static Future<void> _migration_11_12(Database db) async {
    await db.execute('ALTER TABLE rssSources ADD COLUMN style TEXT');
  }

  /// Migration 12 → 13: rssSources 添加 articleStyle 字段
  static Future<void> _migration_12_13(Database db) async {
    await db.execute(
      'ALTER TABLE rssSources ADD COLUMN articleStyle INTEGER NOT NULL DEFAULT 0',
    );
  }

  /// Migration 13 → 14: 重建 books 表（添加多个字段）
  static Future<void> _migration_13_14(Database db) async {
    await db.execute('''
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
    await db.execute('INSERT INTO books_new SELECT * FROM books');
    await db.execute('DROP TABLE books');
    await db.execute('ALTER TABLE books_new RENAME TO books');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_books_name_author ON books (name, author)',
    );
  }

  /// Migration 14 → 15: bookmarks 添加 bookAuthor 字段
  static Future<void> _migration_14_15(Database db) async {
    await db.execute(
      'ALTER TABLE bookmarks ADD COLUMN bookAuthor TEXT NOT NULL DEFAULT \'\'',
    );
  }

  /// Migration 15 → 17: 创建 readRecord 表
  static Future<void> _migration_15_17(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS readRecord (
        bookName TEXT NOT NULL,
        readTime INTEGER NOT NULL,
        PRIMARY KEY (bookName)
      )
    ''');
  }

  /// Migration 17 → 18: 创建 httpTTS 表
  static Future<void> _migration_17_18(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS httpTTS (
        id INTEGER NOT NULL,
        name TEXT NOT NULL,
        url TEXT NOT NULL,
        PRIMARY KEY (id)
      )
    ''');
  }

  /// Migration 18 → 19: 重建 readRecord 表（添加 androidId）
  static Future<void> _migration_18_19(Database db) async {
    // Flutter 优化实现：使用空字符串作为 androidId
    // 原项目使用 Android 系统的 Settings.Secure.ANDROID_ID
    const androidId = '';

    await db.execute('''
      CREATE TABLE IF NOT EXISTS readRecordNew (
        androidId TEXT NOT NULL,
        bookName TEXT NOT NULL,
        readTime INTEGER NOT NULL,
        PRIMARY KEY (androidId, bookName)
      )
    ''');
    await db.execute(
      "INSERT INTO readRecordNew(androidId, bookName, readTime) SELECT '$androidId' as androidId, bookName, readTime FROM readRecord",
    );
    await db.execute('DROP TABLE readRecord');
    await db.execute('ALTER TABLE readRecordNew RENAME TO readRecord');
  }

  /// Migration 19 → 20: bookSources 添加 bookSourceComment 字段
  static Future<void> _migration_19_20(Database db) async {
    await db.execute(
      'ALTER TABLE bookSources ADD COLUMN bookSourceComment TEXT',
    );
  }

  /// Migration 20 → 21: bookGroups 添加 show 字段
  static Future<void> _migration_20_21(Database db) async {
    await db.execute(
      'ALTER TABLE bookGroups ADD COLUMN show INTEGER NOT NULL DEFAULT 1',
    );
  }

  /// Migration 21 → 22: 重建 books 表（添加 readConfig 字段）
  static Future<void> _migration_21_22(Database db) async {
    await db.execute('''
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
    await db.execute('''
      INSERT INTO books_new SELECT 
        bookUrl, tocUrl, origin, originName, name, author, kind, customTag, coverUrl,
        customCoverUrl, intro, customIntro, charset, type, `group`, latestChapterTitle, latestChapterTime, lastCheckTime,
        lastCheckCount, totalChapterNum, durChapterTitle, durChapterIndex, durChapterPos, durChapterTime, wordCount, canUpdate,
        `order`, originOrder, variable, NULL
      FROM books
    ''');
    await db.execute('DROP TABLE books');
    await db.execute('ALTER TABLE books_new RENAME TO books');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_books_name_author ON books (name, author)',
    );
  }

  /// Migration 22 → 23: chapters 添加 baseUrl 字段
  static Future<void> _migration_22_23(Database db) async {
    await db.execute(
      'ALTER TABLE chapters ADD COLUMN baseUrl TEXT NOT NULL DEFAULT \'\'',
    );
  }

  /// Migration 23 → 24: 创建 caches 表
  static Future<void> _migration_23_24(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS caches (
        key TEXT NOT NULL,
        value TEXT,
        deadline INTEGER NOT NULL,
        PRIMARY KEY (key)
      )
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_caches_key ON caches (key)',
    );
  }

  /// Migration 24 → 25: 创建 sourceSubs 表
  static Future<void> _migration_24_25(Database db) async {
    await db.execute('''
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
  static Future<void> _migration_25_26(Database db) async {
    await db.execute('''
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
    await db.execute('INSERT INTO ruleSubs SELECT *, 0, 0 FROM sourceSubs');
    await db.execute('DROP TABLE sourceSubs');
  }

  /// Migration 26 → 27: rssSources 添加 singleUrl，重建 bookmarks 表
  static Future<void> _migration_26_27(Database db) async {
    await db.execute(
      'ALTER TABLE rssSources ADD COLUMN singleUrl INTEGER NOT NULL DEFAULT 0',
    );

    await db.execute('''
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
    await db.execute('''
      INSERT INTO bookmarks1 
      SELECT time, bookUrl, bookName, bookAuthor, chapterIndex, pageIndex, chapterName, '', content 
      FROM bookmarks
    ''');
    await db.execute('DROP TABLE bookmarks');
    await db.execute('ALTER TABLE bookmarks1 RENAME TO bookmarks');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_bookmarks_time ON bookmarks (time)',
    );
  }

  /// Migration 27 → 28: rssArticles 和 rssStars 添加 variable 字段
  static Future<void> _migration_27_28(Database db) async {
    await db.execute('ALTER TABLE rssArticles ADD COLUMN variable TEXT');
    await db.execute('ALTER TABLE rssStars ADD COLUMN variable TEXT');
  }

  /// Migration 28 → 29: rssSources 添加 sourceComment 字段
  static Future<void> _migration_28_29(Database db) async {
    await db.execute('ALTER TABLE rssSources ADD COLUMN sourceComment TEXT');
  }

  /// Migration 29 → 30: chapters 添加 fragmentId，创建 epubChapters 表
  static Future<void> _migration_29_30(Database db) async {
    await db.execute('ALTER TABLE chapters ADD COLUMN startFragmentId TEXT');
    await db.execute('ALTER TABLE chapters ADD COLUMN endFragmentId TEXT');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS epubChapters (
        bookUrl TEXT NOT NULL,
        href TEXT NOT NULL,
        parentHref TEXT,
        PRIMARY KEY (bookUrl, href),
        FOREIGN KEY (bookUrl) REFERENCES books (bookUrl) ON DELETE NO ACTION ON UPDATE NO ACTION
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS index_epubChapters_bookUrl ON epubChapters (bookUrl)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_epubChapters_bookUrl_href ON epubChapters (bookUrl, href)',
    );
  }

  /// Migration 30 → 31: 重命名 readRecord 字段 androidId → deviceId
  static Future<void> _migration_30_31(Database db) async {
    await db.execute('ALTER TABLE readRecord RENAME TO readRecord1');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS readRecord (
        deviceId TEXT NOT NULL,
        bookName TEXT NOT NULL,
        readTime INTEGER NOT NULL,
        PRIMARY KEY (deviceId, bookName)
      )
    ''');
    await db.execute(
      'INSERT INTO readRecord (deviceId, bookName, readTime) SELECT androidId, bookName, readTime FROM readRecord1',
    );
  }

  /// Migration 31 → 32: 删除 epubChapters 表
  static Future<void> _migration_31_32(Database db) async {
    await db.execute('DROP TABLE IF EXISTS epubChapters');
  }

  /// Migration 32 → 33: 重建 bookmarks 表（移除 bookUrl，添加索引）
  static Future<void> _migration_32_33(Database db) async {
    await db.execute('ALTER TABLE bookmarks RENAME TO bookmarks_old');
    await db.execute('''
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
    await db.execute(
      'CREATE INDEX IF NOT EXISTS index_bookmarks_bookName_bookAuthor ON bookmarks (bookName, bookAuthor)',
    );
    await db.execute('''
      INSERT INTO bookmarks (time, bookName, bookAuthor, chapterIndex, chapterPos, chapterName, bookText, content)
      SELECT time, IFNULL(b.name, bookName) bookName, IFNULL(b.author, bookAuthor) bookAuthor,
        chapterIndex, chapterPos, chapterName, bookText, content FROM bookmarks_old o
      LEFT JOIN books b ON o.bookUrl = b.bookUrl
    ''');
  }

  /// Migration 33 → 34: bookGroups 添加 cover 字段
  static Future<void> _migration_33_34(Database db) async {
    await db.execute('ALTER TABLE bookGroups ADD COLUMN cover TEXT');
  }

  /// Migration 34 → 35: bookSources 添加 concurrentRate 字段
  static Future<void> _migration_34_35(Database db) async {
    await db.execute('ALTER TABLE bookSources ADD COLUMN concurrentRate TEXT');
  }

  /// Migration 35 → 36: bookSources 添加 loginUi 和 loginCheckJs 字段
  static Future<void> _migration_35_36(Database db) async {
    await db.execute('ALTER TABLE bookSources ADD COLUMN loginUi TEXT');
    await db.execute('ALTER TABLE bookSources ADD COLUMN loginCheckJs TEXT');
  }

  /// Migration 36 → 37: rssSources 添加登录相关字段
  static Future<void> _migration_36_37(Database db) async {
    await db.execute('ALTER TABLE rssSources ADD COLUMN loginUrl TEXT');
    await db.execute('ALTER TABLE rssSources ADD COLUMN loginUi TEXT');
    await db.execute('ALTER TABLE rssSources ADD COLUMN loginCheckJs TEXT');
  }

  /// Migration 37 → 38: bookSources 添加 respondTime 字段
  static Future<void> _migration_37_38(Database db) async {
    await db.execute(
      'ALTER TABLE bookSources ADD COLUMN respondTime INTEGER NOT NULL DEFAULT 180000',
    );
  }

  /// Migration 38 → 39: rssSources 添加 concurrentRate 字段
  static Future<void> _migration_38_39(Database db) async {
    await db.execute('ALTER TABLE rssSources ADD COLUMN concurrentRate TEXT');
  }

  /// Migration 39 → 40: chapters 添加 isVip 和 isPay 字段
  static Future<void> _migration_39_40(Database db) async {
    await db.execute(
      'ALTER TABLE chapters ADD COLUMN isVip INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'ALTER TABLE chapters ADD COLUMN isPay INTEGER NOT NULL DEFAULT 0',
    );
  }

  /// Migration 40 → 41: httpTTS 添加登录和配置字段
  static Future<void> _migration_40_41(Database db) async {
    await db.execute('ALTER TABLE httpTTS ADD COLUMN loginUrl TEXT');
    await db.execute('ALTER TABLE httpTTS ADD COLUMN loginUi TEXT');
    await db.execute('ALTER TABLE httpTTS ADD COLUMN loginCheckJs TEXT');
    await db.execute('ALTER TABLE httpTTS ADD COLUMN header TEXT');
    await db.execute('ALTER TABLE httpTTS ADD COLUMN concurrentRate TEXT');
  }

  /// Migration 41 → 42: httpTTS 添加 contentType 字段
  static Future<void> _migration_41_42(Database db) async {
    await db.execute('ALTER TABLE httpTTS ADD COLUMN contentType TEXT');
  }

  /// Migration 42 → 43: chapters 添加 isVolume 字段
  static Future<void> _migration_42_43(Database db) async {
    await db.execute(
      'ALTER TABLE chapters ADD COLUMN isVolume INTEGER NOT NULL DEFAULT 0',
    );
  }

  // ==================== 自动迁移实现（43 → 75）====================

  /// Migration 54 → 55: 更新 books 表 type 字段（对应 Migration_54_55）
  ///
  /// 将 BookSourceType 转换为 BookType：
  /// - audio → BookType.audio
  /// - image → BookType.image
  /// - file → BookType.webFile
  /// - default → BookType.text
  /// - 标记本地书籍（local/webDav）
  static Future<void> _migration_54_55(Database db) async {
    // 更新音频类型
    await db.execute(
      'UPDATE books SET type = 2 WHERE type = 2',
    ); // BookType.audio

    // 更新图片类型
    await db.execute(
      'UPDATE books SET type = 4 WHERE type = 3',
    ); // BookType.image

    // 更新网络文件类型
    await db.execute(
      'UPDATE books SET type = 8 WHERE type = 4',
    ); // BookType.webFile

    // 更新默认文本类型
    await db.execute(
      'UPDATE books SET type = 0 WHERE type = 0',
    ); // BookType.text

    // 标记本地书籍（origin 以 local: 或 webdav: 开头）
    await db.execute(
      "UPDATE books SET type = type | 1 WHERE origin LIKE 'local:%' OR origin LIKE 'webdav:%'",
    ); // BookType.local = 1
  }

  /// Migration 64 → 65: 删除 bookSources 表的 enabledReview 字段（对应 Migration_64_65）
  ///
  /// 注意：SQLite 不支持直接删除列，需要重建表
  static Future<void> _migration_64_65(Database db) async {
    // 检查 enabledReview 字段是否存在
    final columns = await db.rawQuery('PRAGMA table_info(bookSources)');
    final hasEnabledReview = columns.any(
      (col) => col['name'] == 'enabledReview',
    );

    if (hasEnabledReview) {
      // 重建表（不包含 enabledReview 字段）
      await db.execute('''
        CREATE TABLE bookSources_new AS 
        SELECT bookSourceUrl, bookSourceName, bookSourceGroup, bookSourceType, bookUrlPattern,
          customOrder, enabled, enabledExplore, jsLib, enabledCookieJar, concurrentRate,
          header, loginUrl, loginUi, loginCheckJs, coverDecodeJs, bookSourceComment,
          variableComment, lastUpdateTime, respondTime, weight, exploreUrl, exploreScreen,
          ruleExplore, searchUrl, ruleSearch, ruleBookInfo, ruleToc, ruleContent, ruleReview
        FROM bookSources
      ''');
      await db.execute('DROP TABLE bookSources');
      await db.execute('ALTER TABLE bookSources_new RENAME TO bookSources');
    }
  }
}
