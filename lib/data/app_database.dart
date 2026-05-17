import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'database_migrations.dart';
import 'entities/keyboard_assist.dart';
import 'dao/keyboard_assists_dao.dart';

// 导入所有 DAO（用于 appDb 全局对象）
import 'dao/book_chapter_dao.dart';
import 'dao/book_dao.dart';
import 'dao/book_group_dao.dart';
import 'dao/book_source_dao.dart';
import 'dao/bookmark_dao.dart';
import 'dao/cache_dao.dart';
import 'dao/cookie_dao.dart';
import 'dao/dict_rule_dao.dart';
import 'dao/http_tts_dao.dart';
import 'dao/read_record_dao.dart';
import 'dao/replace_rule_dao.dart';
import 'dao/rss_article_dao.dart';
import 'dao/rss_read_record_dao.dart';
import 'dao/rss_source_dao.dart';
import 'dao/rss_star_dao.dart';
import 'dao/rule_sub_dao.dart';
import 'dao/search_book_dao.dart';
import 'dao/search_keyword_dao.dart';
import 'dao/server_dao.dart';
import 'dao/txt_toc_rule_dao.dart';

/// 数据库类 - 完整对应原 Android 项目的 AppDatabase.kt
///
/// 功能包括：
/// 1. 数据库配置（version 75）
/// 2. 21个表的创建
/// 3. 数据库回调（onCreate/onOpen）
///
/// 注意：迁移逻辑已分离到 database_migrations.dart
class AppDatabase {
  // ==================== 常量（对应原项目 companion object）====================

  /// 数据库名称
  static const String DATABASE_NAME = 'legado.db';

  /// 书籍表名
  static const String BOOK_TABLE_NAME = 'books';

  /// 书源表名
  static const String BOOK_SOURCE_TABLE_NAME = 'bookSources';

  /// RSS源表名
  static const String RSS_SOURCE_TABLE_NAME = 'rssSources';

  // ==================== 实例变量 ====================
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;

  // 数据库版本（与原项目完全对齐）
  static const int dbVersion = 75;

  // ==================== 数据库监听器（对应原项目 Room Flow）====================
  /// 表监听器映射表
  static final Map<String, StreamController<void>> _tableWatchers = {};

  /// 监听指定表的变化
  ///
  /// 使用方式：
  /// ```dart
  /// await for (final _ in AppDatabase.watchTable('books')) {
  ///   final books = await bookDao.getAll();
  ///   // 更新 UI
  /// }
  /// ```
  static Stream<void> watchTable(String tableName) {
    if (!_tableWatchers.containsKey(tableName)) {
      _tableWatchers[tableName] = StreamController<void>.broadcast();
    }
    return _tableWatchers[tableName]!.stream;
  }

  /// 通知指定表已变化
  ///
  /// 在所有 insert/update/delete 操作后调用
  static void notifyTableChanged(String tableName) {
    if (_tableWatchers.containsKey(tableName)) {
      _tableWatchers[tableName]!.add(null);
    }
  }

  /// 关闭所有监听器（应用退出时调用）
  static void disposeWatchers() {
    for (final controller in _tableWatchers.values) {
      controller.close();
    }
    _tableWatchers.clear();
  }

  AppDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    // Windows/Linux/Mac 使用 FFI
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppDatabase.DATABASE_NAME);

    return await openDatabase(
      path,
      version: dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: _onConfigure,
      onOpen: _onOpen,
    );
  }

  /// 配置数据库（启用外键等）- 对应原项目的 onConfigure
  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
    await db.execute('PRAGMA journal_mode = WAL');
  }

  /// 数据库创建回调 - 对应原项目的 onCreate
  /// 注意：原项目在 onCreate 中设置 Locale（Android API 23+），Flutter 跨平台不需要此功能
  Future<void> _onCreate(Database db, int version) async {
    // 创建所有表（version 75 的最新结构）
    await _createAllTables(db);

    // 插入默认数据
    await _insertDefaultData(db);
  }

  /// 创建所有表 - 对应 version 75 的数据库结构
  Future<void> _createAllTables(Database db) async {
    // 1. 书籍表 books
    await db.execute('''
      CREATE TABLE books (
        bookUrl TEXT PRIMARY KEY,
        tocUrl TEXT DEFAULT '',
        origin TEXT DEFAULT '',
        originName TEXT DEFAULT '',
        name TEXT DEFAULT '',
        author TEXT DEFAULT '',
        kind TEXT,
        customTag TEXT,
        coverUrl TEXT,
        customCoverUrl TEXT,
        intro TEXT,
        customIntro TEXT,
        charset TEXT,
        type INTEGER DEFAULT 0,
        `group` INTEGER DEFAULT 0,
        latestChapterTitle TEXT,
        latestChapterTime INTEGER DEFAULT 0,
        lastCheckTime INTEGER DEFAULT 0,
        lastCheckCount INTEGER DEFAULT 0,
        totalChapterNum INTEGER DEFAULT 0,
        durChapterTitle TEXT,
        durChapterIndex INTEGER DEFAULT 0,
        durChapterPos INTEGER DEFAULT 0,
        durChapterTime INTEGER DEFAULT 0,
        wordCount TEXT,
        canUpdate INTEGER DEFAULT 1,
        `order` INTEGER DEFAULT 0,
        originOrder INTEGER DEFAULT 0,
        variable TEXT,
        readConfig TEXT,
        syncTime INTEGER DEFAULT 0
      )
    ''');

    // 2. 书源表 bookSources
    await db.execute('''
      CREATE TABLE bookSources (
        bookSourceUrl TEXT PRIMARY KEY,
        bookSourceName TEXT DEFAULT '',
        bookSourceGroup TEXT,
        bookSourceType INTEGER DEFAULT 0,
        bookUrlPattern TEXT,
        customOrder INTEGER DEFAULT 0,
        enabled INTEGER DEFAULT 1,
        enabledExplore INTEGER DEFAULT 1,
        jsLib TEXT,
        enabledCookieJar INTEGER DEFAULT 0,
        concurrentRate TEXT DEFAULT '0',
        header TEXT,
        loginUrl TEXT,
        loginUi TEXT,
        loginCheckJs TEXT,
        coverDecodeJs TEXT,
        bookSourceComment TEXT,
        variableComment TEXT,
        lastUpdateTime INTEGER DEFAULT 0,
        respondTime INTEGER DEFAULT 180000,
        weight INTEGER DEFAULT 0,
        exploreUrl TEXT,
        exploreScreen TEXT,
        ruleExplore TEXT,
        searchUrl TEXT,
        ruleSearch TEXT,
        ruleBookInfo TEXT,
        ruleToc TEXT,
        ruleContent TEXT,
        ruleReview TEXT
      )
    ''');

    // 3. 章节表 chapters
    await db.execute('''
      CREATE TABLE chapters (
        url TEXT PRIMARY KEY,
        bookUrl TEXT NOT NULL,
        title TEXT DEFAULT '',
        isVolume INTEGER DEFAULT 0,
        `index` INTEGER DEFAULT 0,
        resourceUrl TEXT,
        tag TEXT,
        start INTEGER DEFAULT 0,
        end INTEGER DEFAULT 0,
        variable TEXT,
        startFragmentId TEXT,
        endFragmentId TEXT,
        startFragmentIndex INTEGER DEFAULT 0,
        endFragmentIndex INTEGER DEFAULT 0,
        wordCount TEXT,
        isVip INTEGER DEFAULT 0,
        isPay INTEGER DEFAULT 0,
        baseUrl TEXT DEFAULT '',
        FOREIGN KEY (bookUrl) REFERENCES books (bookUrl) ON DELETE CASCADE
      )
    ''');

    // 4. 书签表 bookmarks
    await db.execute('''
      CREATE TABLE bookmarks (
        time INTEGER PRIMARY KEY,
        bookName TEXT DEFAULT '',
        bookAuthor TEXT DEFAULT '',
        chapterIndex INTEGER DEFAULT 0,
        chapterPos INTEGER DEFAULT 0,
        chapterName TEXT DEFAULT '',
        bookText TEXT DEFAULT '',
        content TEXT DEFAULT ''
      )
    ''');

    // 5. 搜索书籍表 searchBooks
    await db.execute('''
      CREATE TABLE searchBooks (
        bookUrl TEXT PRIMARY KEY,
        origin TEXT DEFAULT '',
        originName TEXT DEFAULT '',
        type INTEGER DEFAULT 0,
        name TEXT DEFAULT '',
        author TEXT DEFAULT '',
        kind TEXT,
        wordCount TEXT,
        latestChapterTitle TEXT,
        coverUrl TEXT,
        intro TEXT,
        tocUrl TEXT,
        time INTEGER DEFAULT 0,
        variable TEXT,
        originOrder INTEGER DEFAULT 0,
        chapterWordCountText TEXT,
        chapterWordCount INTEGER DEFAULT 0,
        respondTime INTEGER DEFAULT 0
      )
    ''');

    // 6. 搜索关键词表 searchKeywords
    await db.execute('''
      CREATE TABLE searchKeywords (
        keyword TEXT PRIMARY KEY,
        useTime INTEGER DEFAULT 0
      )
    ''');

    // 7. Cookie表 cookies
    await db.execute('''
      CREATE TABLE cookies (
        url TEXT PRIMARY KEY,
        cookie TEXT DEFAULT ''
      )
    ''');

    // 8. RSS源表 rssSources
    await db.execute('''
      CREATE TABLE rssSources (
        sourceUrl TEXT PRIMARY KEY,
        sourceName TEXT DEFAULT '',
        sourceIcon TEXT DEFAULT '',
        sourceGroup TEXT,
        sourceComment TEXT,
        sortUrl TEXT,
        articleStyle INTEGER DEFAULT 0,
        ruleArticles TEXT,
        ruleNextPage TEXT,
        ruleTitle TEXT,
        rulePubDate TEXT,
        ruleDescription TEXT,
        ruleImage TEXT,
        ruleLink TEXT,
        ruleContent TEXT,
        style TEXT,
        header TEXT,
        enabled INTEGER DEFAULT 1,
        singleUrl INTEGER DEFAULT 0,
        loginUrl TEXT,
        loginUi TEXT,
        loginCheckJs TEXT,
        coverDecodeJs TEXT,
        variableComment TEXT,
        customOrder INTEGER DEFAULT 0,
        concurrentRate TEXT DEFAULT '0',
        jsLib TEXT,
        enabledCookieJar INTEGER DEFAULT 0,
        lastUpdateTime INTEGER DEFAULT 0
      )
    ''');

    // 9. RSS文章表 rssArticles
    await db.execute('''
      CREATE TABLE rssArticles (
        origin TEXT DEFAULT '',
        title TEXT DEFAULT '',
        `order` INTEGER DEFAULT 0,
        link TEXT DEFAULT '',
        pubDate TEXT,
        description TEXT,
        content TEXT,
        image TEXT,
        read INTEGER DEFAULT 0,
        star INTEGER DEFAULT 0,
        variable TEXT
      )
    ''');

    // 10. RSS收藏表 rssStars
    await db.execute('''
      CREATE TABLE rssStars (
        origin TEXT DEFAULT '',
        title TEXT DEFAULT '',
        `order` INTEGER DEFAULT 0,
        link TEXT DEFAULT '',
        pubDate TEXT,
        description TEXT,
        content TEXT,
        image TEXT,
        star INTEGER DEFAULT 0,
        variable TEXT
      )
    ''');

    // 11. RSS阅读记录表 rssReadRecords
    await db.execute('''
      CREATE TABLE rssReadRecords (
        origin TEXT DEFAULT '',
        title TEXT DEFAULT '',
        link TEXT DEFAULT '',
        read INTEGER DEFAULT 0
      )
    ''');

    // 12. TXT目录规则表 txtTocRules
    await db.execute('''
      CREATE TABLE txtTocRules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT DEFAULT '',
        rule TEXT DEFAULT '',
        serialNumber INTEGER DEFAULT 0,
        enable INTEGER DEFAULT 1
      )
    ''');

    // 13. 阅读记录表 readRecord
    await db.execute('''
      CREATE TABLE readRecord (
        deviceId TEXT DEFAULT '',
        bookName TEXT DEFAULT '',
        readTime INTEGER DEFAULT 0,
        lastRead INTEGER DEFAULT 0,
        PRIMARY KEY (deviceId, bookName)
      )
    ''');

    // 14. HTTP TTS表 httpTTS
    await db.execute('''
      CREATE TABLE httpTTS (
        id INTEGER PRIMARY KEY,
        name TEXT DEFAULT '',
        url TEXT DEFAULT '',
        contentType TEXT,
        concurrentRate TEXT DEFAULT '0',
        loginUrl TEXT,
        loginUi TEXT,
        header TEXT,
        jsLib TEXT,
        enabledCookieJar INTEGER DEFAULT 0,
        loginCheckJs TEXT,
        lastUpdateTime INTEGER DEFAULT 0
      )
    ''');

    // 15. 缓存表 caches
    await db.execute('''
      CREATE TABLE caches (
        key TEXT PRIMARY KEY,
        value TEXT,
        deadline INTEGER DEFAULT 0
      )
    ''');

    // 16. 替换规则表 replaceRules
    await db.execute('''
      CREATE TABLE replaceRules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT DEFAULT '',
        `group` TEXT,
        pattern TEXT DEFAULT '',
        replacement TEXT DEFAULT '',
        scope TEXT,
        excludeScope TEXT,
        isEnabled INTEGER DEFAULT 1,
        isRegex INTEGER DEFAULT 0,
        timeoutMillisecond INTEGER DEFAULT 3000,
        sortOrder INTEGER DEFAULT 0,
        scopeTitle INTEGER DEFAULT 0,
        scopeContent INTEGER DEFAULT 0
      )
    ''');

    // 17. 书籍分组表 bookGroups
    await db.execute('''
      CREATE TABLE bookGroups (
        groupId INTEGER PRIMARY KEY,
        groupName TEXT DEFAULT '',
        `order` INTEGER DEFAULT 0,
        show INTEGER DEFAULT 1,
        enableRefresh INTEGER DEFAULT 1,
        cover TEXT
      )
    ''');

    // 18. 字典规则表 dictRules
    await db.execute('''
      CREATE TABLE dictRules (
        url TEXT PRIMARY KEY,
        name TEXT DEFAULT '',
        ruleJson TEXT DEFAULT ''
      )
    ''');

    // 19. 键盘辅助表 keyboardAssists
    await db.execute('''
      CREATE TABLE keyboardAssists (
        type INTEGER DEFAULT 0,
        key TEXT DEFAULT '',
        value TEXT DEFAULT '',
        serialNo INTEGER DEFAULT 0
      )
    ''');

    // 20. 规则订阅表 ruleSubs
    await db.execute('''
      CREATE TABLE ruleSubs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT DEFAULT '',
        url TEXT DEFAULT '',
        type INTEGER DEFAULT 0,
        customOrder INTEGER DEFAULT 0,
        autoUpdate INTEGER DEFAULT 0,
        `update` INTEGER DEFAULT 0
      )
    ''');

    // 21. 服务器表 servers
    await db.execute('''
      CREATE TABLE servers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT DEFAULT '',
        type INTEGER DEFAULT 0,
        config TEXT
      )
    ''');

    // 创建索引
    await _createIndexes(db);
  }

  /// 创建索引
  Future<void> _createIndexes(Database db) async {
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_books_name_author ON books (name, author)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_chapters_book_url ON chapters (bookUrl)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_chapters_book_index ON chapters (bookUrl, `index`)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_bookmarks_time ON bookmarks (time)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS index_bookmarks_bookName_bookAuthor ON bookmarks (bookName, bookAuthor)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_searchBooks_name_author ON searchBooks (name, author)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_rssArticles_origin ON rssArticles (origin)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_rssStars_origin ON rssStars (origin)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS index_caches_key ON caches (key)',
    );
  }

  /// 插入默认数据 - 对应原项目的 onOpen 中的插入逻辑
  Future<void> _insertDefaultData(Database db) async {
    // 插入默认书籍分组（6个）
    await _insertDefaultGroups(db);

    // 初始化 keyboardAssists 数据（对应原项目 DefaultData.keyboardAssists）
    await _insertDefaultKeyboardAssists(db);
  }

  /// 插入默认书籍分组
  Future<void> _insertDefaultGroups(Database db) async {
    // 全部
    await db.insert('bookGroups', {
      'groupId': -10,
      'groupName': '全部',
      'order': -10,
      'show': 1,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    // 本地
    await db.insert('bookGroups', {
      'groupId': -9,
      'groupName': '本地',
      'order': -9,
      'show': 1,
      'enableRefresh': 0,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    // 音频
    await db.insert('bookGroups', {
      'groupId': -8,
      'groupName': '音频',
      'order': -8,
      'show': 1,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    // 网络未分组
    await db.insert('bookGroups', {
      'groupId': -7,
      'groupName': '网络未分组',
      'order': -7,
      'show': 1,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    // 本地未分组
    await db.insert('bookGroups', {
      'groupId': -6,
      'groupName': '本地未分组',
      'order': -6,
      'show': 0,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    // 更新失败
    await db.insert('bookGroups', {
      'groupId': -1,
      'groupName': '更新失败',
      'order': -1,
      'show': 1,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// 数据库打开回调 - 对应原项目的 onOpen
  Future<void> _onOpen(Database db) async {
    // 1. 清理 bookSources 表中 loginUi 为 'null' 字符串的记录
    await db.execute(
      "UPDATE ${AppDatabase.BOOK_SOURCE_TABLE_NAME} SET loginUi = NULL WHERE loginUi = 'null'",
    );

    // 2. 清理 rssSources 表中 loginUi 为 'null' 字符串的记录
    await db.execute(
      "UPDATE ${AppDatabase.RSS_SOURCE_TABLE_NAME} SET loginUi = NULL WHERE loginUi = 'null'",
    );

    // 3. 清理 httpTTS 表中 loginUi 为 'null' 字符串的记录
    await db.execute(
      "UPDATE httpTTS SET loginUi = NULL WHERE loginUi = 'null'",
    );

    // 4. 设置 httpTTS 表中 concurrentRate 的默认值
    await db.execute(
      "UPDATE httpTTS SET concurrentRate = '0' WHERE concurrentRate IS NULL",
    );

    // 5. 检查并插入默认分组（防止数据库升级后丢失）
    await _insertDefaultGroups(db);

    // 6. 初始化 keyboardAssists 数据（如果表为空）
    final assistsResult = await db.rawQuery(
      'SELECT COUNT(*) as count FROM keyboardAssists',
    );
    final assistsCount = assistsResult.first['count'] as int?;

    if (assistsCount == null || assistsCount == 0) {
      // 从 DefaultData 加载默认键盘辅助数据（对应原项目 DefaultData.keyboardAssists）
      await _insertDefaultKeyboardAssists(db);
    }
  }

  /// 插入默认键盘辅助数据（对应原项目 DefaultData.keyboardAssists）
  Future<void> _insertDefaultKeyboardAssists(Database db) async {
    try {
      // 从 assets 读取 keyboardAssists.json
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/keyboardAssists.json',
      );

      // 解析 JSON
      final List<dynamic> jsonList = jsonDecode(jsonString);
      final assists = jsonList.map((item) {
        return KeyboardAssist.fromJson(item as Map<String, dynamic>);
      }).toList();

      // 插入数据库
      for (final assist in assists) {
        await KeyboardAssistsDao.instance.insert(assist);
      }

      print('AppDatabase - 已加载 ${assists.length} 条默认键盘辅助数据');
    } catch (e) {
      print('AppDatabase - 加载默认键盘辅助数据失败: $e');
    }
  }

  /// 数据库升级 - 对应原项目的 DatabaseMigrations.kt
  ///
  /// 委托给 DatabaseMigrations 类处理所有迁移逻辑
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // 执行所有必要的迁移
    for (int version = oldVersion; version < newVersion; version++) {
      await DatabaseMigrations.migrate(db, version, version + 1);
    }
  }

  /// 关闭数据库
  Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null;
  }
}

// ==================== 全局数据库访问对象（对应原项目 appDb）====================

/// 全局数据库访问对象 - 对应原项目的 val appDb
///
/// 提供对所有 DAO 的统一访问入口
///
/// 使用方式：
/// ```dart
/// import 'package:legado/data/app_database.dart';
///
/// // 访问 DAO
/// await appDb.httpTTSDao.insert(httpTts);
/// await appDb.txtTocRuleDao.deleteDefault();
/// ```
final AppDb appDb = AppDb();

/// 数据库访问对象 - 封装所有 DAO
///
/// 对应原项目: io.legado.app.data.AppDatabase
///
/// 注意：原项目使用 Room 的 abstract val 定义 DAO，
/// Flutter 中使用单例模式的 DAO 类
class AppDb {
  /// HTTP TTS DAO（注意：原项目使用 httpTTSDao，保持大写 TTS）
  HttpTTSDao get httpTTSDao => HttpTTSDao.instance;

  /// TXT 目录规则 DAO
  TxtTocRuleDao get txtTocRuleDao => TxtTocRuleDao.instance;

  /// RSS 源 DAO
  RssSourceDao get rssSourceDao => RssSourceDao.instance;

  /// 词典规则 DAO
  DictRuleDao get dictRuleDao => DictRuleDao.instance;

  /// 书籍 DAO
  BookDao get bookDao => BookDao.instance;

  /// 书籍章节 DAO
  BookChapterDao get bookChapterDao => BookChapterDao.instance;

  /// 书籍分组 DAO
  BookGroupDao get bookGroupDao => BookGroupDao.instance;

  /// 书源 DAO
  BookSourceDao get bookSourceDao => BookSourceDao.instance;

  /// 书签 DAO
  BookmarkDao get bookmarkDao => BookmarkDao.instance;

  /// 缓存 DAO
  CacheDao get cacheDao => CacheDao.instance;

  /// Cookie DAO
  CookieDao get cookieDao => CookieDao.instance;

  /// 键盘辅助 DAO
  KeyboardAssistsDao get keyboardAssistsDao => KeyboardAssistsDao.instance;

  /// 阅读记录 DAO
  ReadRecordDao get readRecordDao => ReadRecordDao.instance;

  /// 替换规则 DAO
  ReplaceRuleDao get replaceRuleDao => ReplaceRuleDao.instance;

  /// RSS 文章 DAO
  RssArticleDao get rssArticleDao => RssArticleDao.instance;

  /// RSS 阅读记录 DAO
  RssReadRecordDao get rssReadRecordDao => RssReadRecordDao.instance;

  /// RSS 收藏 DAO
  RssStarDao get rssStarDao => RssStarDao.instance;

  /// 规则订阅 DAO
  RuleSubDao get ruleSubDao => RuleSubDao.instance;

  /// 搜索书籍 DAO
  SearchBookDao get searchBookDao => SearchBookDao.instance;

  /// 搜索关键词 DAO
  SearchKeywordDao get searchKeywordDao => SearchKeywordDao.instance;

  /// 服务器 DAO
  ServerDao get serverDao => ServerDao.instance;

  // ==================== 数据库操作（对应原项目 openHelper）====================

  /// 压缩数据库（VACUUM）- 对应原项目 appDb.openHelper.writableDatabase.execSQL("VACUUM")
  Future<void> shrinkDatabase() async {
    final db = await AppDatabase.instance.database;
    await db.execute('VACUUM');
  }
}
