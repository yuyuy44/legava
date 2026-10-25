/// 规则大数据帮助 - 对应原 Android 项目的 help/RuleBigDataHelp.kt
///
/// 用于存储书源/订阅源规则中的**大数据量变量**，使用文件系统存储：
/// - 书籍变量（book variable）   → `ruleData/book/<md5(bookUrl)>/<md5(key)>.txt`
/// - 章节变量（chapter variable）→ 上述目录下再套一层 `<md5(chapterUrl)>/`
/// - 订阅源变量（rss variable）  → `ruleData/rss/<md5(origin)>/<md5(link)>/<md5(key)>.txt`
///
/// 每个目录里还会写一个标记文件（`bookUrl.txt` / `origin.txt`），
/// 供 [clearInvalid] 判断该目录是否仍属于某本书/某个订阅源。
/// 所有键值都经过 MD5 编码后作为文件名。
///
/// ================= 与原项目的区别（平台适配，非漏对齐）=================
/// - 原项目：目录在 `appCtx.externalFiles/ruleData`（Android 的外部私有目录）；
///   本端（[initDirs]）改为 `getApplicationSupportDirectory()/ruleData`，
///   以便在 Android / iOS / Windows 三端都能落盘。
///
/// ================= 为什么这个目录经常是空的 =================
/// 只有 **值长度 ≥ 10000** 的变量才会落到文件（见 `Book.putVariable`）：
/// - < 10000：存在内存/数据库字段（`variableMap` / `variable` 列），不产生文件；
/// - ≥ 10000：才写进 `ruleData`，这就是它通常为空的原因；
/// - 本地书籍不经过书源规则，完全没有变量；普通 JSON 规则的源也大多不写变量。
/// 因此「有本地书籍/书源/订阅源但 ruleData 为空」是**正常现象**。
///
/// **注意**: 所有方法都是同步的，严格对齐原项目 Kotlin 实现
library;

import 'dart:io';
import 'package:legava/data/app_database.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import '../utils/md5_utils.dart';

/// 规则大数据管理器
class RuleBigDataHelp {
  /// 规则数据根目录
  static Directory? _ruleDataDir;

  /// 书籍数据目录
  static Directory? _bookDataDir;

  /// RSS 数据目录
  static Directory? _rssDataDir;

  // ==================== 内存存储（用于测试）====================

  /// 是否启用内存存储模式（测试环境）
  static bool _useMemoryStorage = false;

  /// 内存存储：书籍变量 {bookUrl: {key: value}}
  static final Map<String, Map<String, String>> _memoryBookVariables = {};

  /// 内存存储：章节变量 {bookUrl: {chapterUrl: {key: value}}}
  static final Map<String, Map<String, Map<String, String>>>
  _memoryChapterVariables = {};

  /// 内存存储：RSS 变量 {origin: {link: {key: value}}}
  ///
  /// 对应原项目文件系统结构: rssData/origin/link/key.txt
  static final Map<String, Map<String, Map<String, String>>>
  _memoryRssVariables = {};

  /// 启用内存存储模式（用于测试）
  ///
  /// 在测试环境中调用此方法，避免文件系统依赖
  static void enableMemoryStorage() {
    _useMemoryStorage = true;
    _memoryBookVariables.clear();
    _memoryChapterVariables.clear();
    _memoryRssVariables.clear();
  }

  /// 禁用内存存储模式（恢复文件系统存储）
  static void disableMemoryStorage() {
    _useMemoryStorage = false;
  }

  /// 清除所有内存存储数据（用于测试清理）
  static void clearMemoryStorage() {
    _memoryBookVariables.clear();
    _memoryChapterVariables.clear();
    _memoryRssVariables.clear();
  }

  /// 初始化数据目录（同步版本）
  ///
  /// **注意**: 此方法会在首次调用时自动异步初始化路径
  /// 如果目录尚未初始化，会抛出 StateError
  static void _initDirsSync() {
    if (_ruleDataDir != null) return;

    // 目录未初始化，抛出异常提示需要先调用 initDirs()
    throw StateError(
      'RuleBigDataHelp 需要先调用 initDirs() 进行初始化\n'
      '建议在应用启动时调用: await RuleBigDataHelp.initDirs()',
    );
  }

  /// 初始化数据目录（异步版本，仅在应用启动时调用一次）
  ///
  /// 原项目：`FileUtils.createFolderIfNotExist(appCtx.externalFiles, "ruleData")`
  /// 本端：`getApplicationSupportDirectory()/ruleData`（三端通用，见文件头注释）。
  ///
  /// 目录本身在启动时就会创建，但**里面的文件只有变量 ≥10000 字符时才会出现**。
  static Future<void> initDirs() async {
    if (_ruleDataDir != null) return;

    final appDir = await getApplicationSupportDirectory();
    _ruleDataDir = Directory(path.join(appDir.path, 'ruleData'));
    _bookDataDir = Directory(path.join(_ruleDataDir!.path, 'book'));
    _rssDataDir = Directory(path.join(_ruleDataDir!.path, 'rss'));

    // 创建目录
    _ruleDataDir!.createSync(recursive: true);
    _bookDataDir!.createSync(recursive: true);
    _rssDataDir!.createSync(recursive: true);
  }

  /// 清理无效数据（对应原项目 Line 19-52）
  ///
  /// 删除不属于任何书籍或 订阅源的数据文件
  /// **注意**: 原项目中这是 suspend 函数，但为了保持同步性，这里仍使用同步 API
  static Future<void> clearInvalid() async {
    // 先初始化目录
    await initDirs();

    // 清理书籍数据
    final bookEntries = _bookDataDir!.listSync();
    for (final entry in bookEntries) {
      if (entry is File) {
        // 删除文件
        entry.deleteSync();
      } else if (entry is Directory) {
        // 检查是否有 bookUrl.txt
        final bookUrlFile = File(path.join(entry.path, 'bookUrl.txt'));
        if (!bookUrlFile.existsSync()) {
          // 没有 bookUrl.txt，删除整个目录
          entry.deleteSync(recursive: true);
        } else {
          // 检查数据库中是否还有这本书
          final bookUrl = bookUrlFile.readAsStringSync();
          final hasBook = await appDb.bookDao.has(bookUrl);
          if (!hasBook) {
            // 数据库中不存在，删除整个目录
            entry.deleteSync(recursive: true);
          }
        }
      }
    }

    // 清理 RSS 数据
    final rssEntries = _rssDataDir!.listSync();
    for (final entry in rssEntries) {
      if (entry is File) {
        // 删除文件
        entry.deleteSync();
      } else if (entry is Directory) {
        // 检查是否有 origin.txt
        final originFile = File(path.join(entry.path, 'origin.txt'));
        if (!originFile.existsSync()) {
          // 没有 origin.txt，删除整个目录
          entry.deleteSync(recursive: true);
        } else {
          // 检查数据库中是否还有这个 订阅源
          final origin = originFile.readAsStringSync();
          final hasRssSource = await appDb.rssSourceDao.has(origin);
          if (!hasRssSource) {
            // 数据库中不存在，删除整个目录
            entry.deleteSync(recursive: true);
          }
        }
      }
    }
  }

  /// 保存书籍变量（对应原项目 Line 54-67）
  ///
  /// [bookUrl] 书籍 URL
  /// [key] 变量键
  /// [value] 变量值（null 表示删除）
  static void putBookVariable(String bookUrl, String key, String? value) {
    // 内存存储模式
    if (_useMemoryStorage) {
      _memoryBookVariables.putIfAbsent(bookUrl, () => {});
      if (value == null) {
        _memoryBookVariables[bookUrl]?.remove(key);
      } else {
        _memoryBookVariables[bookUrl]![key] = value;
      }
      return;
    }

    // 文件系统存储模式（同步）
    _initDirsSync();

    final md5BookUrl = MD5Utils.md5Encode(bookUrl);
    final md5Key = MD5Utils.md5Encode(key);

    final bookDir = Directory(path.join(_bookDataDir!.path, md5BookUrl));
    bookDir.createSync(recursive: true);

    if (value == null) {
      // 删除变量文件
      final valueFile = File(path.join(bookDir.path, '$md5Key.txt'));
      if (valueFile.existsSync()) {
        valueFile.deleteSync();
      }
    } else {
      // 保存变量值
      final valueFile = File(path.join(bookDir.path, '$md5Key.txt'));
      valueFile.writeAsStringSync(value);

      // 保存 bookUrl（如果不存在）
      final bookUrlFile = File(path.join(bookDir.path, 'bookUrl.txt'));
      if (!bookUrlFile.existsSync()) {
        bookUrlFile.writeAsStringSync(bookUrl);
      }
    }
  }

  /// 获取书籍变量（对应原项目 Line 69-77）
  ///
  /// [bookUrl] 书籍 URL
  /// [key] 变量键（可空，对应原项目 key: String?）
  /// 返回：变量值，不存在返回 null
  static String? getBookVariable(String bookUrl, String? key) {
    // 内存存储模式
    if (_useMemoryStorage) {
      return _memoryBookVariables[bookUrl]?[key];
    }

    // 文件系统存储模式（同步）
    _initDirsSync();

    final md5BookUrl = MD5Utils.md5Encode(bookUrl);
    final md5Key = MD5Utils.md5Encode(key ?? '');

    final valueFile = File(
      path.join(_bookDataDir!.path, md5BookUrl, '$md5Key.txt'),
    );

    if (valueFile.existsSync()) {
      return valueFile.readAsStringSync();
    }

    return null;
  }

  /// 检查书籍变量是否存在（对应原项目 Line 79-84）
  ///
  /// [bookUrl] 书籍 URL
  /// [key] 变量键
  /// 返回：是否存在
  static bool hasBookVariable(String bookUrl, String key) {
    // 内存存储模式
    if (_useMemoryStorage) {
      return _memoryBookVariables[bookUrl]?.containsKey(key) ?? false;
    }

    _initDirsSync();

    final md5BookUrl = MD5Utils.md5Encode(bookUrl);
    final md5Key = MD5Utils.md5Encode(key);

    final valueFile = File(
      path.join(_bookDataDir!.path, md5BookUrl, '$md5Key.txt'),
    );

    return valueFile.existsSync();
  }

  /// 保存章节变量（对应原项目 Line 86-101）
  ///
  /// [bookUrl] 书籍 URL
  /// [chapterUrl] 章节 URL
  /// [key] 变量键
  /// [value] 变量值（null 表示删除）
  static void putChapterVariable(
    String bookUrl,
    String chapterUrl,
    String key,
    String? value,
  ) {
    // 内存存储模式
    if (_useMemoryStorage) {
      _memoryChapterVariables.putIfAbsent(bookUrl, () => {});
      _memoryChapterVariables[bookUrl]!.putIfAbsent(chapterUrl, () => {});
      if (value == null) {
        _memoryChapterVariables[bookUrl]?[chapterUrl]?.remove(key);
      } else {
        _memoryChapterVariables[bookUrl]![chapterUrl]![key] = value;
      }
      return;
    }

    _initDirsSync();

    final md5BookUrl = MD5Utils.md5Encode(bookUrl);
    final md5ChapterUrl = MD5Utils.md5Encode(chapterUrl);
    final md5Key = MD5Utils.md5Encode(key);

    final chapterDir = Directory(
      path.join(_bookDataDir!.path, md5BookUrl, md5ChapterUrl),
    );
    chapterDir.createSync(recursive: true);

    if (value == null) {
      // 删除变量文件
      final valueFile = File(path.join(chapterDir.path, '$md5Key.txt'));
      if (valueFile.existsSync()) {
        valueFile.deleteSync();
      }
    } else {
      // 保存变量值
      final valueFile = File(path.join(chapterDir.path, '$md5Key.txt'));
      valueFile.writeAsStringSync(value);

      // 保存 bookUrl（如果不存在）
      final bookUrlFile = File(
        path.join(_bookDataDir!.path, md5BookUrl, 'bookUrl.txt'),
      );
      if (!bookUrlFile.existsSync()) {
        bookUrlFile.writeAsStringSync(bookUrl);
      }
    }
  }

  /// 获取章节变量（对应原项目 Line 103-112）
  ///
  /// [bookUrl] 书籍 URL
  /// [chapterUrl] 章节 URL
  /// [key] 变量键
  /// 返回：变量值，不存在返回 null
  static String? getChapterVariable(
    String bookUrl,
    String chapterUrl,
    String key,
  ) {
    // 内存存储模式
    if (_useMemoryStorage) {
      return _memoryChapterVariables[bookUrl]?[chapterUrl]?[key];
    }

    _initDirsSync();

    final md5BookUrl = MD5Utils.md5Encode(bookUrl);
    final md5ChapterUrl = MD5Utils.md5Encode(chapterUrl);
    final md5Key = MD5Utils.md5Encode(key);

    final valueFile = File(
      path.join(_bookDataDir!.path, md5BookUrl, md5ChapterUrl, '$md5Key.txt'),
    );

    if (valueFile.existsSync()) {
      return valueFile.readAsStringSync();
    }

    return null;
  }

  /// 保存 RSS 变量（对应原项目 Line 114-133）
  ///
  /// [origin] 订阅源
  /// [link] 链接
  /// [key] 变量键
  /// [value] 变量值（null 表示删除）
  static void putRssVariable(
    String origin,
    String link,
    String key,
    String? value,
  ) {
    // 内存存储模式
    if (_useMemoryStorage) {
      _memoryRssVariables.putIfAbsent(origin, () => {});
      _memoryRssVariables[origin]!.putIfAbsent(link, () => {});
      if (value == null) {
        _memoryRssVariables[origin]?[link]?.remove(key);
      } else {
        _memoryRssVariables[origin]![link]![key] = value;
      }
      return;
    }

    _initDirsSync();

    final md5Origin = MD5Utils.md5Encode(origin);
    final md5Link = MD5Utils.md5Encode(link);
    final md5Key = MD5Utils.md5Encode(key);

    final linkDir = Directory(path.join(_rssDataDir!.path, md5Origin, md5Link));
    linkDir.createSync(recursive: true);

    if (value == null) {
      // 删除变量文件
      final valueFile = File(path.join(linkDir.path, '$md5Key.txt'));
      if (valueFile.existsSync()) {
        valueFile.deleteSync();
      }
    } else {
      // 保存变量值
      final valueFile = File(path.join(linkDir.path, '$md5Key.txt'));
      valueFile.writeAsStringSync(value);

      // 保存 origin（如果不存在）
      final originFile = File(
        path.join(_rssDataDir!.path, md5Origin, 'origin.txt'),
      );
      if (!originFile.existsSync()) {
        originFile.writeAsStringSync(origin);
      }

      // 保存 link（如果不存在）
      final linkFile = File(
        path.join(_rssDataDir!.path, md5Origin, md5Link, 'origin.txt'),
      );
      if (!linkFile.existsSync()) {
        linkFile.writeAsStringSync(link);
      }
    }
  }

  /// 获取 RSS 变量（对应原项目 Line 135-145）
  ///
  /// [origin] 订阅源
  /// [link] 链接
  /// [key] 变量键
  /// 返回：变量值，不存在返回 null
  static String? getRssVariable(String origin, String link, String key) {
    // 内存存储模式
    if (_useMemoryStorage) {
      return _memoryRssVariables[origin]?[link]?[key];
    }

    _initDirsSync();

    final md5Origin = MD5Utils.md5Encode(origin);
    final md5Link = MD5Utils.md5Encode(link);
    final md5Key = MD5Utils.md5Encode(key);

    final valueFile = File(
      path.join(_rssDataDir!.path, md5Origin, md5Link, '$md5Key.txt'),
    );

    if (valueFile.existsSync()) {
      return valueFile.readAsStringSync();
    }

    return null;
  }
}
