/// 恢复功能
///
/// 对应原项目: io.legado.app.help.storage.Restore
///
/// 负责从 ZIP 备份文件恢复书籍、书源、配置等数据
library;

import 'package:legava/utils/app_toast.dart';

import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:material_ui/material_ui.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/view_models/local_book.dart';
import 'package:legava/utils/app_navigator_key.dart'; // appNavigatorKey
import 'package:path/path.dart' as path;

import '../../data/entities/book.dart';
import '../../data/entities/book_memo.dart';
import '../../data/entities/bookmark.dart';
import '../../data/entities/book_highlight.dart';
import '../../data/entities/highlight_rule.dart';
import '../../data/entities/book_group.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/rss_source.dart';
import '../../data/entities/rss_star.dart';
import '../../data/entities/replace_rule.dart';
import '../../data/entities/search_keyword.dart';
import '../../data/entities/rule_sub.dart';
import '../../data/entities/txt_toc_rule.dart';
import '../../data/entities/http_tts.dart';
import '../../data/entities/dict_rule.dart';
import '../../data/entities/auto_task_rule.dart';
import '../../services/auto_task_scheduler.dart';
import '../../data/entities/keyboard_assist.dart';
import '../../data/entities/read_record.dart';
import '../../data/entities/server.dart';
// 必须加别名：dart:io 也导出 Cookie，不加别名会解析到 dart:io 的版本
import '../../data/entities/cookie.dart' as cookie_entity;
import '../../data/entities/cache.dart' as cache_entity;
import '../../data/dao/cache_dao.dart'; // CacheDao（前缀白名单）
import '../book/book_extensions.dart';
import '../storage/backup_config.dart';
import '../config/replace_preview_config.dart';
import '../storage/backup_aes.dart';
import '../storage/backup.dart';
import '../../utils/json_extensions.dart'; // JsonExtensions
import '../storage/import_old_data.dart';
import '../config/local_config.dart';
import '../config/read_book_config.dart';
import '../config/theme_config.dart';
import '../direct_link_upload.dart';
import '../../models/book_cover.dart';
import '../../utils/a_cache.dart'; // ACache

import 'dart:convert';

import '../../constants/app_log.dart';
import 'backup_json.dart';
import '../../constants/prefer_key.dart';
import '../../utils/app_paths.dart';
import '../../services/read_record_cover_cache.dart';
import '../config/app_config.dart';
import '../config/video_play_config.dart';
import '../storage/media_assets_backup.dart';
import '../../utils/app_i18n.dart'; // AppI18n

/// 恢复类
class Restore {
  /// 恢复锁（防止并发恢复）
  static bool _isRestoring = false;

  /// 执行恢复
  ///
  /// 对应原项目: fun restore()
  ///
  /// [backupFile] 备份文件路径
  /// [incremental] 是否增量恢复（true=保留现有数据，false=完全替换）
  /// [lanTransfer] 是否为局域网传输来的备份（true=不恢复 Cookie 与源缓存，
  ///   并清空书籍的 variable，避免把本机登录态/变量带到别人的设备上）
  /// [onProgress] 进度回调（0.0 - 1.0）
  static Future<void> restore({
    required String backupFile,
    // 注意：如需显示进度对话框，请在调用方使用 BuildContext
    bool incremental = true,
    bool lanTransfer = false,
    Set<String>? selectedContentKeys,
    void Function(double progress)? onProgress,
  }) async {
    if (_isRestoring) {
      throw StateError('恢复正在进行中，请勿重复操作');
    }

    _isRestoring = true;

    try {
      await _performRestore(
        backupFile,
        incremental,
        lanTransfer,
        onProgress,
        selectedContentKeys: selectedContentKeys,
      );
    } catch (e) {
      AppLog().put('恢复备份出错\n$e', error: e);
      rethrow;
    } finally {
      _isRestoring = false;
    }
  }

  /// 执行恢复操作（对应原项目的 restore）
  static Future<void> _performRestore(
    String backupFile,
    bool incremental,
    bool lanTransfer,
    void Function(double progress)? onProgress, {
    Set<String>? selectedContentKeys,
  }) async {
    final path = await Backup.backupPath;

    // Step 1: 删除旧的备份目录
    await _deleteDirectory(path);

    // Step 2: 解压 ZIP；单份备份 JSON（如 bookshelf.json / bookmark.json）
    // 直接落到暂存目录同名文件，后续各 _restore* 只会命中该文件
    // （对齐上游 Restore.extractBackup 的 .json 分支）
    try {
      final name = backupFile.split(RegExp(r'[\\/]')).last.toLowerCase();
      if (isBackupFileName(name)) {
        await _stageSingleBackupFile(backupFile, path);
      } else {
        await _extractZip(backupFile, path);
      }
    } catch (e) {
      AppLog().put('复制解压文件出错\n$e', error: e);
      rethrow;
    }
    // Step 2b: 按用户选择过滤恢复内容（仅 zip / 多文件备份有效）
    await _filterStagedContent(path, selectedContentKeys);
    onProgress?.call(0.1);

    // Step 3: 创建 AES 解密器
    final aes = BackupAES();

    // Step 4: 恢复书籍数据
    await _restoreBooks(path, incremental, lanTransfer);
    onProgress?.call(0.2);

    // Step 4b: 恢复书籍备忘录
    //
    // 必须排在 _restoreBooks 之后：DAO 只接受「书已在书架」的条目，
    // 与上游 `memos.filter { it.bookUrl in restoredBookUrls }` 等价。
    await _restoreBookMemos(path);

    // Step 5: 恢复书签
    await _restoreBookmarks(path);
    onProgress?.call(0.25);

    // Step 5b: 恢复正文标注与高亮规则（本项目新增的两张表）
    await _restoreHighlights(path);
    await _restoreHighlightRules(path);

    // Step 6: 恢复书籍分组
    await _restoreBookGroups(path);
    onProgress?.call(0.3);

    // Step 7: 恢复书源
    await _restoreBookSources(path, incremental);
    onProgress?.call(0.4);

    // Step 8: 恢复订阅源
    await _restoreRssSources(path);
    onProgress?.call(0.45);

    // Step 9: 恢复 RSS 收藏
    await _restoreRssStars(path);
    onProgress?.call(0.5);

    // Step 10: 恢复替换规则
    await _restoreReplaceRules(path);
    onProgress?.call(0.55);

    // Step 11: 恢复搜索历史
    await _restoreSearchKeywords(path);
    onProgress?.call(0.6);

    // Step 12: 恢复源订阅
    await _restoreRuleSubs(path);
    onProgress?.call(0.65);

    // Step 13: 恢复 TXT 目录规则
    await _restoreTxtTocRules(path);
    onProgress?.call(0.7);

    // Step 14: 恢复 HTTP TTS
    await _restoreHttpTTS(path);
    onProgress?.call(0.75);

    // Step 15: 恢复词典规则
    await _restoreDictRules(path);
    onProgress?.call(0.8);

    // Step 15.1: 恢复定时任务（对应上游 Restore.kt autoTask.json）
    await _restoreAutoTasks(path);

    // Step 16: 恢复键盘辅助
    await _restoreKeyboardAssists(path);
    onProgress?.call(0.85);

    // Step 17: 恢复阅读记录
    await _restoreReadRecords(path);
    // 阅读记录封面快照（对应上游 prepareRestoreReadRecord）
    await _restoreCoverSnapshots(path);
    onProgress?.call(0.9);

    // Step 18: 恢复服务器配置（加密）
    await _restoreServers(path, aes);
    onProgress?.call(0.92);

    // Step 18.1: 恢复 Cookie（加密，对应登录态）
    //
    // 放在服务器配置之后：两者都是加密项，且 Cookie 恢复失败会抛错，
    // 靠后执行可避免影响前面已恢复的数据。
    await _restoreCookies(path, aes, lanTransfer);
    await _restoreRuntimeSourceCaches(path, aes, lanTransfer);

    // Step 19: 恢复直链上传规则
    await _restoreDirectLinkUpload(path);
    onProgress?.call(0.94);

    // Step 20: 恢复主题配置
    await _restoreThemeConfig(path);
    onProgress?.call(0.96);

    // Step 21: 恢复封面配置
    await _restoreCoverConfig(path);
    onProgress?.call(0.97);

    // Step 22: 先落盘背景图/字体（阅读配置 initConfigs 会按 basename 在
    // bgDir 里找文件，必须在此之前恢复），字体新路径供 Step 23 改写配置。
    final restoredFont = await MediaAssetsBackup.restore(path);

    // Step 22: 恢复阅读配置
    if (!BackupConfig.ignoreReadConfig) {
      await _restoreReadConfig(path);
      onProgress?.call(0.98);
    }

    // Step 23: 恢复 SharedPreferences 配置
    await _restoreSharedPreferences(path, aes, restoredFont: restoredFont);
    // 上游独立视频偏好文件（videoConfig.xml），跨端备份需还原
    await _restoreVideoConfig(path);
    onProgress?.call(0.99);

    // Step 24: 更新最后备份时间
    LocalConfig.lastBackup = DateTime.now().millisecondsSinceEpoch;

    // Step 25: 从 WebDAV 下载背景图片
    //
    // 对应原项目 Restore.kt Line 244: `//AppWebDav.downBgs()`
    //
    // **关键**: 原项目此处为**注释禁用**状态。为保持一致性，此处也注释禁用。
    // 若需启用，请在原项目同步启用后此处再启用。
    // await AppWebDav.downBgs();

    // Step 26: 应用阅读配置（对应原项目 Restore.kt Line 277-284:
    //   ReadBookConfig.apply {
    //     comicStyleSelect = appCtx.getPrefInt(PreferKey.comicStyleSelect)
    //     readStyleSelect = appCtx.getPrefInt(PreferKey.readStyleSelect)
    //     shareLayout = appCtx.getPrefBoolean(PreferKey.shareLayout)
    //     hideStatusBar = appCtx.getPrefBoolean(PreferKey.hideStatusBar)
    //     hideNavigationBar = appCtx.getPrefBoolean(PreferKey.hideNavigationBar)
    //     autoReadSpeed = appCtx.getPrefInt(PreferKey.autoReadSpeed, 46)
    //   }
    // ）
    final prefs = AppConfig.instance.prefs;
    ReadBookConfig.comicStyleSelect =
        prefs.getInt(PreferKey.comicStyleSelect) ??
        ReadBookConfig.comicStyleSelect;
    ReadBookConfig.readStyleSelect =
        prefs.getInt(PreferKey.readStyleSelect) ??
        ReadBookConfig.readStyleSelect;
    ReadBookConfig.instance.shareLayout =
        prefs.getBool(PreferKey.shareLayout) ??
        ReadBookConfig.instance.shareLayout;
    ReadBookConfig.instance.hideStatusBar =
        prefs.getBool(PreferKey.hideStatusBar) ??
        ReadBookConfig.instance.hideStatusBar;
    ReadBookConfig.instance.hideNavigationBar =
        prefs.getBool(PreferKey.hideNavigationBar) ??
        ReadBookConfig.instance.hideNavigationBar;
    // 对应原项目: appCtx.getPrefInt(PreferKey.autoReadSpeed, 46)
    // **关键**: 原项目默认值为 46，而非 ReadBookConfig.instance.autoReadSpeed。
    ReadBookConfig.instance.autoReadSpeed =
        prefs.getInt(PreferKey.autoReadSpeed) ?? 46;

    // Step 26.1: 样式偏好已就位，此时才归一化下划线配置。
    // 对应上游 Restore.kt:609-611（#1395）：否则旧设备的 readStyleSelect
    // 会在下一步保存时把它的下划线设置写回所有样式。
    if (!BackupConfig.ignoreReadConfig) {
      ReadBookConfig.normalizeUnderlineConfigAfterRestore();
    }

    // Step 27: 恢复成功提示（对应原项目 Restore.kt Line 285:
    //   appCtx.toastOnUi(R.string.restore_success)
    // ）
    _toastOnUi(AppI18n.t('restore_success'));

    // Step 28: 应用日夜主题（对应原项目 Restore.kt Line 286-292:
    //   withContext(Main) {
    //     delay(100)
    //     if (!BuildConfig.DEBUG) {
    //       LauncherIconHelp.changeIcon(appCtx.getPrefString(PreferKey.launcherIcon))
    //     }
    //     ThemeConfig.applyDayNight(appCtx)
    //   }
    // ）
    final context = appNavigatorKey.currentContext;
    if (context != null && context.mounted) {
      ThemeConfig.applyDayNight(context);
    }

    // Step 29: 清理临时目录
    await _deleteDirectory(path);
    onProgress?.call(1.0);
  }

  /// 在 UI 上显示 Toast 提示（对应原项目 appCtx.toastOnUi）
  ///
  /// 使用全局 appNavigatorKey 获取 BuildContext，避免在静态方法中传递 BuildContext
  static void _toastOnUi(String message) {
    final context = appNavigatorKey.currentContext;
    if (context != null) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppToast.constrainedMessage(message),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// 解压 ZIP 文件（对应原项目的 ZipUtils.unZipToPath）
  /// 按 [BackupConfig.contentKeyOfFile] 过滤暂存目录中的文件；
  /// [selectedContentKeys] 为 null 时恢复全部内容（保持既有行为）。
  static Future<void> _filterStagedContent(
    String dir,
    Set<String>? selected,
  ) async {
    if (selected == null || selected.isEmpty) return;
    final root = Directory(dir);
    if (!await root.exists()) return;
    await for (final entity in root.list(recursive: true)) {
      if (entity is! File) continue;
      final rel = path.relative(entity.path, from: dir).replaceAll(r'\\', '/');
      final key =
          BackupConfig.contentKeyOfFile(rel) ?? BackupConfig.contentSettings;
      if (!selected.contains(key)) {
        try {
          await entity.delete();
        } catch (e) {
          AppLog().put('跳过未选中的恢复文件失败: ${entity.path}', error: e);
        }
      }
    }
  }

  /// 把单份备份文件（JSON 或 XML）放入暂存目录，文件名即恢复时查找的键
  static Future<void> _stageSingleBackupFile(
    String backupPath,
    String destDir,
  ) async {
    final src = File(backupPath);
    if (!await src.exists()) {
      throw FileSystemException('备份文件不存在', backupPath);
    }
    final name = src.uri.pathSegments.last;
    final dest = Directory(destDir).absolute;
    await dest.create(recursive: true);
    await src.copy('${dest.path}${Platform.pathSeparator}$name');
  }

  static Future<void> _extractZip(String zipPath, String destDir) async {
    final bytes = await File(zipPath).readAsBytes();
    // 解码整个备份包是同步 CPU 密集操作，几百 MB 的备份会冻结主线程数秒。
    // 放到独立 isolate，让恢复过程保持可响应。
    Archive archive;
    try {
      archive = await Isolate.run(() => ZipDecoder().decodeBytes(bytes));
    } catch (_) {
      archive = ZipDecoder().decodeBytes(bytes);
    }

    final root = Directory(destDir).absolute;
    final rootPath = await root.resolveSymbolicLinks();

    for (final file in archive) {
      // 上游 ZipUtils.resolveArchiveEntryFile：拒绝绝对路径、盘符、
      // 以及 canonical 后越出目标目录的 entry（防ZIP Slip路径穿越）。
      final entryPath = _safeArchiveEntryPath(rootPath, file.name);
      if (entryPath == null) {
        AppLog().put('跳过不安全的备份条目: ${file.name}');
        continue;
      }

      if (file.isFile) {
        final outFile = File(entryPath);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>);
      } else {
        await Directory(entryPath).create(recursive: true);
      }
    }
  }

  /// 解析 ZIP entry 路径，越界或非法的返回 null（对应上游 resolveArchiveEntryFile）
  static String? _safeArchiveEntryPath(String rootPath, String rawName) {
    if (rawName.isEmpty) return null;
    // Windows 盘符绝对路径（C:\ 或 C:/）
    if (RegExp(r'^[A-Za-z]:[\\/]').hasMatch(rawName)) return null;
    final candidate = path.normalize(path.join(rootPath, rawName));
    final normalizedRoot = path.normalize(rootPath);
    // normalize 后必须仍在 root 内（处理 ../ 穿越）
    if (candidate != normalizedRoot &&
        !candidate.startsWith('$normalizedRoot${path.separator}')) {
      return null;
    }
    return candidate;
  }

  /// 删除目录及其内容
  static Future<void> _deleteDirectory(String path) async {
    final dir = Directory(path);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  /// 从 JSON 文件读取列表（对应原项目的 fileToListT）
  static Future<List<T>?> _fileToList<T>(
    String path,
    String fileName,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    try {
      final file = File('$path/$fileName');
      if (!await file.exists()) {
        return null;
      }

      final json = await file.readAsString();
      // 备份文件可能较大（含大量书源/书籍），使用 isolate 解码避免阻塞 UI
      final list = await JsonExtensions.decodeInIsolate(json) as List;
      final result = list
          .map((item) => fromJson(item as Map<String, dynamic>))
          .toList();

      return result;
    } catch (e) {
      AppLog().put('$fileName\n读取解析出错\n$e', error: e);
      return null;
    }
  }

  /// SQLite `IN` 变量上限余量（与 CacheDao/BookSourceDao 保持一致）。
  static const int _queryChunkSize = 900;

  static Future<List<Book>> _getBooksByUrls(List<String> urls) async {
    final result = <Book>[];
    for (var i = 0; i < urls.length; i += _queryChunkSize) {
      final chunk = urls.sublist(
        i,
        (i + _queryChunkSize).clamp(0, urls.length),
      );
      result.addAll(await appDb.bookDao.getBooksByBookUrls(chunk));
    }
    return result;
  }

  /// 恢复书籍数据（对应原项目的 bookshelf.json 恢复逻辑）
  ///
  /// 对应原项目 Restore.kt Line 102-127:
  ///   it.forEach { book -> book.upType() }
  ///   it.filter { book -> book.isLocal }
  ///       .forEach { book -> book.coverUrl = LocalBook.getCoverPath(book) }
  ///   ...
  ///   if (appDb.bookDao.has(book.bookUrl)) {
  ///       try { appDb.bookDao.update(book) }
  ///       catch (_: SQLiteConstraintException) { appDb.bookDao.insert(book) }
  ///   } else {
  ///       newBooks.add(book)
  ///   }
  ///   appDb.bookDao.insert(*newBooks.toTypedArray())
  static Future<void> _restoreBooks(
    String dir,
    bool incremental,
    bool lanTransfer,
  ) async {
    final books = await _fileToList(dir, 'bookshelf.json', Book.fromJson);
    if (books == null || books.isEmpty) return;

    for (final book in books) {
      // 局域网传输：清空书籍的 variable（对应原项目 lanTransfer 时的
      // book.variable = null）。书籍变量里可能有机器的本地路径等，
      // 不该跟着传输包跑到别的设备上。
      if (lanTransfer) book.variable = null;

      // 类型升级（对应原项目 book.upType()）
      book.upType();
      // 本地书籍更新封面路径（对应原项目 LocalBook.getCoverPath(book)）
      if (book.isLocal) {
        book.coverUrl = await LocalBookUtils.getCoverPath(book);
      }
    }

    final ignoreLocalBook = BackupConfig.ignoreLocalBook;
    final restorable = <Book>[
      for (final book in books)
        if (!ignoreLocalBook || !book.isLocal) book,
    ];
    if (restorable.isEmpty) return;

    // 一次批量读现有书籍，避免每本一次 isolate 往返；
    // insertAllOnConflictUpdate 同时覆盖新增与更新（对应上游 update + insert 兜底）。
    final existingUrls = <String>{
      for (final book in await _getBooksByUrls(
        restorable.map((book) => book.bookUrl).toList(),
      ))
        book.bookUrl,
    };
    if (existingUrls.isEmpty) {
      AppLog().put('备份恢复：新增 ${restorable.length} 本书');
    } else {
      AppLog().put(
        '备份恢复：更新 ${restorable.where((b) => existingUrls.contains(b.bookUrl)).length} 本，'
        '新增 ${restorable.where((b) => !existingUrls.contains(b.bookUrl)).length} 本',
      );
    }
    await appDb.bookDao.insertBook(booksList: restorable);
  }

  /// 恢复书签（对应原项目的 bookmark.json 恢复逻辑）
  static Future<void> _restoreBookmarks(String dir) async {
    final bookmarks = await _fileToList(
      dir,
      'bookmark.json',
      Bookmark.fromJson,
    );
    if (bookmarks == null || bookmarks.isEmpty) return;

    // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.bookmarkDao.insertBookmark(bookmarks: bookmarks);
  }

  /// 恢复正文标注（对应原项目的 highlight.json 恢复逻辑）
  static Future<void> _restoreHighlights(String dir) async {
    final list = await _fileToList<BookHighlight>(
      dir,
      'highlight.json',
      BookHighlight.fromJson,
    );
    if (list == null || list.isEmpty) return;
    await appDb.highlightDao.insertHighlights(list);
  }

  /// 恢复高亮规则（对应原项目的 highlightRule.json 恢复逻辑）
  ///
  /// 规则靠 uuid 判定「同一条」，重复恢复按 uuid 覆盖（见
  /// [HighlightRuleDao.insertRules]），因此不会累积重复项。
  static Future<void> _restoreHighlightRules(String dir) async {
    final list = await _fileToList<HighlightRule>(
      dir,
      'highlightRule.json',
      HighlightRule.fromJson,
    );
    if (list == null || list.isEmpty) return;
    await appDb.highlightRuleDao.insertRules(list);
  }

  /// 恢复书籍备忘录（对应原项目 Restore.kt Line 304-306）
  ///
  /// 上游：`fileToListT&lt;BookMemo&gt;(path, "bookMemo.json")` 后调用
  /// `bookMemoDao.restore(memos.filter { it.bookUrl in restoredBookUrls })`。
  /// DAO 内部已按「书存在 + updatedAt 更新」过滤，与上游等价。
  static Future<void> _restoreBookMemos(String dir) async {
    final memos = await _fileToList(dir, 'bookMemo.json', BookMemo.fromJson);
    if (memos == null || memos.isEmpty) return;
    await appDb.bookMemoDao.restore(memos);
  }

  /// 恢复书籍分组（对应原项目的 bookGroup.json 恢复逻辑）
  static Future<void> _restoreBookGroups(String dir) async {
    final groups = await _fileToList(dir, 'bookGroup.json', BookGroup.fromJson);
    if (groups == null || groups.isEmpty) return;

    // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.bookGroupDao.insertBookGroup(bookGroupList: groups);
  }

  /// 恢复书源（对应原项目的 bookSource.json 恢复逻辑）
  static Future<void> _restoreBookSources(String dir, bool incremental) async {
    final sources = await _fileToList(
      dir,
      'bookSource.json',
      BookSource.fromJson,
    );
    if (sources == null || sources.isEmpty) {
      // 尝试旧格式导入
      final file = File('$dir/bookSource.json');
      if (await file.exists()) {
        final json = await file.readAsString();
        await ImportOldData.importOldSource(json);
      }
      return;
    }

    await appDb.bookSourceDao.insertBookSource(bookSourcesList: sources);
  }

  /// 恢复订阅源（对应原项目的 rssSources.json 恢复逻辑）
  static Future<void> _restoreRssSources(String dir) async {
    final sources = await _fileToList(
      dir,
      'rssSources.json',
      RssSource.fromJson,
    );
    if (sources == null || sources.isEmpty) return;

    // 使用 RssSourceDao 的统一批量插入方法
    await appDb.rssSourceDao.insertRssSource(rssSourcesList: sources);
  }

  /// 恢复 RSS 收藏（对应原项目的 rssStar.json 恢复逻辑）
  static Future<void> _restoreRssStars(String dir) async {
    final stars = await _fileToList(dir, 'rssStar.json', RssStar.fromJson);
    if (stars == null || stars.isEmpty) return;

    // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.rssStarDao.insertRssStar(starList: stars);
  }

  /// 恢复替换规则（对应原项目的 replaceRule.json 恢复逻辑）
  static Future<void> _restoreReplaceRules(String dir) async {
    final rules = await _fileToList(
      dir,
      'replaceRule.json',
      ReplaceRule.fromJson,
    );
    if (rules == null || rules.isEmpty) return;

    // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.replaceRuleDao.insertReplaceRule(replaceRulesList: rules);
    // 上游 Restore.kt:351：回写备份附带的编辑示例，并清掉本机失效的旧示例
    await ReplacePreviewConfig.saveImportedSamples(
      rules,
      rules.map((r) => r.id).toList(),
      clearMissing: true,
    );
  }

  /// 恢复搜索历史（对应原项目的 searchHistory.json 恢复逻辑）
  static Future<void> _restoreSearchKeywords(String dir) async {
    final keywords = await _fileToList(
      dir,
      'searchHistory.json',
      SearchKeyword.fromJson,
    );
    if (keywords == null || keywords.isEmpty) return;

    // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.searchKeywordDao.insertKeyword(keywordList: keywords);
  }

  /// 恢复源订阅（对应原项目的 sourceSub.json 恢复逻辑）
  static Future<void> _restoreRuleSubs(String dir) async {
    final subs = await _fileToList(dir, 'sourceSub.json', RuleSub.fromJson);
    if (subs == null || subs.isEmpty) return;

    // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.ruleSubDao.insertRuleSub(ruleSubList: subs);
  }

  /// 恢复 TXT 目录规则（对应原项目的 txtTocRule.json 恢复逻辑）
  static Future<void> _restoreTxtTocRules(String dir) async {
    final rules = await _fileToList(
      dir,
      'txtTocRule.json',
      TxtTocRule.fromJson,
    );
    if (rules == null || rules.isEmpty) return;

    // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.txtTocRuleDao.insertTxtTocRule(ruleList: rules);
  }

  /// 恢复 HTTP TTS（对应原项目的 httpTTS.json 恢复逻辑）
  static Future<void> _restoreHttpTTS(String dir) async {
    final ttsList = await _fileToList(dir, 'httpTTS.json', HttpTTS.fromJson);
    if (ttsList == null || ttsList.isEmpty) return;

    // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.httpTTSDao.insertHttpTTS(ttsList: ttsList);
  }

  /// 恢复词典规则（对应原项目的 dictRule.json 恢复逻辑）
  static Future<void> _restoreDictRules(String dir) async {
    final rules = await _fileToList(dir, 'dictRule.json', DictRule.fromJson);
    if (rules == null || rules.isEmpty) return;

    // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.dictRuleDao.insertDictRule(dictRuleList: rules);
  }

  /// 恢复定时任务（对应原项目的 autoTask.json 恢复逻辑）
  static Future<void> _restoreAutoTasks(String dir) async {
    final tasks = await _fileToList(
      dir,
      'autoTask.json',
      AutoTaskRule.fromJson,
    );
    if (tasks == null || tasks.isEmpty) return;

    // 批量 upsert（同 ID 覆盖，保留导入语义）
    await appDb.autoTaskDao.insertAll(tasks);
    // 恢复后刷新调度（对应上游 upsert 后的 AutoTaskScheduler.refresh）
    AutoTaskScheduler.instance.notifyDataChanged();
  }

  /// 恢复键盘辅助（对应原项目的 keyboardAssists.json 恢复逻辑）
  static Future<void> _restoreKeyboardAssists(String dir) async {
    final assists = await _fileToList(
      dir,
      'keyboardAssists.json',
      KeyboardAssist.fromJson,
    );
    if (assists == null || assists.isEmpty) return;

    // 上游恢复前先 deleteAll：保证恢复后与备份完全一致，本机独有条目不残留
    await appDb.keyboardAssistsDao.deleteAll();
    // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.keyboardAssistsDao.insertKeyboardAssist(assistList: assists);
  }

  /// 恢复阅读记录封面快照（对应上游 prepareRestoreReadRecord）
  ///
  /// 内容是内容寻址的 *.cover，文件名 MD5 跨端一致；只接受合法文件名，
  /// 不接受备份里伪造的路径（与 ZIP Slip 防护同理）。
  static Future<void> _restoreCoverSnapshots(String dir) async {
    final file = File('$dir/readRecordCovers.json');
    if (!await file.exists()) return;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return;
      final root = await AppPaths.ensureSub(ReadRecordCoverCache.directory);
      for (final entry in decoded.entries) {
        final name = entry.key;
        if (!RegExp(r'^[0-9a-fA-F]+\.cover$').hasMatch(name)) continue;
        final value = entry.value;
        if (value is! String) continue;
        final bytes = base64Decode(value);
        if (bytes.isEmpty) continue;
        await File('$root/$name').writeAsBytes(bytes);
      }
    } catch (e) {
      AppLog().put('恢复阅读记录封面失败', error: e);
    }
  }

  /// 恢复阅读记录（对应原项目的 readRecord.json 恢复逻辑）
  static Future<void> _restoreReadRecords(String dir) async {
    final records = await _fileToList(
      dir,
      'readRecord.json',
      ReadRecord.fromJson,
    );
    if (records == null || records.isEmpty) return;

    // 获取本机设备 ID
    final deviceId = await _getDeviceId();

    final existingByKey =
        <({String deviceId, String bookName, String author}), ReadRecord>{
          for (final record in await appDb.readRecordDao.all)
            (
              deviceId: record.deviceId,
              bookName: record.bookName,
              author: record.author,
            ): record,
        };
    final mergedRecords = <ReadRecord>[];

    for (final record in records) {
      // 旧备份的 deviceId 可能为空，归一化为当前设备 ID，避免生成重复记录
      // （对应上游 mergeRestoredReadRecord 的 androidId 归一化）。
      final normalized = record.deviceId.isEmpty
          ? record.copyWith(deviceId: deviceId)
          : record;

      final existing =
          existingByKey[(
            deviceId: normalized.deviceId,
            bookName: normalized.bookName,
            author: normalized.author,
          )];

      // 展示元数据取较新一侧（用户手改的书名/作者不被冲掉）
      var merged = normalized.withDisplayMetadata(existing);
      if (existing != null) {
        // 上游 ReadRecordMerge：进度快照取 lastRead 较新一侧，
        // 封面取非空，readTime 取最大值，resolvedAuthor 取非空。
        final newer = normalized.lastRead > existing.lastRead
            ? normalized
            : existing;
        merged = merged.copyWith(
          lastRead: newer.lastRead,
          lastChapterTitle: newer.lastChapterTitle,
          lastChapterIndex: newer.lastChapterIndex,
          lastChapterPos: newer.lastChapterPos,
          coverUrl: normalized.coverUrl?.isNotEmpty == true
              ? normalized.coverUrl
              : existing.coverUrl,
          resolvedAuthor: normalized.resolvedAuthor?.isNotEmpty == true
              ? normalized.resolvedAuthor
              : existing.resolvedAuthor,
          readTime: [
            normalized.readTime,
            existing.readTime,
          ].reduce((a, b) => a > b ? a : b),
        );
      }

      mergedRecords.add(merged);
    }
    if (mergedRecords.isNotEmpty) {
      await appDb.readRecordDao.insertReadRecord(recordList: mergedRecords);
    }
  }

  /// 恢复服务器配置（对应原项目的 servers.json 恢复逻辑，加密）
  static Future<void> _restoreServers(String dir, BackupAES aes) async {
    try {
      final file = File('$dir/servers.json');
      if (!await file.exists()) return;

      var json = await file.readAsString();

      // 如果不是 JSON 数组，说明是加密的
      if (!json.trim().startsWith('[')) {
        json = aes.decryptStr(json);
      }

      final servers = await JsonExtensions.decodeInIsolate(json) as List;
      final serverList = servers.map((s) => Server.fromJson(s)).toList();

      // 批量插入（单事务，避免逐条 await 的 N 次事务开销）
      await appDb.serverDao.insertServer(serverList: serverList);
    } catch (e) {
      AppLog().put('恢复服务器配置出错\n$e', error: e);
    }
  }

  /// 恢复 Cookie（对应原项目 Restore.kt parseCookieBackup）
  ///
  /// Cookie 即登录态，备份里是**加密**的。若备份含 Cookie 却没设密码，
  /// 这里**向上抛错**而不是静默跳过——否则用户以为恢复成功了，
  /// 登录态其实悄悄丢了（对应原项目 cookie_backup_password_required）。
  static Future<void> _restoreCookies(
    String dir,
    BackupAES aes,
    bool lanTransfer,
  ) async {
    // 局域网传输的包不恢复 Cookie：登录态属于原设备，不应被带到别处
    if (lanTransfer) return;

    final file = File('$dir/cookies.json');
    if (!await file.exists()) return;

    final password = LocalConfig.password;
    if (password == null || password.isEmpty) {
      throw Exception(AppI18n.t('cookie_backup_password_required'));
    }

    try {
      var json = await file.readAsString();

      // 不是 JSON 数组说明是加密的（与 servers.json 同一判断方式）
      if (!json.trim().startsWith('[')) {
        json = aes.decryptStr(json);
      }

      final list = await JsonExtensions.decodeInIsolate(json) as List;
      final cookieList = list
          .map((c) => cookie_entity.Cookie.fromJson(c as Map<String, dynamic>))
          .toList();

      await appDb.cookieDao.insertCookie(cookieList: cookieList);
    } catch (e) {
      AppLog().put('恢复 Cookie 出错\n$e', error: e);
    }
  }

  /// 恢复运行时源缓存（对应原项目 Restore.kt parseRuntimeSourceCacheBackup）
  ///
  /// 两点安全约束：
  /// 1. 只接受白名单前缀的 key，避免把无关缓存（甚至敏感数据）写回
  /// 2. 同 key 出现多条时保留 deadline 最大的一条（对应原项目 latestByKey）
  static Future<void> _restoreRuntimeSourceCaches(
    String dir,
    BackupAES aes,
    bool lanTransfer,
  ) async {
    // 同 Cookie：书源变量与登录头属原设备，局域网传输时不恢复
    if (lanTransfer) return;

    final file = File('$dir/runtimeSourceCache.json');
    if (!await file.exists()) return;

    final password = LocalConfig.password;
    if (password == null || password.isEmpty) {
      throw Exception(AppI18n.t('source_variables_backup_password_required'));
    }

    try {
      var json = await file.readAsString();
      if (!json.trim().startsWith('[')) {
        json = aes.decryptStr(json);
      }

      final list = await JsonExtensions.decodeInIsolate(json) as List;
      final latest = <String, cache_entity.Cache>{};
      for (final item in list) {
        final cache = cache_entity.Cache.fromJson(item as Map<String, dynamic>);
        if (!CacheDao.isRuntimeSourceCacheKey(cache.key)) continue;
        final exist = latest[cache.key];
        if (exist == null || cache.deadline > exist.deadline) {
          latest[cache.key] = cache;
        }
      }

      await appDb.cacheDao.insert(
        cachesList: latest.values.map((c) => c.toCompanion()).toList(),
      );
    } catch (e) {
      AppLog().put('恢复运行时源缓存出错\n$e', error: e);
    }
  }

  /// 恢复直链上传规则（对应原项目的 DirectLinkUpload.ruleFileName 恢复逻辑）
  static Future<void> _restoreDirectLinkUpload(String dir) async {
    try {
      final file = File('$dir/${DirectLinkUpload.ruleFileName}');
      if (!await file.exists()) return;

      final json = await file.readAsString();

      // 保存到 ACache（对应原项目 ACache.get(cacheDir = false).put）
      final aCache = await ACache.get(
        cacheName: DirectLinkUpload.ruleFileName,
        inCacheDir: false, // filesDir
      );
      await aCache.put(DirectLinkUpload.ruleFileName, json);
    } catch (e) {
      AppLog().put('恢复直链上传出错\n$e', error: e);
    }
  }

  /// 恢复主题配置（对应原项目的 ThemeConfig.configFileName 恢复逻辑）
  ///
  /// 对应原项目 Restore.kt Line 206-214:
  ///   FileUtils.delete(ThemeConfig.configFilePath)
  ///   copyTo(File(ThemeConfig.configFilePath))
  ///   ThemeConfig.upConfig()
  ///
  /// **关键**: 必须使用 `ThemeConfig.configFilePath` 而非硬编码路径，
  /// 否则在 Windows/macOS/Linux 桌面端会写到错误位置。
  static Future<void> _restoreThemeConfig(String dir) async {
    try {
      final srcFile = File('$dir/${ThemeConfig.configFileName}');
      if (!await srcFile.exists()) return;

      // 获取目标文件路径（直接复用 ThemeConfig 提供的路径，保证桌面端兼容）
      final destPath = await ThemeConfig.configFilePath;
      final destFile = File(destPath);

      // 确保父目录存在
      final destDir = path.dirname(destPath);
      if (!Directory(destDir).existsSync()) {
        await Directory(destDir).create(recursive: true);
      }

      // 删除旧配置文件并复制新文件
      if (await destFile.exists()) {
        await destFile.delete();
      }
      await srcFile.copy(destPath);

      // 更新配置（对应原项目 ThemeConfig.upConfig）
      await ThemeConfig.upConfig();
    } catch (e) {
      AppLog().put('恢复主题出错\n$e', error: e);
    }
  }

  /// 恢复封面配置（对应原项目的 BookCover.configFileName 恢复逻辑）
  static Future<void> _restoreCoverConfig(String dir) async {
    try {
      final file = File('$dir/${BookCover.configFileName}');
      if (!await file.exists()) return;

      final json = await file.readAsString();

      // 保存封面规则到缓存（对应原项目 BookCover.saveCoverRule）
      await BookCover.saveCoverRule(json);
    } catch (e) {
      AppLog().put('恢复封面规则出错\n$e', error: e);
    }
  }

  /// 恢复阅读配置（对应原项目的 ReadBookConfig 恢复逻辑）
  static Future<void> _restoreReadConfig(String dir) async {
    // 恢复主配置
    try {
      final srcFile = File('$dir/${ReadBookConfig.configFileName}');
      if (await srcFile.exists()) {
        // 获取目标文件路径
        final destPath = await ReadBookConfig.configFilePath;
        // 确保父目录存在
        final destDir = path.dirname(destPath);
        if (!Directory(destDir).existsSync()) {
          Directory(destDir).createSync(recursive: true);
        }
        final destFile = File(destPath);

        // 删除旧配置文件并复制新文件
        if (await destFile.exists()) {
          await destFile.delete();
        }
        await srcFile.copy(destPath);

        // 初始化配置
        await ReadBookConfig.initConfigs();
      }
    } catch (e) {
      AppLog().put('恢复阅读界面出错\n$e', error: e);
    }

    // 恢复共享配置
    try {
      final srcFile = File('$dir/${ReadBookConfig.shareConfigFileName}');
      if (await srcFile.exists()) {
        // 获取目标文件路径
        final destPath = await ReadBookConfig.shareConfigFilePath;
        // 确保父目录存在
        final destDir = path.dirname(destPath);
        if (!Directory(destDir).existsSync()) {
          Directory(destDir).createSync(recursive: true);
        }
        final destFile = File(destPath);

        // 删除旧配置文件并复制新文件
        if (await destFile.exists()) {
          await destFile.delete();
        }
        await srcFile.copy(destPath);

        // 初始化共享配置，但**不要**在这里归一化下划线：
        // 恢复流程稍后才会写入 readStyleSelect，上游 #1395 正是修这个顺序问题。
        await ReadBookConfig.initShareConfig(normalizeUnderline: false);
      }
    } catch (e) {
      AppLog().put('恢复阅读界面出错\n$e', error: e);
    }
  }

  /// 恢复独立视频偏好 XML（对应上游 readPreferenceSnapshot("videoConfig")）
  ///
  /// 只接受 5 个已知 key，避免上游备份里的未知键污染本端配置。
  static Future<void> _restoreVideoConfig(String dir) async {
    try {
      final file = File('$dir/videoConfig.xml');
      if (!await file.exists()) return;
      final xml = await file.readAsString();
      final itemPattern = RegExp(
        r'<item name="([^"]+)"\s+type="([^"]+)">(.*?)</item>',
        multiLine: true,
        dotAll: true,
      );
      final allowed = {
        VideoPlayConfig.keyAutoPlay,
        VideoPlayConfig.keyStartFull,
        VideoPlayConfig.keyDefaultFloatWindow,
        VideoPlayConfig.keyFullBottomProgressBar,
        VideoPlayConfig.keyLongPressSpeed,
      };
      final prefs = AppConfig.instance.prefs;
      for (final match in itemPattern.allMatches(xml)) {
        final key = match.group(1);
        final type = match.group(2);
        final value = match.group(3)?.trim();
        if (key == null || !allowed.contains(key) || value == null) continue;
        if (type == 'boolean') {
          await prefs.setBool(key, value.toLowerCase() == 'true');
        } else if (type == 'int' || type == 'long') {
          final parsed = int.tryParse(value);
          if (parsed != null) await prefs.setInt(key, parsed);
        }
      }
    } catch (e) {
      AppLog().put('恢复视频配置失败', error: e);
    }
  }

  /// 恢复 SharedPreferences 配置（对应原项目的 config.xml 恢复逻辑）
  static Future<void> _restoreSharedPreferences(
    String dir,
    BackupAES aes, {
    String? restoredFont,
  }) async {
    try {
      final file = File('$dir/config.xml');
      if (!await file.exists()) return;

      final xml = await file.readAsString();

      // 解析 XML
      // 使用简单的正则表达式提取 <item> 元素
      final itemPattern = RegExp(
        r'<item name="([^"]+)"\s+type="([^"]+)">(.*?)</item>',
        multiLine: true,
        dotAll: true,
      );

      final prefs = AppConfig.instance.prefs;

      for (final match in itemPattern.allMatches(xml)) {
        final key = match.group(1);
        final type = match.group(2);
        final value = match.group(3)?.trim();

        if (key == null || type == null || value == null) continue;

        // 检查是否应该忽略该键
        if (!BackupConfig.keyIsNotIgnore(key)) continue;

        if (key == PreferKey.webDavPassword) {
          // 解密密码
          try {
            final decrypted = aes.decryptStr(value);
            await prefs.setString(key, decrypted);
          } catch (e) {
            // 解密失败，检查是否已有密码
            final existingPassword = prefs.getString(key);
            if (existingPassword == null || existingPassword.isEmpty) {
              await prefs.setString(key, value);
            }
          }
        } else {
          switch (type) {
            case 'int':
              final intValue = int.tryParse(value);
              if (intValue != null) {
                await prefs.setInt(key, intValue);
              }
              break;
            case 'boolean':
              await prefs.setBool(key, value.toLowerCase() == 'true');
              break;
            case 'float':
            case 'double':
              final doubleValue = double.tryParse(value);
              if (doubleValue != null) {
                await prefs.setDouble(key, doubleValue);
              }
              break;
            case 'long':
              final longValue = int.tryParse(value);
              if (longValue != null) {
                await prefs.setInt(key, longValue);
              }
              break;
            case 'string':
              if (key == PreferKey.coverFont) {
                // 封面字体：优先用 mediaAssets.json 恢复出的新路径；
                // 否则旧路径文件仍存在就保留，避免误清空用户字体。
                if (restoredFont != null) {
                  await prefs.setString(key, restoredFont);
                } else if (value.isNotEmpty && await File(value).exists()) {
                  await prefs.setString(key, value);
                } else {
                  await prefs.setString(key, '');
                }
                break;
              }
              await prefs.setString(key, value);
              break;
          }
        }
      }
    } catch (e) {
      // 原项目此处无 AppLog.put，忽略
    }
  }

  /// 获取本机设备 ID（对应原项目的 androidId）
  ///
  /// 使用 SharedPreferences 存储一个随机生成的设备 ID
  /// 如果不存在则生成一个新的
  static Future<String> _getDeviceId() async {
    try {
      final prefs = LocalConfig.prefs;
      var deviceId = prefs.getString('deviceId');

      if (deviceId == null || deviceId.isEmpty) {
        // 生成随机设备 ID
        deviceId = 'flutter_${DateTime.now().millisecondsSinceEpoch}';
        await prefs.setString('deviceId', deviceId);
      }

      return deviceId;
    } catch (e) {
      return 'unknown';
    }
  }
}
