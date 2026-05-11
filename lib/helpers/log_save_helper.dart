/// 日志保存工具 - 对应原项目 AboutFragment 的 saveLog() 和 createHeapDump()
///
/// 功能：
/// - 保存日志到备份目录（压缩为 ZIP）
/// - 创建堆转储（Android 平台特定）
library;

import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../constants/app_log.dart';
import '../helpers/config/app_config.dart';
import '../helpers/crash_handler.dart';
import '../utils/zip_utils.dart';

/// 日志保存工具类
class LogSaveHelper {
  /// 保存日志到备份目录
  ///
  /// 对应原项目: AboutFragment.saveLog() L124-141
  static Future<void> saveLog() async {
    try {
      final backupPath = AppConfig.instance.backupPath;
      if (backupPath == null || backupPath.isEmpty) {
        AppLog().put('LogSaveHelper: 未设置备份目录');
        return;
      }

      if (!AppConfig.instance.recordLog) {
        AppLog().put('LogSaveHelper: 未开启日志记录，请去其他设置里打开记录日志');
        // 等待 3 秒让用户看到提示
        await Future.delayed(const Duration(seconds: 3));
      }

      // TODO: Android SAF 支持 - 如果 backupPath 是 URI
      if (backupPath.startsWith('content://') ||
          backupPath.startsWith('file://')) {
        AppLog().put('LogSaveHelper: TODO: 备份路径为 URI，需要 Android SAF 支持');
        return;
      }

      final backupDir = Directory(backupPath);
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      // 复制日志文件
      await _copyLogs(backupDir);

      // 复制堆转储文件
      await _copyHeapDump(backupDir);

      AppLog().put('LogSaveHelper: 已保存至备份目录');
    } catch (e) {
      AppLog().put('LogSaveHelper: 保存日志出错\n$e', error: e);
    }
  }

  /// 创建堆转储
  ///
  /// 对应原项目: AboutFragment.createHeapDump() L143-165
  static Future<void> createHeapDump() async {
    try {
      final backupPath = AppConfig.instance.backupPath;
      if (backupPath == null || backupPath.isEmpty) {
        AppLog().put('LogSaveHelper: 未设置备份目录');
        return;
      }

      if (!AppConfig.instance.recordHeapDump) {
        AppLog().put('LogSaveHelper: 未开启堆转储记录，请去其他设置里打开记录堆转储');
        // 等待 3 秒让用户看到提示
        await Future.delayed(const Duration(seconds: 3));
      }

      AppLog().put('LogSaveHelper: 开始创建堆转储');

      // 触发 GC
      // Dart 没有直接的 System.gc()，但可以通过以下方式提示 GC
      // ignore: unused_local_variable
      final dummy = List.filled(1000, 0);

      // 调用 CrashHandler.doHeapDump
      await CrashHandler.doHeapDump(manually: true);

      // TODO: Android SAF 支持
      if (backupPath.startsWith('content://') ||
          backupPath.startsWith('file://')) {
        AppLog().put('LogSaveHelper: TODO: 备份路径为 URI，需要 Android SAF 支持');
        return;
      }

      final backupDir = Directory(backupPath);
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      final success = await _copyHeapDump(backupDir);
      if (!success) {
        AppLog().put('LogSaveHelper: 未找到堆转储文件');
      } else {
        AppLog().put('LogSaveHelper: 已保存至备份目录');
      }
    } catch (e) {
      AppLog().put('LogSaveHelper: 保存堆转储失败\n$e', error: e);
    }
  }

  /// 复制日志文件到备份目录
  ///
  /// 对应原项目: AboutFragment.copyLogs() L167-187
  static Future<void> _copyLogs(Directory backupDir) async {
    try {
      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) return;

      final cacheDir = cacheDirs.first;
      final logFiles = Directory(path.join(cacheDir.path, 'logs'));
      final crashFiles = Directory(path.join(cacheDir.path, 'crash'));
      final logcatFile = File(path.join(cacheDir.path, 'logcat.txt'));

      // 生成 logcat 日志
      await _dumpLogcat(logcatFile);

      // 压缩日志文件
      final zipFile = File(path.join(cacheDir.path, 'logs.zip'));
      final filesToZip = <FileSystemEntity>[];

      if (await logFiles.exists()) filesToZip.add(logFiles);
      if (await crashFiles.exists()) filesToZip.add(crashFiles);
      if (await logcatFile.exists()) filesToZip.add(logcatFile);

      if (filesToZip.isNotEmpty) {
        await ZipUtils.zipFiles(filesToZip, zipFile);

        // 删除备份目录中已有的 logs.zip
        final existingZip = File(path.join(backupDir.path, 'logs.zip'));
        if (await existingZip.exists()) {
          await existingZip.delete();
        }

        // 复制到备份目录
        await zipFile.copy(path.join(backupDir.path, 'logs.zip'));

        // 删除临时 zip 文件
        await zipFile.delete();
      }
    } catch (e) {
      AppLog().put('LogSaveHelper: 复制日志文件失败: $e', error: e);
    }
  }

  /// 复制堆转储文件到备份目录
  ///
  /// 对应原项目: AboutFragment.copyHeapDump() L189-201
  static Future<bool> _copyHeapDump(Directory backupDir) async {
    try {
      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) return false;

      final heapDumpDir = Directory(
        path.join(cacheDirs.first.path, 'heapDump'),
      );
      if (!await heapDumpDir.exists()) return false;

      // 获取第一个堆转储文件
      final heapFiles = await heapDumpDir.list().toList();
      if (heapFiles.isEmpty) return false;

      final heapFile = heapFiles.first as File;

      // 删除备份目录中已有的 heapDump 文件夹
      final existingHeapDumpDir = Directory(
        path.join(backupDir.path, 'heapDump'),
      );
      if (await existingHeapDumpDir.exists()) {
        await existingHeapDumpDir.delete(recursive: true);
      }

      // 创建 heapDump 文件夹
      final newHeapDumpDir = Directory(path.join(backupDir.path, 'heapDump'));
      if (!await newHeapDumpDir.exists()) {
        await newHeapDumpDir.create(recursive: true);
      }

      // 复制文件
      await heapFile.copy(
        path.join(newHeapDumpDir.path, heapFile.uri.pathSegments.last),
      );

      return true;
    } catch (e) {
      AppLog().put('LogSaveHelper: 复制堆转储文件失败: $e', error: e);
      return false;
    }
  }

  /// 导出 logcat 日志
  ///
  /// 对应原项目: AboutFragment.dumpLogcat() L203-212
  static Future<void> _dumpLogcat(File logcatFile) async {
    try {
      if (Platform.isAndroid) {
        // Android 平台：执行 logcat 命令
        final result = await Process.run('logcat', ['-d']);
        await logcatFile.writeAsString(result.stdout as String);
      } else {
        // 其他平台：创建空文件或写入提示信息
        await logcatFile.writeAsString('Logcat 仅在 Android 平台可用\n');
      }
    } catch (e) {
      AppLog().put('LogSaveHelper: 保存 Logcat 失败\n$e', error: e);
    }
  }
}
