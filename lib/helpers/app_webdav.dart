/// WebDav帮助类 - 对应原项目的 help/AppWebDav.kt
///
/// 功能：
/// - WebDav同步配置
/// - 书籍进度同步
/// - 导出文件同步
/// - 备份恢复
///
/// 注意：WebDav初始化会访问网络，不要放到主线程
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data'; // Uint8List

import 'package:flutter/widgets.dart'; // VoidCallback

import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart';

import '../data/entities/book.dart';
import '../data/entities/book_progress.dart';
import '../libs/webdav/webdav.dart';
import '../utils/network_utils.dart';
import '../utils/alphanum_comparator.dart'; // AlphanumComparator（自然排序）
import '../utils/string_extensions.dart'; // normalizeFileName
// replaceReservedChar
import '../helpers/config/app_config.dart'; // AppConfig
import '../helpers/storage/backup.dart'; // Backup
import '../helpers/storage/restore.dart'; // Restore
import '../models/remote/remote_book_webdav.dart'; // RemoteBookWebDav
import '../utils/app_paths.dart'; // AppPaths

/// WebDav帮助类
class AppWebDav {
  /// 单例实例
  static final AppWebDav _instance = AppWebDav._internal();

  factory AppWebDav() => _instance;

  AppWebDav._internal();

  /// 默认WebDav URL（坚果云）
  static const String defaultWebDavUrl = 'https://dav.jianguoyun.com/dav/';

  /// 授权信息（使用libs/webdav的Authorization）
  ///
  /// 对应原项目 AppWebDav.kt Line 46-47:
  ///   var authorization: Authorization? = null
  ///       private set
  Authorization? _authorization;

  /// 公开 getter（对应原项目 public getter）
  Authorization? get authorization => _authorization;

  /// 默认书籍 WebDAV 管理器（对应原项目 Line 49）
  RemoteBookWebDav? defaultBookWebDav;

  /// 根WebDav URL
  ///
  /// 对应原项目 AppWebDav.kt Line 61-72:
  ///   private val rootWebDavUrl: String
  ///       get() { ... }
  String? _rootWebDavUrl;

  /// 公开 getter（对应原项目 public getter）
  ///
  /// 注意：原项目中 rootWebDavUrl 是计算属性（每次调用都重新计算），
  /// Flutter 实现中为缓存值（在 init/upConfig 时设置）。
  /// 如需与原项目一致的计算行为，可调用方自行处理。
  String? get rootWebDavUrl => _rootWebDavUrl;

  /// 书籍进度URL
  String get _bookProgressUrl => '${_rootWebDavUrl}bookProgress/';

  /// 导出文件URL
  String get _exportsWebDavUrl => '${_rootWebDavUrl}books/';

  /// 背景图片URL
  String get _bgWebDavUrl => '${_rootWebDavUrl}background/';

  /// 是否已初始化
  bool get isOk => _authorization != null;

  /// 是否为坚果云（对应原项目 AppWebDav.isJianGuoYun）
  bool get isJianGuoYun {
    final configUrl = AppConfig.instance.webDavUrl?.trim();
    final url = (configUrl == null || configUrl.isEmpty)
        ? defaultWebDavUrl
        : configUrl;
    return url.toLowerCase().startsWith(defaultWebDavUrl.toLowerCase());
  }

  /// 初始化WebDav
  ///
  /// [url] WebDav服务器URL
  /// [username] 用户名
  /// [password] 密码
  ///
  /// 返回: 是否初始化成功
  ///
  /// 对应原项目 rootWebDavUrl getter L61-72:
  ///   configUrl = appCtx.getPrefString(PreferKey.webDavUrl)?.trim()
  ///   url = if (configUrl.isNullOrEmpty()) defaultWebDavUrl else configUrl
  ///   if (!url.endsWith("/")) url = "${url}/"
  ///   AppConfig.webDavDir?.trim()?.let { if (it.isNotEmpty()) url = "${url}${it}/" }
  Future<bool> init({
    String? url,
    required String username,
    required String password,
  }) async {
    try {
      // 构建根URL（对应原项目 rootWebDavUrl getter）
      var rootUrl = (url?.trim().isNotEmpty == true)
          ? url!.trim()
          : defaultWebDavUrl;
      if (!rootUrl.endsWith('/')) rootUrl = '$rootUrl/';

      // 拼接 webDavDir 子路径（对应原项目 L66-70: AppConfig.webDavDir?.trim()?.let）
      final webDavDir = AppConfig.instance.webDavDir?.trim();
      if (webDavDir != null && webDavDir.isNotEmpty) {
        rootUrl = '$rootUrl$webDavDir/';
      }

      _rootWebDavUrl = rootUrl;

      // 创建授权信息（使用libs/webdav的Authorization）
      final auth = Authorization(username: username, password: password);

      // 验证授权并创建目录
      await _checkAuthorization(auth);

      // 创建必要的目录
      await WebDav(_rootWebDavUrl!, auth).makeAsDir();
      await WebDav(_bookProgressUrl, auth).makeAsDir();
      await WebDav(_exportsWebDavUrl, auth).makeAsDir();
      await WebDav(_bgWebDavUrl, auth).makeAsDir();

      _authorization = auth;
      return true;
    } catch (e) {
      _authorization = null;
      _rootWebDavUrl = null;
      return false;
    }
  }

  /// 检查授权是否有效
  ///
  /// 对应原项目 Line 94-101: checkAuthorization
  /// 授权失败时清除已保存的密码（对应原项目 Line 97: appCtx.removePref）
  Future<void> _checkAuthorization(Authorization auth) async {
    if (!await WebDav(_rootWebDavUrl!, auth).check()) {
      // 清除密码（对应原项目 Line 97: appCtx.removePref(PreferKey.webDavPassword)）
      AppConfig.instance.webDavPassword = null;
      throw Exception('WebDav授权验证失败');
    }
  }

  /// 更新配置（对应原项目 Line 74-92）
  ///
  /// 从 AppConfig 读取 WebDAV 配置并初始化
  Future<void> upConfig() async {
    try {
      _authorization = null;
      defaultBookWebDav = null;
      _rootWebDavUrl = null;

      final account = AppConfig.instance.webDavAccount;
      final password = AppConfig.instance.webDavPassword;

      if (account != null &&
          account.isNotEmpty &&
          password != null &&
          password.isNotEmpty) {
        // 从 AppConfig 读取 WebDAV URL 并设置 _rootWebDavUrl
        var rootUrl = AppConfig.instance.webDavUrl?.trim();
        if (rootUrl == null || rootUrl.isEmpty) {
          rootUrl = defaultWebDavUrl;
        }
        if (!rootUrl.endsWith('/')) rootUrl = '$rootUrl/';

        // 添加子目录（如果配置了）（对应原项目 Line 66-70: AppConfig.webDavDir）
        final webDavDir = AppConfig.instance.webDavDir?.trim();
        if (webDavDir != null && webDavDir.isNotEmpty) {
          rootUrl = '$rootUrl$webDavDir/';
        }

        _rootWebDavUrl = rootUrl;

        final auth = Authorization(username: account, password: password);
        await _checkAuthorization(auth);

        // 创建必要的目录
        await WebDav(_rootWebDavUrl!, auth).makeAsDir();
        await WebDav(_bookProgressUrl, auth).makeAsDir();
        await WebDav(_exportsWebDavUrl, auth).makeAsDir();
        await WebDav(_bgWebDavUrl, auth).makeAsDir();

        // 初始化默认书籍 WebDAV 管理器
        final rootBooksUrl = '${_rootWebDavUrl}books/';
        defaultBookWebDav = RemoteBookWebDav(
          rootBookUrl: rootBooksUrl,
          authorization: WebDavAuthorization(
            username: account,
            password: password,
          ),
        );

        _authorization = auth;
      }
    } catch (_) {}
  }

  /// 检查是否已配置WebDav
  bool isConfigured() {
    return isOk;
  }

  /// 同步书籍进度（静态方法，对应原项目 AppWebDav.uploadBookProgress）
  ///
  /// [book] 书籍对象
  /// [toast] 是否显示提示
  /// [onSuccess] 上传成功回调（对应原项目 onSuccess 参数）
  ///
  /// 返回: 是否成功
  static Future<bool> uploadBookProgress(
    Book book, {
    bool toast = false,
    VoidCallback? onSuccess,
  }) {
    return _instance._uploadBookProgress(
      book,
      toast: toast,
      onSuccess: onSuccess,
    );
  }

  /// 同步书籍进度（实例方法）
  ///
  /// 对应原项目: AppWebDav.uploadBookProgress(book: Book, toast: Boolean, onSuccess: (() -> Unit)?)
  ///
  /// [book] 书籍对象
  /// [toast] 是否显示提示
  /// [onSuccess] 上传成功回调（对应原项目 onSuccess 参数）
  ///
  /// 返回: 是否成功
  Future<bool> _uploadBookProgress(
    Book book, {
    bool toast = false,
    VoidCallback? onSuccess,
  }) async {
    final auth = _authorization;
    if (auth == null) return false;

    // 检查AppConfig.syncBookProgress配置（对应原项目 L248）
    if (!(AppConfig.instance.prefs.getBool('syncBookProgress') ?? true)) {
      return false;
    }

    if (!await NetworkUtils.isAvailable()) return false;

    try {
      // 创建BookProgress对象
      final bookProgress = BookProgress.fromBook(book);
      final json = jsonEncode(bookProgress.toJson());

      // 构建URL
      final url = _getProgressUrl(book.name, book.author);

      // 上传JSON数据
      final jsonBytes = utf8.encode(json);
      await WebDav(
        url,
        auth,
      ).uploadFile(jsonBytes, contentType: 'application/json');

      // 更新书籍同步时间
      book.syncTime = DateTime.now().millisecondsSinceEpoch;

      // 上传成功后调用回调（对应原项目 onSuccess?.invoke()）
      onSuccess?.call();

      return true;
    } catch (e) {
      // 记录日志（对应原项目 Line 259: AppLog.put(..., toast)）
      AppLog().put('上传进度失败', error: e, toast: toast);
      return false;
    }
  }

  /// 获取书籍进度
  ///
  /// 对应原项目: AppWebDav.getBookProgress(book: Book)
  ///
  /// [book] 书籍对象
  ///
  /// 返回: 书籍进度，失败返回null
  Future<BookProgress?> getBookProgress(Book book) async {
    final auth = _authorization;
    if (auth == null) return null;

    try {
      final url = _getProgressUrl(book.name, book.author);

      // 下载JSON数据
      final bytes = await WebDav(url, auth).download();
      final json = utf8.decode(bytes);

      // 解析JSON
      try {
        final progressMap = jsonDecode(json) as Map<String, dynamic>;
        return BookProgress.fromJson(progressMap);
      } catch (_) {}
    } catch (e) {
      // 记录日志（对应原项目 AppLog.put）
      AppLog().put('获取书籍进度失败', error: e);
    }

    return null;
  }

  /// 获取进度文件URL
  String _getProgressUrl(String name, String author) {
    return '$_bookProgressUrl${_getProgressFileName(name, author)}';
  }

  /// 获取进度文件名
  String _getProgressFileName(String name, String author) {
    // 替换保留字符并规范化文件名
    final fileName = '${name}_$author'.normalizeFileName();
    final safeName = Uri.encodeComponent(fileName);
    return '$safeName.json';
  }

  /// 上传导出文件
  ///
  /// 对应原项目: AppWebDav.exportWebDav(byteArray: ByteArray, fileName: String)
  ///
  /// [bytes] 文件字节数组
  /// [fileName] 文件名
  Future<void> exportWebDavBytes(Uint8List bytes, String fileName) async {
    final auth = _authorization;
    if (auth == null) return;

    if (!await NetworkUtils.isAvailable()) return;

    try {
      // 构建URL
      final putUrl = '$_exportsWebDavUrl$fileName';

      // 上传文件
      await WebDav(putUrl, auth).uploadFile(bytes, contentType: 'text/plain');
    } catch (e) {
      // 记录日志（对应原项目 AppLog.put）
      AppLog().put('WebDav 导出失败', error: e);
    }
  }

  /// 上传导出文件（从文件路径）
  ///
  /// [filePath] 本地文件路径
  /// [fileName] 文件名
  Future<void> uploadExportFile(String filePath, String fileName) async {
    final auth = _authorization;
    if (auth == null) return;

    if (!await NetworkUtils.isAvailable()) return;

    try {
      final file = File(filePath);
      if (!await file.exists()) {
        return;
      }

      // 读取文件内容
      final bytes = await file.readAsBytes();

      // 构建URL
      final putUrl = '$_exportsWebDavUrl$fileName';

      // 上传文件
      await WebDav(putUrl, auth).uploadFile(bytes, contentType: 'text/plain');
    } catch (e) {
      // 记录日志（对应原项目 AppLog.put）
      AppLog().put('WebDav 导出失败', error: e);
    }
  }

  /// 下载导出文件
  ///
  /// [fileName] 文件名
  /// [savePath] 保存路径
  Future<void> downloadExportFile(String fileName, String savePath) async {
    final auth = _authorization;
    if (auth == null) return;

    if (!await NetworkUtils.isAvailable()) return;

    try {
      // 构建URL
      final url = '$_exportsWebDavUrl$fileName';

      // 下载文件
      final bytes = await WebDav(url, auth).download();

      // 保存到本地
      final file = File(savePath);
      await file.writeAsBytes(bytes);
    } catch (_) {}
  }

  /// 检查备份文件是否存在（对应原项目的 hasBackUp）
  ///
  /// [backUpName] 备份文件名
  ///
  /// 返回: 是否存在
  static Future<bool> hasBackUp(String backUpName) async {
    final auth = _instance._authorization;
    if (auth == null || _instance._rootWebDavUrl == null) return false;

    try {
      final url = '${_instance._rootWebDavUrl}$backUpName';
      return await WebDav(url, auth).exists();
    } catch (_) {
      return false;
    }
  }

  /// 获取最新的备份文件（对应原项目的 lastBackUp）
  ///
  /// 返回: 最新的备份文件信息，如果不存在则返回 null
  static Future<Map<String, dynamic>?> lastBackUp() async {
    final auth = _instance._authorization;
    if (auth == null || _instance._rootWebDavUrl == null) return null;

    try {
      // 列出所有文件并找到最新的 backup 开头的文件（对应原项目 L140-156）
      WebDavFile? lastBackupFile;

      final files = await WebDav(_instance._rootWebDavUrl!, auth).listFiles();

      // 遍历文件列表（反转顺序以从最新开始）
      for (final webDavFile in files.reversed) {
        if (webDavFile.displayName.startsWith('backup')) {
          if (lastBackupFile == null ||
              webDavFile.lastModify > lastBackupFile.lastModify) {
            lastBackupFile = webDavFile;
          }
        }
      }

      if (lastBackupFile != null) {
        return {
          'name': lastBackupFile.displayName,
          'size': lastBackupFile.size,
          'lastModify': lastBackupFile.lastModify,
        };
      }

      return null;
    } catch (_) {
      return null;
    }
  }

  /// 备份数据到WebDav（完整流程：执行备份 + 上传）
  ///
  /// 对应原项目: 外部调用的完整备份流程
  ///
  /// [fileName] 备份文件名（可选，不指定则自动生成）
  Future<void> backup({String? fileName}) async {
    final auth = _authorization;
    if (auth == null) return;

    if (!await NetworkUtils.isAvailable()) return;

    try {
      // 生成备份文件名（对应原项目 L163-169）
      final backupFileName =
          fileName ?? Backup.getNowZipFileName();

      // 调用Backup.backup()创建ZIP备份文件
      await Backup.backup();

      // 上传到WebDav
      await backUpWebDav(backupFileName);
    } catch (_) {}
  }

  /// 仅上传已有ZIP备份文件到WebDav
  ///
  /// 对应原项目: AppWebDav.backUpWebDav(fileName: String)
  ///
  /// [fileName] 备份文件名
  Future<void> backUpWebDav(String fileName) async {
    final auth = _authorization;
    if (auth == null) return;

    if (!await NetworkUtils.isAvailable()) return;

    try {
      final putUrl = '$_rootWebDavUrl$fileName';

      // 读取ZIP文件内容
      final zipFilePath = await Backup.zipFilePath;
      final backupFile = File(zipFilePath);

      if (await backupFile.exists()) {
        final bytes = await backupFile.readAsBytes();

        // 上传到WebDav
        await WebDav(
          putUrl,
          auth,
        ).uploadFile(bytes, contentType: 'application/zip');

        // 上传成功后再清理旧备份
        await _pruneOldBackups(auth, fileName);
      }
    } catch (_) {}
  }

  /// 清理 WebDav 上的旧备份，只保留最近 [AppConfig.webDavBackupKeepCount] 份
  ///
  /// 顺序是「先上传、再清理」：上传失败时旧备份还在，最坏只是多留一份，
  /// 下次备份会再清一次，不会造成数据丢失。反过来先删后传，一旦上传失败
  /// （断网、配额满）就只剩空目录。
  ///
  /// 单个文件删除失败不影响其它文件，也不影响本次备份的结果。
  Future<void> _pruneOldBackups(Authorization auth, String currentFileName) async {
    final keepCount = AppConfig.instance.webDavBackupKeepCount;
    // 0 表示不清理（上游默认），负值同样按不清理处理。
    // 注意：这里必须先判 0 再 skip——`skip(0)` 会删掉所有历史备份。
    if (keepCount <= 0) return;
    try {
      // 已按文件名倒序（最新在前）
      final names = await getBackupNames();

      // 先把本次刚上传的文件排除，再决定删哪些历史备份。
      // 不能直接 skip(keepCount)：PROPFIND 可能还没列出刚上传的文件
      // （缓存/最终一致性），此时 names 里没有 currentFileName，
      // skip(keepCount) 会把旧备份当成「最新 N 份」全留下——表现就是
      // 「设置填了 1，却还是两份」。对应上游 AppWebDav.kt:200-209。
      final others = names
          .where((name) => name.endsWith('.zip') && name != currentFileName)
          .toList();
      final stale = others.skip(keepCount > 1 ? keepCount - 1 : 0);
      for (final name in stale) {
        try {
          await WebDav('$_rootWebDavUrl$name', auth).delete();
        } catch (_) {
          // 单个删除失败忽略，继续处理下一个
        }
      }
    } catch (e) {
      AppLog().put('清理 WebDav 旧备份失败\n$e', error: e);
    }
  }

  /// 获取WebDav上的备份文件列表
  ///
  /// 对应原项目: AppWebDav.getBackupNames()
  ///
  /// 返回: 备份文件名列表
  Future<List<String>> getBackupNames() async {
    final auth = _authorization;
    if (auth == null) throw Exception('WebDav没有配置');

    try {
      // 列出所有文件（对应原项目 L107-118）
      final webDav = WebDav(_rootWebDavUrl!, auth);
      final files = await webDav.listFiles();

      // 过滤出以 "backup" 开头的文件并排序
      // 对应上游 AppWebDav.kt:198：目录也要排除，否则同名目录会混进备份列表
      final backupFiles = files
          .where(
            (file) =>
                !file.isDir &&
                file.displayName.startsWith('backup') &&
                file.displayName.endsWith('.zip'),
          )
          .toList();

      // 按名称自然排序后反转（降序）
      // 对应原项目 AppWebDav.kt Line 108-110:
      //   files.sortedWith { AlphanumComparator.compare(o1.displayName, o2.displayName) }.reversed()
      backupFiles.sort(
        (a, b) => AlphanumComparator.compare(b.displayName, a.displayName),
      );

      return backupFiles.map((file) => file.displayName).toList();
    } catch (e) {
      rethrow;
    }
  }

  /// 从WebDav恢复数据
  ///
  /// 对应原项目: AppWebDav.restoreWebDav(name: String)
  ///
  /// [name] 备份文件名
  Future<void> restore(String name) async {
    final auth = _authorization;
    if (auth == null) return;

    try {
      // 从WebDav下载ZIP文件（对应原项目 L122-130）
      final url = '$_rootWebDavUrl$name';

      final bytes = await WebDav(url, auth).download();

      // 保存到临时文件
      final zipFilePath = await Backup.zipFilePath;
      final tempFile = File(zipFilePath);
      await tempFile.writeAsBytes(bytes);

      // 调用Restore.restore()恢复数据
      await Restore.restore(backupFile: zipFilePath);
    } catch (_) {}
  }

  /// 列出WebDav上的文件
  ///
  /// [path] 目录路径
  /// 返回: 文件列表
  Future<List<String>> listFiles(String path) async {
    if (!isConfigured()) return [];

    try {
      final webDav = WebDav(path, _authorization!);
      final files = await webDav.listFiles();
      return files.map((file) => file.displayName).toList();
    } catch (e) {
      return [];
    }
  }

  /// 删除WebDav上的文件
  ///
  /// [path] 文件路径
  Future<void> deleteFile(String path) async {
    final auth = _authorization;
    if (auth == null) return;

    try {
      // 构建完整URL
      String url;
      if (path.startsWith('http')) {
        url = path;
      } else {
        url = '$_rootWebDavUrl$path';
      }

      // 删除文件
      await WebDav(url, auth).delete();
    } catch (_) {}
  }

  /// 上传背景图片到 WebDAV（对应原项目的 upBgs）
  ///
  /// [files] 背景图片文件列表
  static Future<void> upBgs(List<File> files) async {
    final auth = _instance._authorization;
    if (auth == null || _instance._rootWebDavUrl == null) return;

    try {
      // 获取所有已存在的背景图片（对应原项目 L188-200）
      final bgWebDavUrl = '${_instance._rootWebDavUrl}background/';

      // 列出云端所有背景图片
      final existingFiles = await WebDav(bgWebDavUrl, auth).listFiles();
      final existingFileNames = existingFiles.map((f) => f.displayName).toSet();

      // 遍历文件列表，上传不存在的图片
      for (final file in files) {
        if (!await file.exists()) continue;

        final fileName = file.path.split('/').last;

        // 检查文件是否已存在
        if (existingFileNames.contains(fileName)) {
          continue;
        }

        // 上传文件
        final uploadUrl = '$bgWebDavUrl$fileName';
        final bytes = await file.readAsBytes();
        await WebDav(uploadUrl, auth).uploadFile(bytes, contentType: 'image/*');
      }
    } catch (_) {}
  }

  /// 下载背景图片（对应原项目的 downBgs）
  ///
  /// 从 WebDAV 下载本地不存在的背景图片到背景图片目录
  static Future<void> downBgs() async {
    final auth = _instance._authorization;
    if (auth == null || _instance._rootWebDavUrl == null) return;

    if (!await NetworkUtils.isAvailable()) return;

    try {
      final bgWebDavUrl = '${_instance._rootWebDavUrl}background/';

      // 获取云端所有背景图片文件名（对应原项目 getAllBgWebDavFiles）
      final cloudFiles = await WebDav(bgWebDavUrl, auth).listFiles();
      final cloudFileNames = cloudFiles.map((f) => f.displayName).toSet();

      // 获取本地背景图片目录
      final bgDir = Directory(await AppPaths.bgDir);

      // 获取本地已有的背景图片文件名
      final localFileNames = <String>{};
      if (await bgDir.exists()) {
        final localFiles = await bgDir.list().toList();
        for (final localFile in localFiles) {
          if (localFile is File) {
            localFileNames.add(localFile.path.split('/').last);
          }
        }
      } else {
        // 创建背景图片目录
        await bgDir.create(recursive: true);
      }

      // 下载本地不存在的背景图片
      for (final cloudFileName in cloudFileNames) {
        if (localFileNames.contains(cloudFileName)) {
          continue;
        }

        // 下载文件
        final downloadUrl = '$bgWebDavUrl$cloudFileName';
        final bytes = await WebDav(downloadUrl, auth).download();

        // 保存到本地
        final localFile = File('${bgDir.path}/$cloudFileName');
        await localFile.writeAsBytes(bytes);
      }
    } catch (_) {}
  }

  /// 下载所有书籍进度（对应原项目 Line 306-336: downloadAllBookProgress）
  ///
  /// **静态方法**：用于 main.dart 中的异步初始化任务
  static Future<void> downloadAllBookProgress() async {
    final instance = _instance;
    final authorization = instance._authorization;
    if (authorization == null) {
      return; // WebDAV 未配置
    }

    // 检查网络可用性（对应原项目 Line 308）
    if (!await NetworkUtils.isAvailable()) {
      return;
    }

    try {
      // 获取云端所有进度文件（对应原项目 Line 309-313）
      final webDav = WebDav(instance._bookProgressUrl, authorization);
      final files = await webDav.listFiles();

      final map = <String, dynamic>{};
      for (final file in files) {
        map[file.displayName] = file;
      }

      // 遍历本地所有书籍（对应原项目 Line 314）
      final books = await appDb.bookDao.all;
      for (final book in books) {
        final progressFileName = instance._getProgressFileName(
          book.name,
          book.author,
        );
        final webDavFile = map[progressFileName];
        if (webDavFile == null) continue;

        // 检查同步时间（对应原项目 Line 318-321）
        if (webDavFile.lastModify <= book.syncTime) {
          continue; // 本地同步时间大于上传时间，不用同步
        }

        // 获取云端进度（对应原项目 Line 322）
        final bookProgress = await instance._downloadBookProgress(book);
        if (bookProgress == null) continue;

        // 比较进度（对应原项目 Line 323-326）
        if (bookProgress.durChapterIndex > book.durChapterIndex ||
            (bookProgress.durChapterIndex == book.durChapterIndex &&
                bookProgress.durChapterPos > book.durChapterPos)) {
          // 更新本地进度（对应原项目 Line 327-332）
          book.durChapterIndex = bookProgress.durChapterIndex;
          book.durChapterPos = bookProgress.durChapterPos;
          book.durChapterTitle = bookProgress.durChapterTitle;
          book.durChapterTime = bookProgress.durChapterTime;
          book.syncTime = DateTime.now().millisecondsSinceEpoch;
          await appDb.bookDao.updateBook(book: book);
        }
      }
    } catch (_) {}
  }

  /// 上传书籍进度带回调（对应原项目 uploadBookProgressWithCallback）
  ///
  /// **静态方法**：用于 book_controller.dart 中的 WebDAV 同步
  static Future<void> uploadBookProgressWithCallback(
    BookProgress bookProgress, {
    VoidCallback? onSuccess,
  }) async {
    final instance = _instance;
    final authorization = instance._authorization;
    if (authorization == null) {
      return; // WebDAV 未配置，直接返回
    }

    // 检查是否启用同步
    if (!AppConfig.instance.syncBookProgress) {
      return;
    }

    // 检查网络可用性
    if (!await NetworkUtils.isAvailable()) {
      return;
    }

    try {
      // 序列化为 JSON
      final json = jsonEncode(bookProgress.toJson());

      // 构建 URL
      final url = instance._getProgressUrl(
        bookProgress.name,
        bookProgress.author,
      );

      // 上传到 WebDAV
      final webDav = WebDav(url, authorization);
      await webDav.uploadFile(
        utf8.encode(json),
        contentType: 'application/json',
      );

      // 调用成功回调
      onSuccess?.call();
    } catch (e) {
      // 对应原项目: AppLog.put("上传进度失败\n${e.localizedMessage}", e)
      AppLog().put('上传进度失败', error: e);
    }
  }

  /// 下载书籍进度（内部方法）
  Future<BookProgress?> _downloadBookProgress(Book book) async {
    final authorization = _authorization;
    if (authorization == null) {
      return null; // WebDAV 未配置
    }

    try {
      // 构建 URL
      final url = _getProgressUrl(book.name, book.author);

      // 下载文件
      final webDav = WebDav(url, authorization);
      final bytes = await webDav.download();

      if (bytes.isEmpty) {
        return null;
      }

      // 解析 JSON
      final jsonString = utf8.decode(bytes);
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      final bookProgress = BookProgress.fromJson(json);

      return bookProgress;
    } catch (_) {
      return null;
    }
  }
}
