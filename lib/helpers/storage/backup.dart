/// 备份功能
///
/// 对应原项目: io.legado.app.help.storage.Backup.kt
///
/// 负责将书籍、书源、配置等数据备份到 ZIP 文件
library;

import 'dart:convert';
import 'backup_policy.dart';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:legava/data/app_database.dart';
import '../../helpers/storage/backup_config.dart';
import '../../helpers/config/replace_preview_config.dart';
import '../../helpers/config/video_play_config.dart';
import '../../helpers/storage/media_assets_backup.dart';
import '../../helpers/storage/backup_aes.dart';
import '../../helpers/config/local_config.dart';
import '../../helpers/app_webdav.dart';
import '../../helpers/direct_link_upload.dart';
import '../../helpers/config/read_book_config.dart';
import '../../helpers/config/theme_config.dart';
import '../../helpers/config/app_config.dart';
import '../../constants/app_log.dart';
import '../../constants/prefer_key.dart';
import '../../models/book_cover.dart';
import '../../utils/string_extensions.dart';
import '../../utils/app_paths.dart'; // AppPaths
import '../../services/read_record_cover_cache.dart'; // ReadRecordCoverCache

/// 备份类（对应原项目的 object Backup）
class Backup {
  /// 备份路径
  static String? _backupPath;

  /// ZIP 文件临时路径
  static String? _zipFilePath;

  /// 互斥锁（防止并发备份）
  static bool _isBackingUp = false;

  /// 备份文件名列表（对应原项目的 backupFileNames）
  static const List<String> backupFileNames = [
    'bookshelf.json',
    'bookmark.json',
    // 对应原项目 Backup.kt Line 57：bookmark.json, highlight.json,
    // highlightRule.json
    'highlight.json',
    'highlightRule.json',
    'bookGroup.json',
    // 对应上游 Backup.kt Line 54：与 bookshelf/bookGroup 同批导出
    'bookMemo.json',
    'bookSource.json',
    'rssSources.json',
    'rssStar.json',
    'replaceRule.json',
    'readRecord.json',
    // 阅读记录封面快照：内容寻址文件名跨端一致，可安全整体搬迁
    'readRecordCovers.json',
    // 阅读背景图 / 封面字体（内容寻址映射）
    'mediaAssets.json',
    'searchHistory.json',
    'sourceSub.json',
    'txtTocRule.json',
    'httpTTS.json',
    'keyboardAssists.json',
    'dictRule.json',
    // 定时任务（对应上游 Restore.kt 的 autoTask.json）
    'autoTask.json',
    'servers.json',
    'cookies.json',
    'runtimeSourceCache.json',
    DirectLinkUpload.ruleFileName,
    ReadBookConfig.configFileName,
    ReadBookConfig.shareConfigFileName,
    ThemeConfig.configFileName,
    BookCover.configFileName,
    'config.xml',
    // 上游独立视频偏好文件（5 个 key），本端虽并入默认 prefs，
    // 但导出同名文件以兼容跨端备份恢复。
    'videoConfig.xml',
  ];

  /// 获取备份路径（懒加载）
  static Future<String> get backupPath async {
    return _backupPath ??= await AppPaths.backupDir;
  }

  /// 获取 ZIP 文件临时路径
  static Future<String> get zipFilePath async {
    if (_zipFilePath == null) {
      final root = await AppPaths.root;
      _zipFilePath = '$root/tmp_backup.zip';
    }
    return _zipFilePath!;
  }

  /// 生成当前 ZIP 文件名（对应原项目的 getNowZipFileName）
  ///
  /// 对应原项目 Backup.kt Line 88-97: 末尾调用 `.normalizeFileName()` 过滤非法字符。
  static String getNowZipFileName() {
    final now = DateTime.now();
    final backupDate =
        '${now.year}-${_twoDigits(now.month)}-${_twoDigits(now.day)}';
    final deviceName = AppConfig.instance.webDavDeviceName;

    final fileName = deviceName.isNotEmpty
        ? 'backup$backupDate-$deviceName.zip'
        : 'backup$backupDate.zip';
    // 对应原项目: .normalizeFileName()
    return fileName.normalizeFileName();
  }

  /// 格式化两位数字
  static String _twoDigits(int n) {
    if (n >= 10) return '$n';
    return '0$n';
  }

  /// 自动备份（对应原项目的 autoBack）
  ///
  /// 对应原项目 Backup.kt Line 104-121: autoBack(context: Context)
  /// 原项目方法名为 `autoBack`，为保持一致性此处重命名。
  /// Flutter 无需 context 参数（无 Toast 提示），平台差异保留。
  static Future<void> autoBack() async {
    if (!shouldBackup()) {
      return;
    }

    try {
      // 获取当前备份文件名
      final backupZipFileName = getNowZipFileName();

      // 检查 WebDAV 是否已有该备份
      final hasBackup = await AppWebDav.hasBackUp(backupZipFileName);

      if (hasBackup) {
        // 如果 WebDAV 已有备份，只更新最后备份时间
        LocalConfig.lastBackup = DateTime.now().millisecondsSinceEpoch;
        return;
      }

      // 执行备份
      await backupLocked();
    } catch (e) {
      AppLog().put('自动备份失败\n$e');
    }
  }

  /// 检查是否应该备份（对应原项目的 shouldBackup）
  ///
  /// 返回 true 如果距离上次备份超过配置的间隔天数
  /// （对应原项目 `now - LocalConfig.lastBackup >= DAYS.toMillis(autoBackupIntervalDays)`）
  static bool shouldBackup() {
    if (!AppConfig.instance.autoBackup) return false;
    final lastBackup = LocalConfig.lastBackup;
    final now = DateTime.now().millisecondsSinceEpoch;
    final intervalInMillis =
        AppConfig.instance.autoBackupIntervalDays * 24 * 60 * 60 * 1000;

    return lastBackup + intervalInMillis < now;
  }

  /// 执行备份（加锁）（对应原项目的 backupLocked）
  ///
  /// [path] 备份保存路径（null=默认路径）
  /// [onProgress] 进度回调（0.0 - 1.0）
  static Future<String?> backupLocked({
    String? path,
    bool lanTransfer = false,
    String? zipOutputPath,
    void Function(double progress)? onProgress,
  }) async {
    if (_isBackingUp) {
      throw StateError('备份正在进行中，请勿重复操作');
    }

    _isBackingUp = true;

    try {
      return await backup(
        path: path,
        lanTransfer: lanTransfer,
        zipOutputPath: zipOutputPath,
        onProgress: onProgress,
      );
    } finally {
      _isBackingUp = false;
    }
  }

  /// 为局域网传输生成备份 zip（对应原项目 backupForLanTransferLocked）
  ///
  /// 与普通备份的差异都源于「这个包会落到别人的设备上」：
  /// 1. `lanTransfer=true`：不写入 Cookie 与源缓存，不带走本机登录态
  /// 2. 输出到**专用临时目录**，而不是共享的 `tmp_backup.zip`。后者位于应用
  ///    支持目录下，而发送会话结束时会递归删除 zip 所在目录——指向它等于
  ///    删掉整个应用支持目录
  /// 3. 不复制到备份目录、不上传 WebDAV、不上传背景图
  ///
  /// 返回待发送的 zip 路径。
  static Future<String> backupForLanTransfer({
    void Function(double progress)? onProgress,
  }) async {
    final root = await AppPaths.root;
    final sendDir =
        '$root/lan_backup/send/'
        '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    await Directory(sendDir).create(recursive: true);
    final zip = '$sendDir/backup.zip';
    await backupLocked(
      lanTransfer: true,
      zipOutputPath: zip,
      onProgress: onProgress,
    );
    return zip;
  }

  /// 执行备份（对应原项目的 backup）
  ///
  /// [path] 备份保存路径（null=默认路径）
  /// [lanTransfer] 是否为局域网传输而备份（true=**不写入** Cookie 与源缓存，
  ///   对应原项目 Backup.kt 中 lanTransfer 时跳过这两项。传输包可能落到
  ///   别人的设备上，不能带走本机登录态）
  /// [zipOutputPath] 指定 zip 输出位置。给定时表示「只产出 zip、不做后续
  ///   分发」：跳过复制到备份目录、WebDAV 上传与背景图上传，且**保留** zip
  ///   并返回其路径。局域网传输走这条路径。
  /// [onProgress] 进度回调（0.0 - 1.0）
  static Future<String?> backup({
    String? path,
    bool lanTransfer = false,
    String? zipOutputPath,
    void Function(double progress)? onProgress,
  }) async {
    // Step 1: 更新最后备份时间
    LocalConfig.lastBackup = DateTime.now().millisecondsSinceEpoch;

    // Step 2: 创建 AES 加密器
    final aes = BackupAES();

    // Step 3: 删除旧的备份目录
    final bp = await backupPath;
    await _deleteDirectory(bp);

    // Step 4: 导出所有数据为 JSON
    await _writeListToJson(await appDb.bookDao.all, 'bookshelf.json', bp);
    onProgress?.call(0.05);

    await _writeListToJson(await appDb.bookmarkDao.all, 'bookmark.json', bp);
    onProgress?.call(0.10);

    // 正文标注（手动划线）
    await _writeListToJson(await appDb.highlightDao.all, 'highlight.json', bp);
    onProgress?.call(0.12);

    // 高亮规则（自动高亮）
    //
    // 这两张表是本项目新增的（schema 79）。不导出的话，用户配好的规则与
    // 划过的线在换机/重装后就全丢了 —— 备份形同不完整。
    await _writeListToJson(
      await appDb.highlightRuleDao.all,
      'highlightRule.json',
      bp,
    );
    onProgress?.call(0.13);

    // 书籍备忘录（对应上游 Backup.kt Line 276 的 bookMemo.json）
    //
    // 必须和 bookshelf.json 在同一批导出：memo 只导出仍在书架的书
    // （DAO 的 all 是 inner join books），恢复时也按书是否存在过滤。
    await _writeListToJson(
      await appDb.bookMemoDao.all,
      'bookMemo.json',
      bp,
      writeEmpty: true,
    );
    onProgress?.call(0.14);

    await _writeListToJson(await appDb.bookGroupDao.all, 'bookGroup.json', bp);
    onProgress?.call(0.15);

    await _writeListToJson(
      await appDb.bookSourceDao.all,
      'bookSource.json',
      bp,
    );
    onProgress?.call(0.20);

    await _writeListToJson(await appDb.rssSourceDao.all, 'rssSources.json', bp);
    onProgress?.call(0.25);

    await _writeListToJson(await appDb.rssStarDao.all, 'rssStar.json', bp);
    onProgress?.call(0.30);

    // 上游 Backup.kt:289：导出时附加编辑器示例文本（本地 prefs，不入库）
    await _writeListToJson(
      await ReplacePreviewConfig.withSamples(await appDb.replaceRuleDao.all),
      'replaceRule.json',
      bp,
    );
    onProgress?.call(0.35);

    await _writeListToJson(
      await appDb.readRecordDao.all,
      'readRecord.json',
      bp,
    );
    // 导出阅读记录封面快照（对应上游 includeReadRecordCovers）
    await _writeCoverSnapshots(bp);
    onProgress?.call(0.40);

    await _writeListToJson(
      await appDb.searchKeywordDao.all,
      'searchHistory.json',
      bp,
    );
    onProgress?.call(0.45);

    await _writeListToJson(await appDb.ruleSubDao.all, 'sourceSub.json', bp);
    onProgress?.call(0.50);

    await _writeListToJson(
      await appDb.txtTocRuleDao.all,
      'txtTocRule.json',
      bp,
    );
    onProgress?.call(0.55);

    await _writeListToJson(await appDb.httpTTSDao.all, 'httpTTS.json', bp);
    onProgress?.call(0.60);

    await _writeListToJson(
      await appDb.keyboardAssistsDao.all,
      'keyboardAssists.json',
      bp,
    );
    onProgress?.call(0.65);

    await _writeListToJson(await appDb.dictRuleDao.all, 'dictRule.json', bp);
    onProgress?.call(0.70);

    // 定时任务（对应上游 Backup.kt 的 autoTask.json 导出）
    await _writeListToJson(
      await appDb.autoTaskDao.all,
      'autoTask.json',
      bp,
    );

    // Step 5: 导出服务器配置（加密）
    await _writeEncryptedJson(
      await appDb.serverDao.all,
      'servers.json',
      bp,
      aes,
    );

    // 局域网传输：跳过 Cookie 与源缓存（对应原项目 Backup.kt lanTransfer
    // 分支）。这两项是本机登录态与书源变量，不应随传输包被带走。
    if (!lanTransfer) {
      // Cookie 备份（对应原项目 Backup.kt Line 318）
      //
      // 必须加密：Cookie 即登录态，明文落盘等同泄露账号。
      // 用全量 [CookieDao.all]，不能用 getOkHttpCookies（那是子集）。
      await _writeEncryptedJson(
        await appDb.cookieDao.all(),
        'cookies.json',
        bp,
        aes,
      );

      // 运行时源缓存备份（对应原项目 Backup.kt Line 325）
      //
      // 只备份白名单前缀的条目（书源变量、登录头等），普通缓存不带走。
      await _writeEncryptedJson(
        await appDb.cacheDao.allRuntimeSourceCaches(),
        'runtimeSourceCache.json',
        bp,
        aes,
      );
    }
    onProgress?.call(0.75);

    // Step 6: 导出阅读配置
    await _writeJson(
      ReadBookConfig.configList,
      ReadBookConfig.configFileName,
      bp,
    );

    await _writeJson(
      ReadBookConfig.shareConfig,
      ReadBookConfig.shareConfigFileName,
      bp,
    );

    // Step 7: 导出主题配置
    await _writeJson(ThemeConfig.configList, ThemeConfig.configFileName, bp);
    onProgress?.call(0.80);

    // Step 8: 导出直链上传规则
    final directLinkConfig = await DirectLinkUpload.getConfig();
    if (directLinkConfig != null) {
      await _writeJson(directLinkConfig, DirectLinkUpload.ruleFileName, bp);
    }

    // Step 9: 导出封面配置
    final coverConfig = BookCover.getConfig();
    if (coverConfig != null) {
      await _writeJson(coverConfig, BookCover.configFileName, bp);
    }
    onProgress?.call(0.85);

    // Step 10: 导出 SharedPreferences 配置
    await _backupConfig(bp, aes);
    // 独立视频偏好文件（对应上游 VIDEO_PREF_NAME=video_config）
    await _backupVideoConfig(bp);
    // 阅读背景图 / 封面字体（内容寻址，跨端路径无关）
    await MediaAssetsBackup.write(bp);
    onProgress?.call(0.90);

    // Step 11: 压缩为 ZIP
    final zf = zipOutputPath ?? await zipFilePath;
    await _compressToZip(bp, zf);
    onProgress?.call(0.95);

    // 局域网传输：zip 留在专用临时目录，跳过分发步骤，直接返回其路径
    if (zipOutputPath != null) {
      await _deleteDirectory(bp);
      onProgress?.call(1.0);
      return zf;
    }

    // Step 12: 复制备份文件到目标位置
    final zipFileName = getNowZipFileName();

    // 根据 onlyLatestBackup 配置决定本地保存的文件名（对应原项目 Line 219-223）
    final backupFileName = AppConfig.instance.onlyLatestBackup
        ? 'backup.zip'
        : zipFileName;

    if (path != null) {
      // 如果指定了路径，复制到指定位置
      try {
        final sourceFile = File(zf);
        final destFile = File('$path/$backupFileName');
        await sourceFile.copy(destFile.path);
      } catch (e) {
        // 原项目此处无 AppLog.put，忽略
      }
    } else {
      // 否则保存到默认位置（应用文档目录）
      try {
        final backupDir = Directory(await AppPaths.backupDir);

        final sourceFile = File(zf);
        final destFile = File('${backupDir.path}/$backupFileName');
        await sourceFile.copy(destFile.path);
      } catch (e) {
        // 原项目此处无 AppLog.put，忽略
      }
    }

    // Step 13: 上传到 WebDAV（仅上传已有 ZIP 文件，不重新执行备份）
    //
    // 对应原项目 Backup.kt Line 231: `AppWebDav.backUpWebDav(zipFileName)`
    //
    // **关键**: WebDAV 上传文件名**始终使用 zipFileName**（带日期），
    // 不受 onlyLatestBackup 影响。onlyLatestBackup 只影响本地保存的文件名。
    // 这样可保证 hasBackUp 检测逻辑正确（按日期查找），同时本地保留单文件。
    //
    // 备份范围（对应上游 AppConfig.backupScope）：'local' 仅本地，跳过上传；
    // 局域网传输同样不上传（对应原项目 lanTransfer 分支）。
    if (shouldUploadBackupToWebDav(
      backupScope: AppConfig.instance.backupScope,
      autoBackupWebDav: AppConfig.instance.autoBackupWebDav,
      lanTransfer: lanTransfer,
    )) {
      try {
        await AppWebDav().backUpWebDav(zipFileName);
      } catch (e) {
        AppLog().put('上传备份至webdav失败\n$e', error: e);
      }
    }

    // Step 14: 清理临时文件
    await _deleteDirectory(bp);
    await _deleteFile(zf);
    onProgress?.call(1.0);

    // Step 15: 上传背景图片到 WebDAV
    //
    // 对应原项目 Backup.kt Line 239-247:
    //   ReadBookConfig.getAllPicBgStr().map {
    //       if (it.contains(File.separator)) File(it)
    //       else appCtx.externalFiles.getFile("bg", it)
    //   }
    //
    // **关键**: getAllPicBgStr 返回的可能是绝对路径（含分隔符）或纯文件名。
    // 纯文件名需拼接 bg 目录的绝对路径，否则 File(path) 会指向进程当前工作目录。
    try {
      final bgFiles = ReadBookConfig.getAllPicBgStr();
      if (bgFiles.isNotEmpty) {
        // 获取 bg 目录路径（对应原项目 appCtx.externalFiles/bg）
        final bgDirPath = await AppPaths.bgDir;

        final files = bgFiles.map((bgPath) {
          // 对应原项目: if (it.contains(File.separator)) File(it) else ...getFile("bg", it)
          if (bgPath.contains('/') || bgPath.contains('\\')) {
            return File(bgPath);
          } else {
            return File('$bgDirPath/$bgPath');
          }
        }).toList();
        await AppWebDav.upBgs(files);
      }
    } catch (e) {
      // 原项目此处无 AppLog.put，忽略
    }
    return null;
  }

  /// 写入列表到 JSON 文件（对应原项目的 writeListToJson）
  /// 导出阅读记录封面快照（对应上游 prepareReadRecordBackup 的封面部分）
  ///
  /// 文件名即内容 MD5，跨设备一致；以 base64 映射写入单个 JSON，
  /// 复用现有白名单 ZIP 打包与路径穿越防护，不新增目录条目。
  static Future<void> _writeCoverSnapshots(String path) async {
    const fileName = 'readRecordCovers.json';
    final contentKey = BackupConfig.contentKeyOfFile(fileName);
    if (contentKey != null && !BackupConfig.contentIsEnabled(contentKey)) {
      return;
    }
    final dir = Directory(await AppPaths.ensureSub(
      ReadRecordCoverCache.directory,
    ));
    final entryMap = <String, String>{};
    if (await dir.exists()) {
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        // 只导出内容寻址的 *.cover，跳过临时文件
        if (!name.endsWith('.cover')) continue;
        try {
          final bytes = await entity.readAsBytes();
          if (bytes.isEmpty) continue;
          entryMap[name] = base64Encode(bytes);
        } catch (e) {
          AppLog().put('备份阅读记录封面失败: $name', error: e);
        }
      }
    }
    if (entryMap.isEmpty) return;
    final file = File('$path/$fileName');
    await file.writeAsString(jsonEncode(entryMap));
  }

  static Future<void> _writeListToJson(
    List<dynamic> list,
    String fileName,
    String path, {
    bool writeEmpty = false,
  }) async {
    final contentKey = BackupConfig.contentKeyOfFile(fileName);
    if (contentKey != null && !BackupConfig.contentIsEnabled(contentKey)) {
      return;
    }

    // 对应上游 writeListToJson(..., writeEmpty = true)：即使为空也写，
    // 让恢复方明确知道「这份备份里确实没有该数据」，而不是文件缺失歧义。
    if (list.isEmpty && !writeEmpty) {
      return;
    }

    final file = File('$path/$fileName');
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }

    final json = jsonEncode(list.map((item) => item.toJson()).toList());
    await file.writeAsString(json);
  }

  /// 写入 JSON 文件
  static Future<void> _writeJson(
    dynamic data,
    String fileName,
    String path,
  ) async {
    final contentKey = BackupConfig.contentKeyOfFile(fileName);
    if (contentKey != null && !BackupConfig.contentIsEnabled(contentKey)) {
      return;
    }

    final file = File('$path/$fileName');
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }

    final json = jsonEncode(data);
    await file.writeAsString(json);
  }

  /// 写入加密的 JSON 文件（对应原项目的 servers.json 加密逻辑）
  static Future<void> _writeEncryptedJson(
    List<dynamic> list,
    String fileName,
    String path,
    BackupAES aes,
  ) async {
    final contentKey = BackupConfig.contentKeyOfFile(fileName);
    if (contentKey != null && !BackupConfig.contentIsEnabled(contentKey)) {
      return;
    }

    final json = jsonEncode(list.map((item) => item.toJson()).toList());

    // 尝试加密
    String encryptedJson;
    try {
      encryptedJson = aes.encryptBase64(json);
    } catch (e) {
      encryptedJson = json;
    }

    final file = File('$path/$fileName');
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }

    await file.writeAsString(encryptedJson);
  }

  /// 备份配置（对应原项目的 SharedPreferences 备份逻辑）
  /// 导出视频偏好为独立 XML（对应上游 writePreferenceSnapshot("videoConfig")）
  ///
  /// 本端把 5 个视频 key 存在默认 prefs（key 与上游逐字一致），这里只挑
  /// 这几个 key 写成上游同名文件，使跨端备份恢复能互通；本端扩展项
  /// （gestures/seekStepMs）不写入，避免上游不认识。
  static Future<void> _backupVideoConfig(String path) async {
    final prefs = AppConfig.instance.prefs;
    final keys = [
      VideoPlayConfig.keyAutoPlay,
      VideoPlayConfig.keyStartFull,
      VideoPlayConfig.keyDefaultFloatWindow,
      VideoPlayConfig.keyFullBottomProgressBar,
      VideoPlayConfig.keyLongPressSpeed,
    ];
    final buffer = StringBuffer();
    buffer.writeln('<?xml version="1.0" encoding="utf-8"?>');
    buffer.writeln('<preferences>');
    for (final key in keys) {
      final value = prefs.get(key);
      if (value == null) continue;
      final type = value is bool
          ? 'boolean'
          : value is int
          ? 'int'
          : 'string';
      final text = value is bool
          ? (value ? 'true' : 'false')
          : _escapeXml(value.toString());
      buffer.writeln('  <item name="$key" type="$type">$text</item>');
    }
    buffer.writeln('</preferences>');
    await File('$path/videoConfig.xml').writeAsString(buffer.toString());
  }

  static Future<void> _backupConfig(String path, BackupAES aes) async {
    try {
      // 1. 获取所有配置项
      final prefs = AppConfig.instance.prefs;
      final allKeys = prefs.getKeys();

      // 2. 过滤忽略的配置项
      final filteredKeys = allKeys
          .where((key) => BackupConfig.keyIsNotIgnore(key))
          .toList();

      if (filteredKeys.isEmpty) {
        return;
      }

      // 3. 构建 XML
      final buffer = StringBuffer();
      buffer.writeln('<?xml version="1.0" encoding="utf-8"?>');
      buffer.writeln('<preferences>');

      for (final key in filteredKeys) {
        final value = prefs.get(key);
        if (value == null) continue;

        String xmlValue;
        String type;

        // 4. 加密敏感配置
        //
        // 对应原项目 Backup.kt Line 185-189: **仅对 PreferKey.webDavPassword 加密**
        // 不要使用 `key.contains('password')` 之类的模糊匹配，避免误伤其他偏好项。
        if (key == PreferKey.webDavPassword) {
          // 加密 webDavPassword（与原项目行为一致）
          try {
            xmlValue = aes.encryptBase64(value.toString());
          } catch (e) {
            xmlValue = value.toString();
          }
          // 对应原项目: 仍以 <string> 标签存储加密后的 Base64 字符串
          type = 'string';
        } else if (value is bool) {
          xmlValue = value ? 'true' : 'false';
          type = 'boolean';
        } else if (value is int) {
          xmlValue = value.toString();
          type = 'int';
        } else if (value is double) {
          xmlValue = value.toString();
          type = 'float';
        } else if (value is String) {
          xmlValue = _escapeXml(value);
          type = 'string';
        } else {
          // 跳过不支持的类型
          continue;
        }

        // 写入 XML
        buffer.writeln('  <item name="$key" type="$type">$xmlValue</item>');
      }

      buffer.writeln('</preferences>');

      // 5. 写入 config.xml
      final file = File('$path/config.xml');
      await file.writeAsString(buffer.toString());
    } catch (e) {
      // 原项目此处无 AppLog.put，创建空配置文件
      final file = File('$path/config.xml');
      await file.writeAsString(
        '<?xml version="1.0" encoding="utf-8"?>\n<preferences></preferences>',
      );
    }
  }

  /// 转义 XML 特殊字符
  static String _escapeXml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  /// 压缩为 ZIP（对应原项目的 ZipUtils.zipFiles）
  ///
  /// **句柄安全（Windows errno 5 根因修复）**：
  /// archive 4.x 的 `ZipFileEncoder.addFile` / `close` 均返回 `Future<void>`:
  /// - `addFile` 内部 `await file.lastModified/stat` 后才同步调用 `_encoder.add`
  ///   写入输出流。若不 await, for 循环会瞬间结束, `close()`(写中央目录)先于
  ///   各 `addFile` 的写入执行, 输出流关闭后仍有 `addFile` 写入 → `writeFromSync`
  ///   抛 `FileSystemException: writeFrom failed (errno = 5)` 且 zip 损坏。
  /// - `close` 不 await 则输出文件句柄异步释放, 下一次备份 `create` 时旧句柄仍占用
  ///   tmp_backup.zip → 同样 errno 5。
  /// 修复: 逐个 `await addFile`, `finally` 中 `await close` 确保句柄同步释放;
  /// 并加重试以应对杀毒软件/索引服务短暂锁定 tmp_backup.zip 的偶发情况。
  static Future<void> _compressToZip(String sourceDir, String zipPath) async {
    // 构建文件路径列表
    final paths = <String>[];
    for (final fileName in backupFileNames) {
      final filePath = '$sourceDir/$fileName';
      if (await File(filePath).exists()) {
        paths.add(filePath);
      }
    }

    // 上游可识别的物理布局条目：bg/<name> 与 coverFont.ttf
    final extraEntries = <String, String>{};
    final bgDir = Directory('$sourceDir/bg');
    if (await bgDir.exists()) {
      await for (final entity in bgDir.list()) {
        if (entity is File) {
          extraEntries['bg/${entity.uri.pathSegments.last}'] = entity.path;
        }
      }
    }
    final fontFile = File('$sourceDir/coverFont.ttf');
    if (await fontFile.exists()) {
      extraEntries['coverFont.ttf'] = fontFile.path;
    }

    if (paths.isEmpty && extraEntries.isEmpty) {
      throw StateError('没有文件可以压缩');
    }

    // Windows 下 tmp_backup.zip 可能被杀毒/索引服务短暂占用 (errno 5),
    // 或外部进程锁定。失败时关闭 encoder、短暂等待、删除残留后重试整个压缩。
    const maxAttempts = 3;
    Object? lastError;
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      // 预先删除可能残留的临时 ZIP（best-effort）
      // 若上次备份异常中断遗留旧文件，此处尝试清理；若被占用则忽略，由下方 create 处理。
      try {
        final zipFile = File(zipPath);
        if (await zipFile.exists()) {
          await zipFile.delete();
        }
      } catch (_) {
        // 忽略：可能被占用，继续尝试 create
      }

      final encoder = ZipFileEncoder();
      encoder.create(zipPath);
      Object? error;
      try {
        // 必须逐个 await: addFile 是 Future<void>, 不 await 会导致 close()
        // 在文件尚未写入完成时执行, 输出流关闭后仍有 addFile 写入 → errno 5。
        for (final filePath in paths) {
          await encoder.addFile(File(filePath));
        }
        // 物理布局条目用自定义 entry 名保留目录层级
        for (final entry in extraEntries.entries) {
          await encoder.addFile(File(entry.value), entry.key);
        }
      } catch (e) {
        error = e;
      } finally {
        // 必须 await: 确保写入 zip 中央目录并同步释放输出文件句柄,
        // 否则句柄泄漏会导致下一次重试或备份抛 errno 5。
        // close 失败不掩盖 addFile 抛出的原始异常。
        try {
          await encoder.close();
        } catch (_) {
          // 忽略关闭异常
        }
      }

      if (error == null) {
        return; // 压缩成功
      }

      lastError = error;
      if (attempt < maxAttempts) {
        AppLog().put('备份压缩第 $attempt 次失败, 重试中\n$error');
        await Future.delayed(const Duration(milliseconds: 300));
      }
    }

    // catch 捕获的是 Object，可能是任意类型。抛非 Error/Exception 的值会让
    // 调用方无法用类型区分处理，也不符合 Dart 约定。
    final err = lastError;
    if (err is Error) {
      throw err;
    }
    if (err is Exception) {
      throw err;
    }
    throw Exception('备份压缩失败: $err');
  }

  /// 复制备份文件（对应原项目的 copyBackup）
  static Future<void> copyBackup({
    required String sourceZip,
    required String targetDir,
    required String fileName,
  }) async {
    try {
      final targetFile = File('$targetDir/$fileName');
      if (!await targetFile.parent.exists()) {
        await targetFile.parent.create(recursive: true);
      }

      // 如果文件已存在，先删除
      if (await targetFile.exists()) {
        await targetFile.delete();
      }

      // 复制文件
      await File(sourceZip).copy(targetFile.path);
    } catch (e) {
      rethrow;
    }
  }

  /// 清除缓存（对应原项目的 clearCache）
  static Future<void> clearCache() async {
    final bp = await backupPath;
    final zf = await zipFilePath;

    await _deleteDirectory(bp);
    await _deleteFile(zf);
  }

  /// 删除目录
  static Future<void> _deleteDirectory(String path) async {
    try {
      final dir = Directory(path);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (e) {
      // 原项目此处无日志，忽略
    }
  }

  /// 删除文件
  static Future<void> _deleteFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      // 原项目此处无日志，忽略
    }
  }
}
