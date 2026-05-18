/// Legado Flutter 数据库访问入口
///
/// 使用 Drift ORM 实现类型安全的 SQLite 数据库访问
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'dart:io'; // File

// 导入 Drift 数据库定义（包含 AppDatabase 类）
import 'app_database_schema.dart';

// 导入 DAO
import 'dao/book_dao.dart';
import 'dao/cache_dao.dart';
import 'dao/book_chapter_dao.dart';
import 'dao/book_source_dao.dart';

/// 全局数据库实例（单例模式）
late final AppDatabase driftDb;

/// 初始化 Drift 数据库
Future<void> initDriftDatabase() async {
  // 获取应用文档目录
  final dir = await getApplicationDocumentsDirectory();
  final dbFile = File(p.join(dir.path, 'legado.db'));

  // 创建 NativeDatabase 连接
  final database = NativeDatabase(dbFile);

  // 初始化 Drift 数据库
  driftDb = AppDatabase(database);
}

/// 关闭 Drift 数据库
Future<void> closeDriftDatabase() async {
  await driftDb.close();
}

/// 全局数据库访问对象 - 对应原项目的 val appDb
final AppDb appDb = AppDb();

/// 数据库访问对象 - 封装所有 DAO
class AppDb {
  /// 书籍 DAO
  BookDao get bookDao => BookDao(driftDb);

  /// 缓存 DAO
  CacheDao get cacheDao => CacheDao(driftDb);

  /// 书籍章节 DAO
  BookChapterDao get bookChapterDao => BookChapterDao(driftDb);

  /// 书源 DAO
  BookSourceDao get bookSourceDao => BookSourceDao(driftDb);

  // /// RSS 源 DAO
  // RssSourceDao get rssSourceDao => RssSourceDao(driftDb);

  // /// 其他 DAO...
}
