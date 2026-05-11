/// 崩溃日志对话框 - 对应原项目 CrashLogsDialog
///
/// 功能：
/// - 显示崩溃日志文件列表（从缓存目录和备份路径）
/// - 点击查看日志详情
/// - 支持清空日志
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../../helpers/config/app_config.dart';
import '../../constants/app_log.dart';

/// 崩溃日志文件信息
class CrashLogFile {
  final String name;
  final String filePath;
  final DateTime modifiedTime;

  CrashLogFile({
    required this.name,
    required this.filePath,
    required this.modifiedTime,
  });
}

/// 崩溃日志对话框
class CrashLogsDialog extends StatefulWidget {
  const CrashLogsDialog({super.key});

  @override
  State<CrashLogsDialog> createState() => _CrashLogsDialogState();
}

class _CrashLogsDialogState extends State<CrashLogsDialog> {
  List<CrashLogFile> _crashLogs = [];
  bool _isLoading = true;

  // Android SAF MethodChannel
  static const MethodChannel _safChannel = MethodChannel('com.legado.app/saf');

  @override
  void initState() {
    super.initState();
    _loadCrashLogs();
  }

  /// 加载崩溃日志文件列表
  Future<void> _loadCrashLogs() async {
    setState(() => _isLoading = true);

    try {
      final logs = <CrashLogFile>[];

      // 1. 从外部缓存目录加载
      await _loadFromExternalCache(logs);

      // 2. 从备份路径加载（如果配置）
      await _loadFromBackupPath(logs);

      // 去重并排序（按修改时间降序）
      final uniqueLogs = _deduplicateAndSort(logs);

      setState(() {
        _crashLogs = uniqueLogs;
        _isLoading = false;
      });
    } catch (e) {
      AppLog().put('CrashLogsDialog: 加载崩溃日志失败: $e');
      setState(() => _isLoading = false);
    }
  }

  /// 从外部缓存目录加载
  Future<void> _loadFromExternalCache(List<CrashLogFile> logs) async {
    try {
      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) return;

      final crashDir = Directory(path.join(cacheDirs.first.path, 'crash'));
      if (!await crashDir.exists()) return;

      await for (final entity in crashDir.list()) {
        if (entity is File) {
          final stat = await entity.stat();
          logs.add(
            CrashLogFile(
              name: entity.uri.pathSegments.last,
              filePath: entity.path,
              modifiedTime: stat.modified,
            ),
          );
        }
      }
    } catch (e) {
      AppLog().put('CrashLogsDialog: 从缓存目录加载失败: $e');
    }
  }

  /// 从备份路径加载
  Future<void> _loadFromBackupPath(List<CrashLogFile> logs) async {
    try {
      final backupPath = AppConfig.instance.backupPath;
      if (backupPath == null || backupPath.isEmpty) return;

      // 检查是否为 Android SAF URI
      if (backupPath.startsWith('content://') ||
          backupPath.startsWith('file://')) {
        // Android SAF 支持 - 使用 MethodChannel 调用原生代码
        if (Platform.isAndroid) {
          await _loadFromSafUri(backupPath, logs);
        } else {
          AppLog().put('CrashLogsDialog: 非 Android 平台不支持 SAF URI: $backupPath');
        }
        return;
      }

      // 普通文件路径
      final crashDir = Directory(path.join(backupPath, 'crash'));
      if (!await crashDir.exists()) return;

      await for (final entity in crashDir.list()) {
        if (entity is File) {
          final stat = await entity.stat();
          logs.add(
            CrashLogFile(
              name: entity.uri.pathSegments.last,
              filePath: entity.path,
              modifiedTime: stat.modified,
            ),
          );
        }
      }
    } catch (e) {
      AppLog().put('CrashLogsDialog: 从备份路径加载失败: $e');
    }
  }

  /// 从 Android SAF URI 加载（Android 平台特定）
  Future<void> _loadFromSafUri(String uri, List<CrashLogFile> logs) async {
    try {
      // 调用 Android 原生方法列出 crash 目录下的文件
      final result = await _safChannel.invokeMethod<List<dynamic>>(
        'listFiles',
        {'uri': uri, 'subdir': 'crash'},
      );

      if (result != null) {
        for (final item in result) {
          if (item is Map) {
            logs.add(
              CrashLogFile(
                name: item['name'] as String,
                filePath: item['path'] as String,
                modifiedTime: DateTime.fromMillisecondsSinceEpoch(
                  item['modifiedTime'] as int,
                ),
              ),
            );
          }
        }
      }
    } catch (e) {
      AppLog().put('CrashLogsDialog: 从 SAF URI 加载失败: $e');
    }
  }

  /// 去重并排序
  List<CrashLogFile> _deduplicateAndSort(List<CrashLogFile> logs) {
    // 按文件名去重（保留最新的）
    final uniqueMap = <String, CrashLogFile>{};
    for (final log in logs) {
      if (!uniqueMap.containsKey(log.name) ||
          log.modifiedTime.isAfter(uniqueMap[log.name]!.modifiedTime)) {
        uniqueMap[log.name] = log;
      }
    }

    // 按文件名降序排序（对齐原项目 Line 127）
    final uniqueLogs = uniqueMap.values.toList();
    uniqueLogs.sort((a, b) => b.name.compareTo(a.name));

    return uniqueLogs;
  }

  /// 清空崩溃日志
  Future<void> _clearCrashLogs() async {
    try {
      // 1. 清空外部缓存目录
      await _clearExternalCache();

      // 2. 清空备份路径（如果配置）
      await _clearBackupPath();

      // 重新加载
      await _loadCrashLogs();

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已清空崩溃日志')));
      }
    } catch (e) {
      AppLog().put('CrashLogsDialog: 清空崩溃日志失败: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('清空失败: $e')));
      }
    }
  }

  /// 清空外部缓存目录
  Future<void> _clearExternalCache() async {
    try {
      final cacheDirs = await getExternalCacheDirectories();
      if (cacheDirs == null || cacheDirs.isEmpty) return;

      final crashDir = Directory(path.join(cacheDirs.first.path, 'crash'));
      if (await crashDir.exists()) {
        await crashDir.delete(recursive: true);
      }
    } catch (e) {
      AppLog().put('CrashLogsDialog: 清空缓存目录失败: $e');
    }
  }

  /// 清空备份路径
  Future<void> _clearBackupPath() async {
    try {
      final backupPath = AppConfig.instance.backupPath;
      if (backupPath == null || backupPath.isEmpty) return;

      // 检查是否为 Android SAF URI
      if (backupPath.startsWith('content://') ||
          backupPath.startsWith('file://')) {
        // Android SAF 支持 - 使用 MethodChannel 调用原生代码
        if (Platform.isAndroid) {
          await _clearSafUri(backupPath);
        } else {
          AppLog().put('CrashLogsDialog: 非 Android 平台不支持 SAF URI: $backupPath');
        }
        return;
      }

      // 普通文件路径
      final crashDir = Directory(path.join(backupPath, 'crash'));
      if (await crashDir.exists()) {
        await crashDir.delete(recursive: true);
      }
    } catch (e) {
      AppLog().put('CrashLogsDialog: 清空备份路径失败: $e');
    }
  }

  /// 清空 Android SAF URI 目录（Android 平台特定）
  Future<void> _clearSafUri(String uri) async {
    try {
      // 调用 Android 原生方法删除 crash 目录
      await _safChannel.invokeMethod('deleteDirectory', {
        'uri': uri,
        'subdir': 'crash',
      });
    } catch (e) {
      AppLog().put('CrashLogsDialog: 清空 SAF URI 目录失败: $e');
    }
  }

  /// 显示日志文件内容
  Future<void> _showLogFile(CrashLogFile logFile) async {
    try {
      final file = File(logFile.filePath);
      if (!await file.exists()) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('文件不存在')));
        }
        return;
      }

      final content = await file.readAsString();

      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(logFile.name),
            content: SizedBox(
              width: double.maxFinite,
              height: 400,
              child: SingleChildScrollView(child: SelectableText(content)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('关闭'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      AppLog().put('CrashLogsDialog: 读取日志文件失败: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('读取失败: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('崩溃日志'),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _crashLogs.isEmpty
            ? const Center(child: Text('暂无崩溃日志'))
            : ListView.builder(
                itemCount: _crashLogs.length,
                itemBuilder: (context, index) {
                  final logFile = _crashLogs[index];
                  return ListTile(
                    title: Text(logFile.name),
                    subtitle: Text(_formatTime(logFile.modifiedTime)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showLogFile(logFile),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: _crashLogs.isEmpty ? null : _clearCrashLogs,
          child: const Text('清空'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }

  /// 格式化时间
  String _formatTime(DateTime time) {
    return '${time.year}-${time.month.toString().padLeft(2, '0')}-${time.day.toString().padLeft(2, '0')} '
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}
