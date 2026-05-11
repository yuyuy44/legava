/// 图片加载器 - 对应原项目的 help/glide/ImageLoader.kt
///
/// Flutter优化方案：
/// - 使用 cached_network_image 包替代 Glide
/// - 提供与原项目一致的API接口
library;

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// 图片加载器
class ImageLoader {
  /// 单例实例
  static final ImageLoader _instance = ImageLoader._internal();

  factory ImageLoader() => _instance;

  ImageLoader._internal();

  /// 从URL加载图片字节数据
  ///
  /// 对应原项目: ImageLoader.loadBitmap()
  ///
  /// [url] 图片URL
  /// [headers] HTTP请求头（可选）
  /// 返回: 图片字节数据，失败返回null
  Future<Uint8List?> loadImageBytes(
    String url, {
    Map<String, String>? headers,
  }) async {
    try {
      final client = http.Client();
      try {
        final response = await client.get(Uri.parse(url), headers: headers);

        if (response.statusCode == 200) {
          return response.bodyBytes;
        } else {
          debugPrint('ImageLoader: 加载图片失败，状态码: ${response.statusCode}');
          return null;
        }
      } finally {
        client.close();
      }
    } catch (e) {
      debugPrint('ImageLoader: 加载图片异常: $e');
      return null;
    }
  }

  /// 从缓存加载图片
  ///
  /// [url] 图片URL
  /// 返回: 图片字节数据，缓存未命中返回null
  Future<Uint8List?> loadFromCache(String url) async {
    try {
      // 尝试从 cached_network_image 的缓存中获取
      final fileInfo = await DefaultCacheManager().getFileFromCache(url);

      if (fileInfo != null) {
        return await fileInfo.file.readAsBytes();
      }

      return null;
    } catch (e) {
      debugPrint('ImageLoader: 从缓存加载图片失败: $e');
      return null;
    }
  }

  /// 保存图片到缓存
  ///
  /// [url] 图片URL
  /// [bytes] 图片字节数据
  Future<void> saveToCache(String url, Uint8List bytes) async {
    try {
      // 保存到 cached_network_image 的缓存
      await DefaultCacheManager().putFile(url, bytes);
    } catch (e) {
      debugPrint('ImageLoader: 保存图片到缓存失败: $e');
    }
  }

  /// 清除缓存
  ///
  /// 对应原项目: Glide.clearDiskCache() + clearMemoryCache()
  Future<void> clearCache() async {
    try {
      // 清除内存缓存
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();

      // 清除磁盘缓存（cached_network_image）
      await DefaultCacheManager().emptyCache();

      debugPrint('ImageLoader: 缓存已清除');
    } catch (e) {
      debugPrint('ImageLoader: 清除缓存失败: $e');
    }
  }

  /// 获取缓存大小（字节）
  ///
  /// 对应原项目: Glide.getDiskCacheSize()
  Future<int> getCacheSize() async {
    try {
      // 获取临时目录（cached_network_image 的默认缓存位置）
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory('${tempDir.path}/libCachedImageData');

      if (!await cacheDir.exists()) {
        return 0;
      }

      // 计算总大小
      var totalSize = 0;
      await for (final entity in cacheDir.list(recursive: true)) {
        if (entity is File) {
          try {
            totalSize += await entity.length();
          } catch (e) {
            // 忽略无法访问的文件
          }
        }
      }

      return totalSize;
    } catch (e) {
      debugPrint('ImageLoader: 获取缓存大小失败: $e');
      return 0;
    }
  }

  /// 构建网络图片Widget
  ///
  /// 这是Flutter特有的优化方案，使用 cached_network_image
  ///
  /// [url] 图片URL
  /// [width] 宽度
  /// [height] 高度
  /// [fit] 填充方式
  /// [placeholder] 占位图
  /// [errorWidget] 错误图
  Widget buildNetworkImage({
    required String url,
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
    Widget? placeholder,
    Widget? errorWidget,
  }) {
    return CachedNetworkImage(
      imageUrl: url,
      width: width,
      height: height,
      fit: fit,
      placeholder: (context, url) =>
          placeholder ?? const Center(child: CircularProgressIndicator()),
      errorWidget: (context, url, error) =>
          errorWidget ?? const Icon(Icons.error),
    );
  }
}
