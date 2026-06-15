import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// 文件工具类 - 对应原 Android 项目的 FileUtils.kt
class FileUtils {
  /// 获取应用文档目录
  static Future<String> getAppDocumentsPath() async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  /// 获取缓存目录（异步）
  static Future<String> getCachePath() async {
    final directory = await getTemporaryDirectory();
    return directory.path;
  }

  /// 获取缓存目录（同步版本，需要先调用initCachePath初始化）
  static String? _cachedCachePath;

  /// 初始化缓存路径（在应用启动时调用）
  static Future<void> initCachePath() async {
    _cachedCachePath = await getCachePath();
  }

  /// 获取缓存路径（同步）
  static String get cachePath {
    if (_cachedCachePath == null) {
      throw StateError('FileUtils.initCachePath() must be called first');
    }
    return _cachedCachePath!;
  }

  /// 获取文件对象（同步版本）
  static File getFile(String relativePath) {
    final fullPath = path.join(cachePath, relativePath);
    return File(fullPath);
  }

  /// 检查路径是否在目录内（安全检查）
  static bool isInDirectory(String filePath, String directoryPath) {
    try {
      final absoluteFilePath = File(filePath).absolute.path;
      final absoluteDirPath = Directory(directoryPath).absolute.path;
      return absoluteFilePath.startsWith(absoluteDirPath);
    } catch (_) {
      return false;
    }
  }

  /// 获取文件扩展名（不含点）
  static String getSuffix(String filePath) {
    final ext = path.extension(filePath);
    return ext.isNotEmpty ? ext.substring(1) : '';
  }

  /// 保存缓存文件
  static Future<String> saveCacheFile(String fileName, Uint8List bytes) async {
    final filePath = path.join(await getCachePath(), fileName);
    final file = File(filePath);
    await file.writeAsBytes(bytes);
    return fileName;
  }

  /// 获取缓存文件路径
  /// 对应原项目 CacheManager：先查文件缓存，再查数据库缓存
  static Future<String?> getCacheFilePath(String key) async {
    // 1. 查找文件缓存（对应原项目 ACache.get().getAsFile(key)）
    final cacheDir = await getCachePath();
    final file = File(path.join(cacheDir, key));
    if (await file.exists()) {
      return file.path;
    }
    // 2. 查找 flutter_cache_manager 中的缓存
    try {
      final fileInfo = await DefaultCacheManager().getFileFromCache(key);
      if (fileInfo != null) {
        return fileInfo.file.path;
      }
    } catch (_) {}
    return null;
  }

  /// 检测编码并解码
  static String detectEncodingAndDecode(Uint8List bytes) {
    // 简单实现：先尝试UTF-8，失败则使用GBK
    try {
      return utf8.decode(bytes);
    } catch (_) {
      try {
        return gbk.decode(bytes.toList());
      } catch (_) {
        return latin1.decode(bytes);
      }
    }
  }

  /// 获取外部存储目录（Android）
  static Future<String?> getExternalStoragePath() async {
    try {
      final directories = await getExternalStorageDirectory();
      return directories?.path;
    } catch (e) {
      return null;
    }
  }

  /// 创建目录（如果不存在）
  static Future<bool> createDirIfNotExist(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 删除文件或目录
  static Future<bool> deleteFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete(recursive: true);
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// 获取文件大小
  static Future<int> getFileSize(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        final stat = await file.stat();
        return stat.size;
      }
      return 0;
    } catch (e) {
      return 0;
    }
  }

  /// 格式化文件大小
  static String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  /// 检查文件是否存在
  static Future<bool> fileExists(String filePath) async {
    try {
      final file = File(filePath);
      return await file.exists();
    } catch (e) {
      return false;
    }
  }

  /// 获取文件扩展名
  static String getFileExtension(String filePath) {
    return path.extension(filePath).toLowerCase();
  }

  /// 获取文件名（不含扩展名）
  static String getFileNameWithoutExtension(String filePath) {
    return path.basenameWithoutExtension(filePath);
  }

  /// 获取完整文件名
  static String getFileName(String filePath) {
    return path.basename(filePath);
  }

  /// 复制文件
  static Future<bool> copyFile(String sourcePath, String targetPath) async {
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return false;

      await source.copy(targetPath);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 移动文件
  static Future<bool> moveFile(String sourcePath, String targetPath) async {
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return false;

      await source.rename(targetPath);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 读取文件内容为字符串
  static Future<String?> readFileAsString(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (e) {
      return null;
    }
  }

  /// 写入字符串到文件
  static Future<bool> writeStringToFile(String filePath, String content) async {
    try {
      final file = File(filePath);
      await file.writeAsString(content);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 写入字节数组到文件（对应原项目 FileUtils.writeBytes）
  static Future<bool> writeBytes(String filePath, Uint8List bytes) async {
    try {
      final file = File(filePath);
      await file.writeAsBytes(bytes);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 获取目录下所有文件
  static Future<List<File>> getFilesInDirectory(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return [];

      final entities = await dir.list().toList();
      return entities.whereType<File>().toList();
    } catch (e) {
      return [];
    }
  }

  /// 清理缓存目录
  static Future<bool> clearCache() async {
    try {
      final cacheDir = await getTemporaryDirectory();
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
        await cacheDir.create();
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 获取安全的文件路径（处理特殊字符）
  static String getSafeFilePath(String fileName) {
    // 移除或替换不安全的字符
    return fileName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
  }

  /// 获取路径（对应原项目 FileUtils.getPath）
  ///
  /// [baseDir] 基础目录
  /// [subDirs] 子目录列表
  /// [fileName] 文件名
  /// 返回：完整路径
  static String getPath(String baseDir, String subDir, String fileName) {
    return path.join(baseDir, subDir, fileName);
  }
}
