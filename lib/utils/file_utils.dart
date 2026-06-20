import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:mime/mime.dart' as mime;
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

  // ==================== 排序常量（对应原项目 FileUtils.kt Line 106-117）====================

  /// 按名称升序
  static const int byNameAsc = 0;

  /// 按名称降序
  static const int byNameDesc = 1;

  /// 按时间升序（原项目默认为最新优先）
  static const int byTimeAsc = 2;

  /// 按时间降序
  static const int byTimeDesc = 3;

  /// 按大小升序
  static const int bySizeAsc = 4;

  /// 按大小降序
  static const int bySizeDesc = 5;

  /// 按扩展名升序
  static const int byExtensionAsc = 6;

  /// 按扩展名降序
  static const int byExtensionDesc = 7;

  // ==================== 补全方法（对应原项目 FileUtils.kt）===================

  /// 获取文件的 MIME 类型（对应原项目 FileUtils.getMimeType Line 606-610）
  ///
  /// 原项目使用 Android 的 MimeTypeMap，Flutter 使用 mime 包替代。
  /// 无法识别时返回 `*/*`。
  static String getMimeType(String pathOrUrl) {
    return mime.lookupMimeType(pathOrUrl) ?? '*/*';
  }

  /// 复制目录（递归）（对应原项目 FileUtils.copy Line 363-385）
  ///
  /// 将源目录下的所有文件和子目录复制到目标目录。
  /// [src] 源目录
  /// [tar] 目标目录
  /// 返回：是否成功
  static Future<bool> copyDirectory(Directory src, Directory tar) async {
    try {
      if (!await src.exists()) return false;
      if (!await tar.exists()) {
        await tar.create(recursive: true);
      }
      await for (final entity in src.list()) {
        final targetPath = path.join(tar.path, path.basename(entity.path));
        if (entity is File) {
          await entity.copy(targetPath);
        } else if (entity is Directory) {
          await copyDirectory(entity, Directory(targetPath));
        }
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 追加文本内容（对应原项目 FileUtils.appendText Line 524-539）
  ///
  /// 如果文件不存在则创建。以追加模式写入，不覆盖已有内容。
  static Future<bool> appendText(String path, String content) async {
    try {
      final file = File(path);
      if (!await file.exists()) {
        await file.create(recursive: true);
      }
      await file.writeAsString(content, mode: FileMode.append);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 读取文件为字节数组（对应原项目 FileUtils.readBytes Line 434-456）
  ///
  /// 失败返回 null。
  static Future<Uint8List?> readBytes(String filepath) async {
    try {
      final file = File(filepath);
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } catch (e) {
      return null;
    }
  }

  /// 按指定方式排序文件列表（对应原项目 FileUtils.listFiles 中的排序逻辑）
  ///
  /// [files] 待排序的文件列表
  /// [sortType] 排序类型（byNameAsc/byNameDesc/byTimeAsc 等）
  /// 返回：排序后的新列表（不修改原列表）
  static List<File> sortFiles(List<File> files, int sortType) {
    final sorted = List<File>.from(files);
    switch (sortType) {
      case byNameAsc:
        sorted.sort(_compareByName);
        break;
      case byNameDesc:
        sorted.sort(_compareByName);
        return sorted.reversed.toList();
      case byTimeAsc:
        sorted.sort(_compareByTime);
        break;
      case byTimeDesc:
        sorted.sort(_compareByTime);
        return sorted.reversed.toList();
      case bySizeAsc:
        sorted.sort(_compareBySize);
        break;
      case bySizeDesc:
        sorted.sort(_compareBySize);
        return sorted.reversed.toList();
      case byExtensionAsc:
        sorted.sort(_compareByExtension);
        break;
      case byExtensionDesc:
        sorted.sort(_compareByExtension);
        return sorted.reversed.toList();
    }
    return sorted;
  }

  /// 按名称比较（对应原项目 SortByName）
  ///
  /// 目录排在文件之前，同类型按名称不区分大小写比较。
  static int _compareByName(File f1, File f2) {
    final isDir1 = f1.statSync().type == FileSystemEntityType.directory;
    final isDir2 = f2.statSync().type == FileSystemEntityType.directory;
    if (isDir1 && !isDir2) return -1;
    if (!isDir1 && isDir2) return 1;
    return f1.path.toLowerCase().compareTo(f2.path.toLowerCase());
  }

  /// 按时间比较（对应原项目 SortByTime）
  ///
  /// 目录排在文件之前，同类型按最后修改时间比较（最新优先）。
  static int _compareByTime(File f1, File f2) {
    final isDir1 = f1.statSync().type == FileSystemEntityType.directory;
    final isDir2 = f2.statSync().type == FileSystemEntityType.directory;
    if (isDir1 && !isDir2) return -1;
    if (!isDir1 && isDir2) return 1;
    final t1 = f1.statSync().modified;
    final t2 = f2.statSync().modified;
    return t1.isAfter(t2) ? -1 : 1;
  }

  /// 按大小比较（对应原项目 SortBySize）
  ///
  /// 目录排在文件之前，同类型按文件大小比较（从小到大）。
  static int _compareBySize(File f1, File f2) {
    final isDir1 = f1.statSync().type == FileSystemEntityType.directory;
    final isDir2 = f2.statSync().type == FileSystemEntityType.directory;
    if (isDir1 && !isDir2) return -1;
    if (!isDir1 && isDir2) return 1;
    final s1 = f1.statSync().size;
    final s2 = f2.statSync().size;
    return s1 < s2 ? -1 : 1;
  }

  /// 按扩展名比较（对应原项目 SortByExtension）
  ///
  /// 目录排在文件之前，同类型按名称不区分大小写比较。
  static int _compareByExtension(File f1, File f2) {
    final isDir1 = f1.statSync().type == FileSystemEntityType.directory;
    final isDir2 = f2.statSync().type == FileSystemEntityType.directory;
    if (isDir1 && !isDir2) return -1;
    if (!isDir1 && isDir2) return 1;
    return f1.path.toLowerCase().compareTo(f2.path.toLowerCase());
  }
}
