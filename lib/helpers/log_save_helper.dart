/// 日志保存工具 - 对应原项目 AboutFragment 的 saveLog() 和 createHeapDump()
///
/// 功能：
/// - 保存日志到备份目录（压缩为 ZIP）
/// - 创建堆转储（Android 平台特定）
/// - 支持 Android SAF (Storage Access Framework) URI 备份路径
library;

import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../helpers/config/app_config.dart';
import '../helpers/crash_handler.dart';
import '../utils/zip_utils.dart';

/// Android SAF MethodChannel（与 association_import_helper.dart 和 crash_logs_dialog.dart 共用）
const MethodChannel _safChannel = MethodChannel('com.legado.app/saf');

/// 日志保存工具类
class LogSaveHelper {
  /// 保存日志到备份目录
  ///
  /// 对应原项目: AboutFragment.saveLog() L124-141
  static Future<void> saveLog() async {
    try {
      final backupPath = AppConfig.instance.backupPath;
      if (backupPath == null || backupPath.isEmpty) {
        print('LogSaveHelper: 未设置备份目录');
        return;
      }

      if (!AppConfig.instance.recordLog) {
        print('LogSaveHelper: 未开启日志记录，请去其他设置里打开记录日志');
        // 等待 3 秒让用户看到提示
        await Future.delayed(const Duration(seconds: 3));
      }

      // 判断备份路径是否为 SAF URI
      if (_isSafUri(backupPath)) {
        if (Platform.isAndroid) {
          await _copyLogsSaf(backupPath);
          await _copyHeapDumpSaf(backupPath);
        } else {
          print('LogSaveHelper: 非 Android 平台不支持 SAF URI: $backupPath');
        }
      } else {
        final backupDir = Directory(backupPath);
        if (!await backupDir.exists()) {
          await backupDir.create(recursive: true);
        }
        // 复制日志文件
        await _copyLogs(backupDir);
        // 复制堆转储文件
        await _copyHeapDump(backupDir);
      }

      print('LogSaveHelper: 已保存至备份目录');
    } catch (e) {
      print('LogSaveHelper: 保存日志出错\n$e');
    }
  }

  /// 创建堆转储
  ///
  /// 对应原项目: AboutFragment.createHeapDump() L143-165
  static Future<void> createHeapDump() async {
    try {
      final backupPath = AppConfig.instance.backupPath;
      if (backupPath == null || backupPath.isEmpty) {
        print('LogSaveHelper: 未设置备份目录');
        return;
      }

      if (!AppConfig.instance.recordHeapDump) {
        print('LogSaveHelper: 未开启堆转储记录，请去其他设置里打开记录堆转储');
        // 等待 3 秒让用户看到提示
        await Future.delayed(const Duration(seconds: 3));
      }

      print('LogSaveHelper: 开始创建堆转储');

      // 触发 GC
      // Dart 没有直接的 System.gc()，但可以通过以下方式提示 GC
      List.filled(1000, 0);

      // 调用 CrashHandler.doHeapDump
      await CrashHandler.doHeapDump(manually: true);

      // 判断备份路径是否为 SAF URI
      if (_isSafUri(backupPath)) {
        if (Platform.isAndroid) {
          final success = await _copyHeapDumpSaf(backupPath);
          if (!success) {
            print('LogSaveHelper: 未找到堆转储文件');
          } else {
            print('LogSaveHelper: 已保存至备份目录');
          }
        } else {
          print('LogSaveHelper: 非 Android 平台不支持 SAF URI: $backupPath');
        }
      } else {
        final backupDir = Directory(backupPath);
        if (!await backupDir.exists()) {
          await backupDir.create(recursive: true);
        }

        final success = await _copyHeapDump(backupDir);
        if (!success) {
          print('LogSaveHelper: 未找到堆转储文件');
        } else {
          print('LogSaveHelper: 已保存至备份目录');
        }
      }
    } catch (e) {
      print('LogSaveHelper: 保存堆转储失败\n$e');
    }
  }

  /// 判断路径是否为 SAF URI
  ///
  /// 对应原项目: FileDoc.isContentScheme 判断
  static bool _isSafUri(String path) {
    return path.startsWith('content://') || path.startsWith('file://');
  }

  /// 通过 SAF 复制日志文件到备份目录
  ///
  /// 对应原项目: AboutFragment.copyLogs(doc: FileDoc) L167-187
  /// 使用 MethodChannel 调用 Android 原生 SAF 操作
  static Future<void> _copyLogsSaf(String backupUri) async {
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

        // 读取 zip 文件字节
        final zipBytes = await zipFile.readAsBytes();

        // 删除备份目录中已有的 logs.zip（对应原项目 doc.find("logs.zip")?.delete()）
        await _safChannel.invokeMethod<void>('deleteFile', {
          'uri': backupUri,
          'fileName': 'logs.zip',
        });

        // 通过 SAF 写入 zip 文件（对应原项目 doc.createFileIfNotExist("logs.zip").openOutputStream()）
        await _safChannel.invokeMethod<void>('writeFile', {
          'uri': backupUri,
          'fileName': 'logs.zip',
          'bytes': Uint8List.fromList(zipBytes),
        });

        // 删除临时 zip 文件
        if (await zipFile.exists()) {
          await zipFile.delete();
        }
      }
    } catch (e) {
      print('LogSaveHelper: SAF 复制日志文件失败: $e');
    }
  }

  /// 通过 SAF 复制堆转储文件到备份目录
  ///
  /// 对应原项目: AboutFragment.copyHeapDump(doc: FileDoc) L189-201
  /// 使用 MethodChannel 调用 Android 原生 SAF 操作
  static Future<bool> _copyHeapDumpSaf(String backupUri) async {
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

      // 读取堆转储文件字节
      final heapBytes = await heapFile.readAsBytes();

      // 删除备份目录中已有的 heapDump 文件夹（对应原项目 doc.find("heapDump")?.delete()）
      await _safChannel.invokeMethod<void>('deleteFile', {
        'uri': backupUri,
        'fileName': 'heapDump',
      });

      // 创建 heapDump 文件夹（对应原项目 doc.createFolderIfNotExist("heapDump")）
      // 写入堆转储文件（对应原项目 heapDumpDoc.createFileIfNotExist(heapFile.name).openOutputStream()）
      await _safChannel.invokeMethod<void>('writeFile', {
        'uri': backupUri,
        'fileName': heapFile.uri.pathSegments.last,
        'subdir': 'heapDump',
        'bytes': Uint8List.fromList(heapBytes),
      });

      return true;
    } catch (e) {
      print('LogSaveHelper: SAF 复制堆转储文件失败: $e');
      return false;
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
      print('LogSaveHelper: 复制日志文件失败: $e');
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
      print('LogSaveHelper: 复制堆转储文件失败: $e');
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
      print('LogSaveHelper: 保存 Logcat 失败\n$e');
    }
  }
}
