/// 备份功能
///
/// 对应原项目: io.legado.app.help.storage.Backup.kt
///
/// 负责将书籍、书源、配置等数据备份到 ZIP 文件
library;

import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:path_provider/path_provider.dart';
import '../../helpers/storage/backup_config.dart';
import '../../helpers/storage/backup_aes.dart';
import '../../helpers/config/local_config.dart';
import '../../helpers/app_webdav.dart';
import '../../helpers/direct_link_upload.dart';
import '../../helpers/config/read_book_config.dart';
import '../../helpers/config/theme_config.dart';
import '../../helpers/config/app_config.dart';
import '../../models/book_cover.dart';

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
    'bookGroup.json',
    'bookSource.json',
    'rssSources.json',
    'rssStar.json',
    'replaceRule.json',
    'readRecord.json',
    'searchHistory.json',
    'sourceSub.json',
    'txtTocRule.json',
    'httpTTS.json',
    'keyboardAssists.json',
    'dictRule.json',
    'servers.json',
    DirectLinkUpload.ruleFileName,
    ReadBookConfig.configFileName,
    ReadBookConfig.shareConfigFileName,
    ThemeConfig.configFileName,
    BookCover.configFileName,
    'config.xml',
  ];

  /// 获取备份路径（懒加载）
  static Future<String> get backupPath async {
    if (_backupPath == null) {
      final dir = await getApplicationDocumentsDirectory();
      final backupDir = Directory('${dir.path}/backup');
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }
      _backupPath = backupDir.path;
    }
    return _backupPath!;
  }

  /// 获取 ZIP 文件临时路径
  static Future<String> get zipFilePath async {
    if (_zipFilePath == null) {
      final dir = await getApplicationSupportDirectory();
      _zipFilePath = '${dir.path}/tmp_backup.zip';
    }
    return _zipFilePath!;
  }

  /// 生成当前 ZIP 文件名（对应原项目的 getNowZipFileName）
  static String getNowZipFileName() {
    final now = DateTime.now();
    final backupDate =
        '${now.year}-${_twoDigits(now.month)}-${_twoDigits(now.day)}';
    final deviceName = AppConfig.instance.webDavDeviceName;

    if (deviceName.isNotEmpty) {
      return 'backup$backupDate-$deviceName.zip';
    } else {
      return 'backup$backupDate.zip';
    }
  }

  /// 格式化两位数字
  static String _twoDigits(int n) {
    if (n >= 10) return '$n';
    return '0$n';
  }

  /// 自动备份（对应原项目的 autoBack）
  ///
  /// [context] BuildContext（用于显示提示）
  static Future<void> autoBackup() async {
    if (!shouldBackup()) {
      print('Backup.autoBackup - 不需要备份');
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
        print('Backup.autoBackup - WebDAV 已有备份，跳过');
        return;
      }

      // 执行备份
      print('Backup.autoBackup - 开始自动备份');
      await backupLocked(path: null);
      print('Backup.autoBackup - 自动备份完成');
    } catch (e) {
      print('Backup.autoBackup - 自动备份失败: $e');
    }
  }

  /// 检查是否应该备份（对应原项目的 shouldBackup）
  ///
  /// 返回 true 如果距离上次备份超过1天
  static bool shouldBackup() {
    final lastBackup = LocalConfig.lastBackup;
    final now = DateTime.now().millisecondsSinceEpoch;
    final oneDayInMillis = 24 * 60 * 60 * 1000; // 1天的毫秒数

    return lastBackup + oneDayInMillis < now;
  }

  /// 执行备份（加锁）（对应原项目的 backupLocked）
  ///
  /// [path] 备份保存路径（null=默认路径）
  /// [onProgress] 进度回调（0.0 - 1.0）
  static Future<void> backupLocked({
    String? path,
    void Function(double progress)? onProgress,
  }) async {
    if (_isBackingUp) {
      throw StateError('备份正在进行中，请勿重复操作');
    }

    _isBackingUp = true;

    try {
      await backup(path: path, onProgress: onProgress);
    } finally {
      _isBackingUp = false;
    }
  }

  /// 执行备份（对应原项目的 backup）
  ///
  /// [path] 备份保存路径（null=默认路径）
  /// [onProgress] 进度回调（0.0 - 1.0）
  static Future<void> backup({
    String? path,
    void Function(double progress)? onProgress,
  }) async {
    print('Backup - 开始备份 path:$path');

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

    await _writeListToJson(
      await appDb.replaceRuleDao.all,
      'replaceRule.json',
      bp,
    );
    onProgress?.call(0.35);

    await _writeListToJson(
      await appDb.readRecordDao.all,
      'readRecord.json',
      bp,
    );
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

    // Step 5: 导出服务器配置（加密）
    await _writeEncryptedJson(
      await appDb.serverDao.all,
      'servers.json',
      bp,
      aes,
    );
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
    onProgress?.call(0.90);

    // Step 11: 压缩为 ZIP
    final zf = await zipFilePath;
    await _compressToZip(bp, zf);
    onProgress?.call(0.95);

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
        print('Backup - 备份文件已保存到: ${destFile.path}');
      } catch (e) {
        print('Backup - 复制备份文件失败: $e');
      }
    } else {
      // 否则保存到默认位置（应用文档目录）
      try {
        final appDir = await getApplicationDocumentsDirectory();
        final backupDir = Directory('${appDir.path}/backups');
        if (!await backupDir.exists()) {
          await backupDir.create(recursive: true);
        }

        final sourceFile = File(zf);
        final destFile = File('${backupDir.path}/$backupFileName');
        await sourceFile.copy(destFile.path);
        print('Backup - 备份文件已保存到: ${destFile.path}');
      } catch (e) {
        print('Backup - 保存备份文件失败: $e');
      }
    }

    // Step 13: 上传到 WebDAV（仅上传已有 ZIP 文件，不重新执行备份）
    // 当 onlyLatestBackup 为 true 时，WebDAV 上传也使用 backup.zip 作为文件名
    // （对应原项目 onlyLatestBackup 对 WebDAV 文件名的影响）
    try {
      await AppWebDav().backUpWebDav(backupFileName);
      print('Backup - WebDAV 上传成功');
    } catch (e) {
      print('Backup - WebDAV 上传失败: $e');
    }

    // Step 14: 清理临时文件
    await _deleteDirectory(bp);
    await _deleteFile(zf);
    onProgress?.call(1.0);

    // Step 15: 上传背景图片到 WebDAV
    try {
      final bgFiles = ReadBookConfig.getAllPicBgStr();
      if (bgFiles.isNotEmpty) {
        final files = bgFiles.map((path) => File(path)).toList();
        await AppWebDav.upBgs(files);
        print('Backup - 背景图片上传完成');
      } else {
        print('Backup - 没有背景图片需要上传');
      }
    } catch (e) {
      print('Backup - 背景图片上传失败: $e');
    }

    print('Backup - 备份完成');
  }

  /// 写入列表到 JSON 文件（对应原项目的 writeListToJson）
  static Future<void> _writeListToJson(
    List<dynamic> list,
    String fileName,
    String path,
  ) async {
    if (list.isEmpty) {
      print('Backup._writeListToJson - $fileName 列表为空');
      return;
    }

    print('Backup._writeListToJson - $fileName 列表大小 ${list.length}');

    final file = File('$path/$fileName');
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }

    final json = jsonEncode(list.map((item) => item.toJson()).toList());
    await file.writeAsString(json);

    print('Backup._writeListToJson - $fileName 写入大小 ${await file.length()}');
  }

  /// 写入 JSON 文件
  static Future<void> _writeJson(
    dynamic data,
    String fileName,
    String path,
  ) async {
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
    final json = jsonEncode(list.map((item) => item.toJson()).toList());

    // 尝试加密
    String encryptedJson;
    try {
      encryptedJson = aes.encryptBase64(json);
    } catch (e) {
      print('Backup._writeEncryptedJson - 加密失败，使用明文: $e');
      encryptedJson = json;
    }

    final file = File('$path/$fileName');
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }

    await file.writeAsString(encryptedJson);
  }

  /// 备份配置（对应原项目的 SharedPreferences 备份逻辑）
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
        print('Backup._backupConfig - 没有需要备份的配置');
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
        if (key.contains('password') || key.contains('Password')) {
          // 加密敏感数据
          try {
            xmlValue = aes.encryptBase64(value.toString());
            type = 'encrypted-string';
          } catch (e) {
            print('Backup._backupConfig - 加密失败: $key, $e');
            xmlValue = value.toString();
            type = 'string';
          }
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

      print('Backup._backupConfig - 已备份 ${filteredKeys.length} 个配置项');
    } catch (e) {
      print('Backup._backupConfig - 失败: $e');
      // 创建空配置文件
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
  static Future<void> _compressToZip(String sourceDir, String zipPath) async {
    try {
      // 构建文件路径列表
      final paths = <String>[];
      for (final fileName in backupFileNames) {
        final filePath = '$sourceDir/$fileName';
        if (await File(filePath).exists()) {
          paths.add(filePath);
        }
      }

      if (paths.isEmpty) {
        throw StateError('没有文件可以压缩');
      }

      // 创建 ZIP 文件
      final encoder = ZipFileEncoder();
      encoder.create(zipPath);

      // 添加所有文件
      for (final filePath in paths) {
        encoder.addFile(File(filePath));
      }

      encoder.close();

      print('Backup._compressToZip - ZIP 文件已创建: $zipPath');
    } catch (e) {
      print('Backup._compressToZip 失败: $e');
      rethrow;
    }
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

      print('Backup.copyBackup - 文件已复制: ${targetFile.path}');
    } catch (e) {
      print('Backup.copyBackup 失败: $e');
      rethrow;
    }
  }

  /// 清除缓存（对应原项目的 clearCache）
  static Future<void> clearCache() async {
    final bp = await backupPath;
    final zf = await zipFilePath;

    await _deleteDirectory(bp);
    await _deleteFile(zf);

    print('Backup.clearCache - 缓存已清除');
  }

  /// 删除目录
  static Future<void> _deleteDirectory(String path) async {
    try {
      final dir = Directory(path);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (e) {
      print('Backup._deleteDirectory 失败: $e');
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
      print('Backup._deleteFile 失败: $e');
    }
  }
}
