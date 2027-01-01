import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 应用文件系统路径的统一入口。
///
/// 历史实现在各业务文件里直接调用 `getApplicationDocumentsDirectory()`
/// 并硬编码 `'legado'` 作为子目录，导致三个问题：
///
/// 1. **Windows 上污染「文档」目录**：正文缓存落在 `<文档>/legado/book_cache`，
///    日志甚至直接写到文档根目录（`<文档>/log`）；
/// 2. **品牌不一致**：目录沿用原项目的 `legado`，本项目品牌为 legava；
/// 3. **无法收口**：更换存储位置需要修改几十个文件。
///
/// 收口之后的位置：
///
/// | 平台 | 根目录 |
/// | --- | --- |
/// | Windows | `%LOCALAPPDATA%\legava`（本机、不参与漫游与云同步） |
/// | Android / iOS | `<应用文档目录>/legava`（应用私有，卸载即清理） |
///
/// 对应原 Android 项目 `App.INSTANCE.externalFiles`，语义同样是
/// 「应用专属、可再生成的数据区」。
class AppPaths {
  AppPaths._();

  /// 统一的数据根目录名。
  ///
  /// 早期实现沿用了 legado 这个名字；本项目品牌为 legava，目录随之统一。
  static const String rootDirName = 'legava';

  /// 迁移完成标记文件名。
  static const String _migrationMarker = '.migrated';

  static String? _rootCache;

  /// 测试用根目录覆盖值（null 表示按平台解析）。
  static String? _rootOverride;

  /// 应用数据根目录。
  ///
  /// 首次调用后会缓存，进程内后续调用不再有 IO。
  static Future<String> get root async {
    final override = _rootOverride;
    if (override != null) return override;
    final cached = _rootCache;
    if (cached != null) return cached;
    final resolved = await _resolveRoot();
    _rootCache = resolved;
    return resolved;
  }

  static Future<String> _resolveRoot() async {
    // flutter test 每个测试文件是独立 flutter_tester 进程；按 pid 隔离，
    // 避免 unawaited 的配置写入并发抢同一个 .tmp 并残留到真实用户目录。
    if (Platform.environment['FLUTTER_TEST'] == 'true') {
      return p.join(Directory.systemTemp.path, 'legava_flutter_test_$pid');
    }
    if (Platform.isWindows) {
      final localAppData = Platform.environment['LOCALAPPDATA'];
      if (localAppData != null && localAppData.isNotEmpty) {
        return p.join(localAppData, rootDirName);
      }
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null && userProfile.isNotEmpty) {
        return p.join(userProfile, 'AppData', 'Local', rootDirName);
      }
    }
    final docs = await getApplicationDocumentsDirectory();
    return p.join(docs.path, rootDirName);
  }

  /// 清除 [root] 的进程内缓存（仅测试使用）。
  static void resetCacheForTest() => _rootCache = null;

  /// 覆盖 [root] 的返回值（仅测试使用）。
  ///
  /// 测试环境不应读写真实的应用数据目录；传入临时目录即可把
  /// `book_cache` 等子目录全部重定向到沙箱。传 null 恢复平台默认值。
  static void setRootForTest(String? path) {
    _rootOverride = path;
    _rootCache = null;
  }

  // ==================== 子目录 ====================

  /// 根目录下名为 [name] 的子目录路径（不保证已存在）。
  static Future<String> sub(String name) async => p.join(await root, name);

  /// 根目录下名为 [name] 的子目录路径，并保证其已存在。
  static Future<String> ensureSub(String name) async {
    final dir = Directory(await sub(name));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  /// 正文与图片缓存：`book_cache`
  ///
  /// 对应原项目 `BookHelp.cacheFolderName`。
  static Future<String> get bookCacheDir => sub('book_cache');

  /// EPUB 本地副本：`epub`
  ///
  /// 对应原项目 `BookHelp.cacheEpubFolderName`，与 [bookCacheDir] 同级。
  static Future<String> get epubCacheDir => ensureSub('epub');

  /// 阅读/主题配置：`config`
  static Future<String> get configDir => ensureSub('config');

  /// 阅读背景图：`bg`
  static Future<String> get bgDir => ensureSub('bg');

  /// 主题背景图（日间）：`bgImage`
  static Future<String> get bgImageDir => ensureSub('bgImage');

  /// 主题背景图（夜间）：`bgImageN`
  static Future<String> get bgImageNDir => ensureSub('bgImageN');

  /// 书籍封面：`covers`
  ///
  /// 旧实现按平台分别写 `<文档>/covers` 或 Android externalFiles/covers，
  /// 现在统一收口到应用数据根目录下，避免桌面端污染用户文档目录。
  static Future<String> get coversDir => ensureSub('covers');

  /// 导入字体：`font`
  static Future<String> get fontDir => ensureSub('font');

  /// 普通缓存（`cache`，含 httpTTS 等）
  static Future<String> get cacheDir => ensureSub('cache');

  /// 文件日志：`log`
  static Future<String> get logDir => ensureSub('log');

  /// 本地备份：`backup`
  static Future<String> get backupDir => ensureSub('backup');

  /// 导出文件：`export`
  ///
  /// Android 优先放到「下载/legava」，方便用户在文件管理器里找到；
  /// iOS 与其它平台放到应用数据根目录下的 `export`。桌面端保存位置
  /// 由文件选择对话框决定，不使用此目录。
  static Future<String> get exportDir async {
    if (Platform.isAndroid) {
      try {
        final downloads = await getDownloadsDirectory();
        if (downloads != null) {
          final dir = Directory(p.join(downloads.path, rootDirName));
          if (!await dir.exists()) {
            await dir.create(recursive: true);
          }
          return dir.path;
        }
      } catch (_) {
        // 无下载目录权限时回落到应用数据目录
      }
    }
    return ensureSub('export');
  }

  /// 数据库：`data/db`
  static Future<String> get databaseDir => ensureSub(p.join('data', 'db'));

  // ==================== 旧布局迁移 ====================

  /// 把旧版分散在各处的目录迁移到 [root] 下。
  ///
  /// 只在启动时调用一次（见 `AppPaths.migrateLegacyLayout` 的调用点），
  /// 完成后写入标记文件 [_migrationMarker]，之后不再重复。
  /// 任何一步失败都不影响启动；未迁移成功的旧数据仍留在原处。
  static Future<void> migrateLegacyLayout() async {
    try {
      final target = await root;
      final docs = await getApplicationDocumentsDirectory();

      // iOS 开启 UIFileSharingEnabled 后，Documents 会在「文件」App 的
      // 「我的 iPhone → 新阅」中可见；显式创建 <Documents>/legava 与默认
      // import 子目录，保证即使用户尚未导入任何文件，目录也存在且可见。
      await Directory(target).create(recursive: true);
      await ensureSub('import');

      // 封面迁移后来才加入，必须独立于早期 .migrated 标记执行；
      // _copyContents 跳过已存在文件，重复执行是幂等的。
      await _migrateLegacyCovers();

      final marker = File(p.join(target, _migrationMarker));
      if (await marker.exists()) return;
      var migrated = false;

      // 1) 旧品牌目录：各平台 <docs>/legado → 新根目录。
      //    目录内部结构保持不变（book_cache / epub / config / bg ...），
      //    因此逐条目搬运即可无损对接。
      final legacyBrand = Directory(p.join(docs.path, 'legado'));
      if (await legacyBrand.exists()) {
        await _moveContents(legacyBrand, Directory(target));
        migrated = true;
      }

      // 2) Windows 上曾直接写在文档根目录的日志与备份。
      if (Platform.isWindows) {
        for (final entry in <String, String>{
          'log': 'log',
          'backup': 'backup',
        }.entries) {
          final src = Directory(p.join(docs.path, entry.key));
          if (await src.exists()) {
            await _moveContents(src, Directory(p.join(target, entry.value)));
            migrated = true;
          }
        }

        // 3) 数据库在桌面端曾放在可执行文件同级目录。
        //    那里通常不可写（安装到 Program Files），且会让卸载连带删库，
        //    因此改为「复制」而不是移动：源文件缺失或只读都不会中断启动。
        final exeDbDir = Directory(
          p.join(p.dirname(Platform.resolvedExecutable), 'data', 'db'),
        );
        if (await exeDbDir.exists()) {
          await _copyContents(exeDbDir, Directory(await databaseDir));
          migrated = true;
        }
      }

      // 4) 数据库文件名从 legado.db 统一为 legava.db。
      await _renameLegacyDatabase(target);

      if (migrated) {
        await marker.writeAsString('${DateTime.now().toIso8601String()}\n');
      }
    } catch (_) {
      // 迁移是尽力而为：失败不应阻塞启动
    }
  }

  /// 把旧封面目录内容复制到统一目录。
  ///
  /// 复制而非移动：历史 Book.coverUrl 是绝对路径，移动会让老书籍封面失效。
  static Future<void> _migrateLegacyCovers() async {
    try {
      final target = Directory(await coversDir);
      final docs = await getApplicationDocumentsDirectory();
      final sources = <Directory>[Directory(p.join(docs.path, 'covers'))];
      if (Platform.isAndroid) {
        try {
          final external = await getExternalStorageDirectory();
          if (external != null) {
            sources.add(Directory(p.join(external.path, 'covers')));
          }
        } catch (_) {}
      }
      for (final source in sources) {
        if (await source.exists() &&
            p.absolute(source.path) != p.absolute(target.path)) {
          await _copyContents(source, target);
        }
      }
    } catch (_) {
      // 迁移是尽力而为：失败不应阻塞启动
    }
  }

  /// 把旧的 legado.db 改名为 legava.db。
  ///
  /// SQLite 处于 WAL 模式时还会产生 `-wal` / `-shm` 两个副文件，
  /// 必须与主库一并重命名，否则新库会表现为空书架。
  static Future<void> _renameLegacyDatabase(String root) async {
    const legacyName = 'legado.db';
    const currentName = 'legava.db';

    final dbDir = Directory(p.join(root, 'data', 'db'));
    if (!await dbDir.exists()) return;

    if (!await File(p.join(dbDir.path, legacyName)).exists()) return;
    if (await File(p.join(dbDir.path, currentName)).exists()) return;

    for (final suffix in const ['', '-wal', '-shm']) {
      final src = File(p.join(dbDir.path, '$legacyName$suffix'));
      if (!await src.exists()) continue;
      try {
        await src.rename(p.join(dbDir.path, '$currentName$suffix'));
      } catch (_) {}
    }
  }

  /// 把 [src] 下的每个条目搬到 [dst] 同名位置。
  ///
  /// 目标已存在时不覆盖（旧版和新版可能同时存在，保留先到的那份）。
  static Future<void> _moveContents(Directory src, Directory dst) async {
    if (!await dst.exists()) {
      await dst.create(recursive: true);
    }
    await for (final entity in src.list()) {
      final target = p.join(dst.path, p.basename(entity.path));
      if (await FileSystemEntity.type(target) !=
          FileSystemEntityType.notFound) {
        continue;
      }
      try {
        await entity.rename(target);
      } catch (_) {
        // 跨卷 rename 会失败，退回复制后删除
        try {
          if (entity is File) {
            await entity.copy(target);
            await entity.delete();
          } else if (entity is Directory) {
            await _copyContents(entity, Directory(target));
            await entity.delete(recursive: true);
          }
        } catch (_) {}
      }
    }
  }

  /// 递归复制 [src] 到 [dst]，跳过目标中已存在的条目。
  static Future<void> _copyContents(Directory src, Directory dst) async {
    if (!await dst.exists()) {
      await dst.create(recursive: true);
    }
    await for (final entity in src.list()) {
      final target = p.join(dst.path, p.basename(entity.path));
      try {
        if (entity is File) {
          if (await File(target).exists()) continue;
          await entity.copy(target);
        } else if (entity is Directory) {
          await _copyContents(entity, Directory(target));
        }
      } catch (_) {}
    }
  }
}
