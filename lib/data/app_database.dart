/// Legava 数据库访问入口
///
/// 使用 Drift ORM 实现类型安全的 SQLite 数据库访问
///
/// 对应原项目的 AppDatabase.kt
library;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // appDatabaseProvider
import 'package:path/path.dart' as p;

import 'dart:io'; // File

import '../constants/app_log.dart'; // AppLog
import '../utils/app_paths.dart'; // AppPaths

// 导入 Drift 数据库定义（包含 AppDatabase 类）
import 'app_database_schema.dart';

// 导入所有 DAO（共 23 个）
import 'dao/book_dao.dart';
import 'dao/book_group_dao.dart';
import 'dao/book_source_dao.dart';
import 'dao/book_chapter_dao.dart';
import 'dao/book_memo_dao.dart';
import 'dao/replace_rule_dao.dart';
import 'dao/search_book_dao.dart';
import 'dao/search_keyword_dao.dart';
import 'dao/rss_source_dao.dart';
import 'dao/bookmark_dao.dart';
import 'dao/highlight_dao.dart';
import 'dao/highlight_rule_dao.dart';
import 'dao/rss_article_dao.dart';
import 'dao/rss_star_dao.dart';
import 'dao/rss_read_record_dao.dart';
import 'dao/cookie_dao.dart';
import 'dao/txt_toc_rule_dao.dart';
import 'dao/read_record_dao.dart';
import 'dao/http_tts_dao.dart';
import 'dao/cache_dao.dart';
import 'dao/rule_sub_dao.dart';
import 'dao/dict_rule_dao.dart';
import 'dao/auto_task_dao.dart';
import 'dao/keyboard_assists_dao.dart';
import 'dao/server_dao.dart';

/// 全局数据库实例（单例模式）
/// 对应原项目 AppDatabase.kt Line 60-67: val appDb by lazy { ... }
AppDatabase? _driftDb;

/// 数据库是否已初始化
///
/// 供缓存等「内存可用、磁盘可选」的调用方降级使用：数据库尚未打开时
/// 仍可读写内存缓存，不应因异步落盘失败抛出未捕获异常。
bool get isDriftDatabaseInitialized => _driftDb != null;

/// 获取 Drift 数据库实例
///
/// 如果数据库未初始化，抛出异常
AppDatabase get driftDb {
  if (_driftDb == null) {
    throw StateError(
      'Drift database not initialized. Call initDriftDatabase() first.',
    );
  }
  return _driftDb!;
}

/// 初始化 Drift 数据库
///
/// 对应原项目 AppDatabase.kt Line 60-67:
///
/// [inMemory] 为 true 时使用纯内存数据库（不落盘、不产生任何文件），
/// 仅用于测试/无文件副作用场景；生产调用保持默认 false。
Future<void> initDriftDatabase({bool inMemory = false}) async {
  AppLog().put('正在初始化 Drift 数据库');

  if (inMemory) {
    // 测试/无副作用场景：纯内存数据库，不创建任何文件
    AppLog().put('使用内存数据库（无文件副作用）');
    _driftDb = AppDatabase(
      NativeDatabase.memory(
        setup: (rawDb) {
          rawDb.execute('PRAGMA journal_mode=WAL');
          rawDb.execute('PRAGMA busy_timeout=5000');
        },
      ),
    );
  } else {
    // 数据库统一落在 [AppPaths.databaseDir]，文件名为 legava.db。
    //
    // 早期桌面端把库放在可执行文件同级目录：安装到 Program Files 时既不可写，
    // 卸载又会被连带删除；移动端则分散在 support / documents 两处。
    // 现在全平台收口到 [AppPaths]，由它统一决定根目录。
    final dbFile = File(p.join(await AppPaths.databaseDir, 'legava.db'));

    AppLog().put('数据库文件路径: ${dbFile.path}');

    // 使用 NativeDatabase.createInBackground 将数据库操作放到后台 Isolate
    // 这是 Drift 官方推荐方案，解决：
    // 1. SQLite 同步 I/O 不阻塞 UI 线程
    // 2. .watch() 流与写入操作在不同线程，避免死锁
    // 3. 支持 readPool 多读线程，长查询不阻塞短查询
    _driftDb = AppDatabase(
      NativeDatabase.createInBackground(
        dbFile,
        setup: (rawDb) {
          rawDb.execute('PRAGMA journal_mode=WAL');
          rawDb.execute('PRAGMA busy_timeout=5000');
        },
        readPool: 2,
      ),
    );
  }

  AppLog().put('Drift 数据库初始化完成');
  AppLog().put('数据库版本: ${driftDb.schemaVersion}');
}

/// 关闭 Drift 数据库
Future<void> closeDriftDatabase() async {
  AppLog().put('正在关闭 Drift 数据库');
  if (_driftDb != null) {
    await _driftDb!.close();
    _driftDb = null;
  }
  AppLog().put('Drift 数据库已关闭');
}

/// 全局数据库访问对象 - 对应原项目的 val appDb
///
/// 提供所有 21 个 DAO 的访问接口
final AppDb appDb = AppDb();

/// 数据库访问的 Riverpod provider（阶段 5-A）
///
/// 暴露的就是同一个 [appDb] 单例，**本身不改变任何行为**——目的只是让 UI 与
/// ViewModel 层不再直接引用全局变量，测试里可以 `overrideWith` 换掉。
///
/// 放在本文件而不是单独建文件：所有用到 `appDb` 的文件都已经 import 了本文件，
/// 改造成 provider 读取时无需新增 import。
///
/// 边界（见评审文档 P4）：后台 isolate 与无 `ref` 的场景（helpers / services /
/// entities / 静态方法）仍直接用 [appDb] 全局，那是明确保留的通道，不要强改。
final appDatabaseProvider = Provider<AppDb>((ref) => appDb);

/// 数据库访问对象 - 封装所有 DAO
///
/// 对应原项目 AppDatabase.kt Line 115-135:
/// abstract val bookDao: BookDao
/// abstract val bookGroupDao: BookGroupDao
/// ...
class AppDb {
  /// 书籍 DAO（对应原项目 bookDao）
  BookDao get bookDao => BookDao(driftDb);

  /// 书籍分组 DAO（对应原项目 bookGroupDao）
  BookGroupDao get bookGroupDao => BookGroupDao(driftDb);

  /// 书源 DAO（对应原项目 bookSourceDao）
  BookSourceDao get bookSourceDao => BookSourceDao(driftDb);

  /// 书籍章节 DAO（对应原项目 bookChapterDao）
  BookChapterDao get bookChapterDao => BookChapterDao(driftDb);

  /// 替换规则 DAO（对应原项目 replaceRuleDao）
  ReplaceRuleDao get replaceRuleDao => ReplaceRuleDao(driftDb);

  /// 搜索书籍 DAO（对应原项目 searchBookDao）
  SearchBookDao get searchBookDao => SearchBookDao(driftDb);

  /// 搜索关键词 DAO（对应原项目 searchKeywordDao）
  SearchKeywordDao get searchKeywordDao => SearchKeywordDao(driftDb);

  /// 订阅源 DAO（对应原项目 rssSourceDao）
  RssSourceDao get rssSourceDao => RssSourceDao(driftDb);

  /// 书签 DAO（对应原项目 bookmarkDao）
  BookmarkDao get bookmarkDao => BookmarkDao(driftDb);

  /// 高亮规则 DAO（对应原项目 highlightRuleDao）
  HighlightRuleDao get highlightRuleDao => HighlightRuleDao(driftDb);

  /// 正文标注 DAO（对应原项目 bookHighlightDao）
  HighlightDao get highlightDao => HighlightDao(driftDb);

  /// RSS 文章 DAO（对应原项目 rssArticleDao）
  RssArticleDao get rssArticleDao => RssArticleDao(driftDb);

  /// RSS 收藏 DAO（对应原项目 rssStarDao）
  RssStarDao get rssStarDao => RssStarDao(driftDb);

  /// RSS 阅读记录 DAO（对应原项目 rssReadRecordDao）
  RssReadRecordDao get rssReadRecordDao => RssReadRecordDao(driftDb);

  /// Cookie DAO（对应原项目 cookieDao）
  CookieDao get cookieDao => CookieDao(driftDb);

  /// TXT 目录规则 DAO（对应原项目 txtTocRuleDao）
  TxtTocRuleDao get txtTocRuleDao => TxtTocRuleDao(driftDb);

  /// 阅读记录 DAO（对应原项目 readRecordDao）
  ReadRecordDao get readRecordDao => ReadRecordDao(driftDb);

  /// HTTP TTS DAO（对应原项目 httpTTSDao）
  HttpTTSDao get httpTTSDao => HttpTTSDao(driftDb);

  /// 缓存 DAO（对应原项目 cacheDao）
  CacheDao get cacheDao => CacheDao(driftDb);

  /// 规则订阅 DAO（对应原项目 ruleSubDao）
  RuleSubDao get ruleSubDao => RuleSubDao(driftDb);

  /// 词典规则 DAO（对应原项目 dictRuleDao）
  DictRuleDao get dictRuleDao => DictRuleDao(driftDb);

  /// 键盘辅助 DAO（对应原项目 keyboardAssistsDao）
  KeyboardAssistsDao get keyboardAssistsDao => KeyboardAssistsDao(driftDb);

  /// 服务器配置 DAO（对应原项目 serverDao）
  ServerDao get serverDao => ServerDao(driftDb);

  AutoTaskDao get autoTaskDao => AutoTaskDao(driftDb);

  /// 书籍备忘录 DAO（对应原项目 bookMemoDao）
  BookMemoDao get bookMemoDao => BookMemoDao(driftDb);

  /// 压缩数据库（对应原项目 ConfigViewModel.kt Line 43-49）
  ///
  /// 执行 SQL VACUUM 命令来优化数据库文件大小
  Future<void> shrinkDatabase() async {
    await driftDb.customStatement('VACUUM');
  }

  /// 在事务中执行操作（对应原项目 appDb.runInTransaction { }）
  ///
  /// 确保所有数据库操作要么全部成功，要么全部回滚。
  /// 用于批量删除/更新等需要原子性的场景。
  Future<T> runInTransaction<T>(Future<T> Function() action) {
    return driftDb.transaction(action);
  }
}
