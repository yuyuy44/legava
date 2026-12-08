/// 图片提供者 - 对应原 Android 项目的 ImageProvider.kt
///
/// 负责：
/// - 图片缓存（网络/本地书籍）
/// - 图片尺寸获取
/// - 错误处理
///
/// 采用混合方案：
/// - 业务逻辑完全对齐原项目（cacheImage、getImageSize、getImage）
/// - 缓存管理使用 Flutter 最佳实践（ImageCache + cached_network_image）
library;

import 'dart:async';
import 'dart:io';

import '../utils/file_utils.dart';

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle, Uint8List;

import '../helpers/config/app_config.dart';
import '../utils/string_extensions.dart';
import '../data/entities/book.dart'; // Book
import '../data/entities/book_source.dart'; // BookSource
import '../helpers/book/book_help.dart'; // BookHelp
import '../helpers/image_loader.dart'; // ImageLoader（无书源时的下载兜底）
import '../constants/app_log.dart'; // AppLog
// BookExtensions (isEpub, isPdf, isMobi)
import '../models/local_book/epub_file.dart'; // EpubFile
import '../models/local_book/pdf_file.dart'; // PdfFile
import '../models/local_book/mobi_file.dart'; // MobiFile;

/// 图片提供者管理器（单例 object）
class ImageProviderManager {
  /// M = 1024 * 1024 (1MB)
  static const int M = 1024 * 1024;

  /// 最大缓存大小（MB）
  static int _maxCacheSizeMB = 50;

  /// 图片加载错误占位图字节缓存（避免 AssetImage 触发 rootBundle.load 被 drift 阻塞）
  static Uint8List? _errorImageBytes;

  /// 获取 Flutter 的图片缓存
  static ImageCache get imageCache => PaintingBinding.instance.imageCache;

  /// 预加载图片加载错误占位图字节（必须在 drift 初始化之前调用）
  ///
  /// 原因：与 BookCover.preloadDefaultCover 同理，AssetImage 解析时调用
  /// rootBundle.load()，会被 drift 的 NativeDatabase.createInBackground 后台
  /// Isolate 干扰导致永久阻塞。预加载字节后，getErrorImageProvider() 改用
  /// MemoryImage 返回缓存字节。
  static Future<void> preloadErrorImage() async {
    if (_errorImageBytes != null) return;
    try {
      final byteData = await rootBundle.load('assets/image_loading_error.png');
      _errorImageBytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
    } catch (e) {
      AppLog().put('ImageProviderManager.preloadErrorImage 加载失败', error: e);
    }
  }

  /// 获取图片加载错误占位图 ImageProvider
  ///
  /// 优先使用预加载的字节（MemoryImage），未预加载时回退到 AssetImage。
  static ImageProvider getErrorImageProvider() {
    if (_errorImageBytes != null) {
      return MemoryImage(_errorImageBytes!);
    }
    return const AssetImage('assets/image_loading_error.png');
  }

  /// 初始化
  static Future<void> init() async {
    // 从配置加载缓存大小
    _maxCacheSizeMB = AppConfig.instance.bitmapCacheSize;

    // 确保在 1-1024 MB 范围内
    if (_maxCacheSizeMB < 1 || _maxCacheSizeMB > 1024) {
      _maxCacheSizeMB = 50;
      AppConfig.instance.bitmapCacheSize = 50;
    }

    // 配置 Flutter 图片缓存
    imageCache.maximumSize = 1000; // 最多缓存 1000 张图片
    imageCache.maximumSizeBytes = _maxCacheSizeMB * M;
  }

  /// 更新缓存大小配置
  static Future<void> updateCacheSize(int sizeMB) async {
    _maxCacheSizeMB = sizeMB.clamp(1, 1024);
    AppConfig.instance.bitmapCacheSize = _maxCacheSizeMB;

    // 更新 Flutter 图片缓存限制
    imageCache.maximumSizeBytes = _maxCacheSizeMB * M;

    // 如果当前缓存超出新限制，清除缓存
    if (imageCache.currentSizeBytes > imageCache.maximumSizeBytes) {
      clear();
    }
  }

  /// 缓存网络图片和本地书籍图片
  ///
  /// [book] 书籍对象
  /// [src] 图片源路径
  /// [bookSource] 书源对象（可选）
  /// 返回缓存文件路径
  ///
  /// 对应原项目：suspend fun cacheImage(book: Book, src: String, bookSource: BookSource?): File (Line 124-150)
  static Future<File> cacheImage(
    Book book,
    String src,
    BookSource? bookSource,
  ) async {
    // 获取图片文件路径（对应原项目 Line 130）
    final vFile = await BookHelp.getImage(book, src);

    // 检查图片是否存在（对应原项目 Line 131）
    if (!await BookHelp.isImageExist(book, src)) {
      // 根据书籍类型获取图片流（对应原项目 Line 132-140）
      List<int>? imageData;

      final lowerBookUrl = book.bookUrl.toLowerCase();
      final lowerOriginName = book.originName.toLowerCase();
      bool localNameMatches(String extension) =>
          lowerBookUrl.endsWith(extension) ||
          lowerOriginName.endsWith(extension);

      if (book.isLocal && localNameMatches('.epub')) {
        // EPUB 书籍（对应原项目 Line 133）
        imageData = await EpubFile.parseImage(book, src);
      } else if (book.isLocal && localNameMatches('.pdf')) {
        // PDF 书籍（对应原项目 Line 134）
        imageData = await PdfFile.parseImage(book, src);
      } else if (book.isLocal &&
          (localNameMatches('.mobi') ||
              localNameMatches('.azw') ||
              localNameMatches('.azw3'))) {
        // MOBI/AZW/AZW3 书籍（对应原项目 Line 135）
        final mobiFile = MobiFile(book);
        imageData = await mobiFile.getImage(book, src);
      } else {
        // 网络书籍，保存图片（对应原项目 Line 137）
        //
        // 没有显式 bookSource 时也必须下载：排版阶段
        //（ChapterProvider._setTypeImage）传的就是 null，
        // 以前这里 `if (bookSource != null)` 才下载 —— 文件永远不存在，
        // getImageSize 返回 0，图片被整张跳过。
        // 非漫画源的图集类书源因此只显示「标题 + 共 N 张」两行文字。
        if (bookSource != null) {
          await BookHelp.saveImage(bookSource, book, src);
        } else {
          // 用书源域名做 Referer：图床普遍防盗链，缺了就是 403。
          final bytes = await ImageLoader().load(
            src,
            headers: {'Referer': book.origin},
          );
          if (bytes != null && bytes.isNotEmpty) {
            await BookHelp.writeImage(book, src, bytes);
          }
        }
        imageData = null;
      }

      // 如果获取到图片数据，保存到文件（对应原项目 Line 141-146）
      if (imageData != null && imageData.isNotEmpty) {
        final newFile = File(vFile.path);

        // 确保目录存在
        if (!newFile.parent.existsSync()) {
          newFile.parent.createSync(recursive: true);
        }

        // 写入文件
        await newFile.writeAsBytes(imageData);
      }
    }

    return vFile;
  }

  /// 获取图片宽度高度信息
  ///
  /// [book] 书籍对象
  /// [src] 图片源路径
  /// [bookSource] 书源对象（可选）
  /// 返回图片尺寸 (width, height)
  ///
  /// 对应原项目：suspend fun getImageSize(book: Book, src: String, bookSource: BookSource?): Size
  static Future<Size> getImageSize(
    dynamic book,
    String src,
    dynamic bookSource,
  ) async {
    final file = await cacheImage(book, src, bookSource);

    if (!file.existsSync()) {
      return const Size(0, 0);
    }

    try {
      // 解码图片获取尺寸
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();

      final width = frame.image.width;
      final height = frame.image.height;

      codec.dispose();
      frame.image.dispose();

      return Size(width.toDouble(), height.toDouble());
    } catch (e) {
      // 获取图片尺寸失败

      // 返回默认错误图片尺寸
      return const Size(100, 100);
    }
  }

  /// 获取图片（使用 LRU 缓存）
  ///
  /// [book] 书籍对象
  /// [src] 图片源路径
  /// [width] 目标宽度
  /// [height] 目标高度（可选）
  /// 返回 ImageProvider（可直接用于 Image widget）
  ///
  /// 对应原项目：fun getImage(book: Book, src: String, width: Int, height: Int? = null): Bitmap (Line 179-206)
  static Future<ImageProvider<Object>> getImage(
    Book book,
    String src,
    int width,
    int? height,
  ) async {
    // 检查是否需要替换规则（对应原项目 Line 186-189）
    if (book.getUseReplaceRule() && src.isEmpty) {
      book.setUseReplaceRule(false);
    }

    // 获取文件路径（对应原项目 Line 190）
    final vFile = await BookHelp.getImage(book, src);

    // 如果文件不存在，返回错误图片（对应原项目 Line 191）
    if (!vFile.existsSync()) {
      return getErrorImageProvider();
    }

    // 检查缓存（对应原项目 Line 194-195）
    // Flutter 的 ImageCache 自动管理，无需手动检查

    // 返回 FileImage（Flutter 自动缓存）
    return FileImage(vFile);
  }

  /// 加载图片（通用方法，返回 ImageProvider）
  ///
  /// [path] 图片路径
  /// [loadOnlyWifi] 是否仅在 WiFi 下加载
  static ImageProvider<Object> loadImage(
    String? path, {
    bool loadOnlyWifi = false,
  }) {
    // 如果路径为空，返回错误图片
    if (path == null || path.isEmpty) {
      return getErrorImageProvider();
    }

    // 如果是本地文件
    final localPath = FileUtils.filePathFromUri(path);
    if (FileUtils.isAbsolutePath(localPath)) {
      final file = File(localPath);
      if (!file.existsSync()) {
        return getErrorImageProvider();
      }
      return FileImage(file);
    }

    // 如果是网络图片
    if (path.isAbsUrl()) {
      // 使用 NetworkImage（Flutter 自动缓存）
      // 注意：Flutter 的 NetworkImage 已经内置了缓存功能
      // 如果需要 WiFi 限制，可以在应用层实现
      return NetworkImage(path);
    }

    // 其他情况，尝试作为资产图片
    return AssetImage(path);
  }

  /// 预加载图片到缓存
  ///
  /// [context] BuildContext
  /// [path] 图片路径
  static Future<void> preloadImage(BuildContext context, String? path) async {
    if (path == null || path.isEmpty) return;

    try {
      final provider = loadImage(path);
      await precacheImage(provider, context);
    } catch (e) {
      // 预加载图片失败
    }
  }

  /// 批量预加载图片
  ///
  /// [context] BuildContext
  /// [paths] 图片路径列表
  static Future<void> preloadImages(
    BuildContext context,
    List<String?> paths,
  ) async {
    for (final path in paths) {
      await preloadImage(context, path);
    }
  }

  /// 清除所有缓存
  ///
  /// 对应原项目：fun clear() { bitmapLruCache.evictAll() }
  static void clear() {
    imageCache.clear();
    imageCache.clearLiveImages();
  }

  /// 获取缓存统计信息
  static Map<String, dynamic> getCacheStats() {
    return {
      'size': imageCache.currentSize,
      'sizeMB': (imageCache.currentSize / M).toStringAsFixed(2),
      'maxSize': imageCache.maximumSizeBytes,
      'maxSizeMB': _maxCacheSizeMB,
    };
  }
}
