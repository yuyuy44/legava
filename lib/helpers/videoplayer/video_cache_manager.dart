/// 视频缓存管理器
///
/// 管理视频/音频文件的缓存，对应原项目ExoPlayerHelper的缓存功能
library;

import 'dart:io';
import 'dart:typed_data'; // Uint8List
import 'package:path_provider/path_provider.dart';

/// 视频缓存管理器
class VideoCacheManager {
  /// 最大缓存大小（100MB）
  static const int maxCacheSize = 100 * 1024 * 1024;

  /// 获取缓存目录
  ///
  /// 返回: 缓存目录
  static Future<Directory> getCacheDir() async {
    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory('${tempDir.path}/video_cache');

    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    return cacheDir;
  }

  /// 获取缓存文件大小
  ///
  /// 返回: 缓存文件总大小（字节）
  static Future<int> getCacheSize() async {
    final cacheDir = await getCacheDir();
    final files = await cacheDir.list().toList();

    var totalSize = 0;
    for (final file in files) {
      if (file is File) {
        totalSize += await file.length();
      }
    }

    return totalSize;
  }

  /// 清理过期缓存
  ///
  /// 当缓存超过最大限制时，删除最旧的文件
  static Future<void> cleanCache() async {
    final cacheDir = await getCacheDir();
    final files = await cacheDir.list().toList();

    // 计算总大小
    var totalSize = 0;
    final fileMap = <File, DateTime>{};

    for (final file in files) {
      if (file is File) {
        final stat = await file.stat();
        fileMap[file] = stat.modified;
        totalSize += stat.size;
      }
    }

    // 如果超过限制，删除最旧的文件
    if (totalSize > maxCacheSize) {
      // 按修改时间排序
      final sortedFiles = fileMap.keys.toList();
      sortedFiles.sort((a, b) => fileMap[a]!.compareTo(fileMap[b]!));

      // 删除最旧的文件直到低于限制
      for (final file in sortedFiles) {
        if (totalSize <= maxCacheSize * 0.8) {
          // 清理到80%就停止
          break;
        }

        if (await file.exists()) {
          final size = await file.length();
          await file.delete();
          totalSize -= size;
        }
      }
    }
  }

  /// 清空所有缓存
  ///
  /// 警告：这将删除所有缓存文件
  static Future<void> clearAllCache() async {
    final cacheDir = await getCacheDir();

    if (await cacheDir.exists()) {
      await cacheDir.delete(recursive: true);
      await cacheDir.create(recursive: true);
    }
  }

  /// 获取缓存文件数量
  ///
  /// 返回: 缓存文件数量
  static Future<int> getCacheFileCount() async {
    final cacheDir = await getCacheDir();
    final files = await cacheDir.list().toList();

    return files.whereType<File>().length;
  }

  /// 检查URL是否已缓存
  ///
  /// [url] 视频URL
  ///
  /// 返回: 是否已缓存
  static Future<bool> isCached(String url) async {
    final cacheDir = await getCacheDir();
    final fileName = _getUrlHash(url);
    final cachedFile = File('${cacheDir.path}/$fileName');

    return await cachedFile.exists();
  }

  /// 获取缓存文件路径
  ///
  /// [url] 视频URL
  ///
  /// 返回: 缓存文件路径，如果未缓存返回null
  static Future<String?> getCachedFilePath(String url) async {
    final cacheDir = await getCacheDir();
    final fileName = _getUrlHash(url);
    final cachedFile = File('${cacheDir.path}/$fileName');

    if (await cachedFile.exists()) {
      return cachedFile.path;
    }

    return null;
  }

  /// 保存文件到缓存
  ///
  /// [url] 视频URL
  /// [data] 文件数据
  static Future<void> saveToCache(String url, Uint8List data) async {
    final cacheDir = await getCacheDir();
    final fileName = _getUrlHash(url);
    final cachedFile = File('${cacheDir.path}/$fileName');

    await cachedFile.writeAsBytes(data);

    // 清理过期缓存
    await cleanCache();
  }

  /// 从缓存读取文件
  ///
  /// [url] 视频URL
  ///
  /// 返回: 文件数据，如果未缓存返回null
  static Future<Uint8List?> readFromCache(String url) async {
    final cacheDir = await getCacheDir();
    final fileName = _getUrlHash(url);
    final cachedFile = File('${cacheDir.path}/$fileName');

    if (await cachedFile.exists()) {
      return await cachedFile.readAsBytes();
    }

    return null;
  }

  /// 删除缓存文件
  ///
  /// [url] 视频URL
  static Future<void> removeFromCache(String url) async {
    final cacheDir = await getCacheDir();
    final fileName = _getUrlHash(url);
    final cachedFile = File('${cacheDir.path}/$fileName');

    if (await cachedFile.exists()) {
      await cachedFile.delete();
    }
  }

  /// 获取URL的哈希值（用作文件名）
  ///
  /// [url] 视频URL
  ///
  /// 返回: 哈希字符串
  static String _getUrlHash(String url) {
    // 简单的哈希算法
    var hash = 0;
    for (var i = 0; i < url.length; i++) {
      final char = url.codeUnitAt(i);
      hash = ((hash << 5) - hash) + char;
      hash = hash & hash; // 转换为32位整数
    }

    // 转换为十六进制字符串
    return hash.abs().toRadixString(16).padLeft(8, '0');
  }
}
