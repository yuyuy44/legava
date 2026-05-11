/// 静态资源服务 - 对应原项目 app/web/utils/AssetsWeb.kt
///
/// 提供 Web UI 静态文件服务（HTML/CSS/JS/图片等）
library;

import 'dart:io'; // File
import 'package:flutter/services.dart' show rootBundle; // Flutter assets
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart'; // getApplicationDocumentsDirectory
import 'package:shelf/shelf.dart' as shelf;

/// AssetsWeb 静态资源服务（对应原项目 AssetsWeb）
class AssetsWeb {
  final String rootPath;

  AssetsWeb([this.rootPath = 'web']);

  /// 获取静态资源响应（对应原项目 getResponse Line 21-30）
  Future<shelf.Response> getResponse(String reqPath) async {
    var path1 = reqPath;

    // 处理根路径（对应原项目逻辑）
    if (path1 == '/' || path1.isEmpty) {
      path1 = '/index.html';
    }

    // 构建完整路径（对应原项目 Line 24）
    // 原项目：path1 = (rootPath + path1).replace("/+".toRegex(), File.separator)
    path1 = '$rootPath$path1'.replaceAll(RegExp(r'/+'), '/');

    try {
      // 方案 1：尝试从文件系统加载（优先，支持动态更新）
      final fileResponse = await _loadFromFileSystem(path1);
      if (fileResponse != null) {
        return fileResponse;
      }

      // 方案 2：尝试从 Flutter assets 加载（备用）
      final assetResponse = await _loadFromAssets(path1);
      if (assetResponse != null) {
        return assetResponse;
      }

      // 方案 3：资源不存在，返回 404
      return shelf.Response.notFound(
        'Static resource not found: $path1\n'
        '提示：请将 modules/web 项目构建后的文件放入以下任一位置：\n'
        '1. 文件系统：{app_documents_dir}/legado/web/\n'
        '2. Flutter assets：assets/web/（需在 pubspec.yaml 中配置）',
      );
    } catch (e) {
      return shelf.Response.internalServerError(
        body: 'Error loading static resource: $e',
      );
    }
  }

  /// 从文件系统加载资源（推荐方式，支持动态更新）
  Future<shelf.Response?> _loadFromFileSystem(String assetPath) async {
    try {
      // 获取应用文档目录
      final appDocDir = await getApplicationDocumentsDirectory();
      final filePath = path.join(appDocDir.path, assetPath);
      final file = File(filePath);

      // 检查文件是否存在
      if (!await file.exists()) {
        return null;
      }

      // 读取文件内容
      final bytes = await file.readAsBytes();
      final mimeType = _getMimeType(assetPath);

      return shelf.Response.ok(
        bytes,
        headers: {
          'Content-Type': mimeType,
          'Cache-Control': 'public, max-age=3600', // 缓存 1 小时
        },
      );
    } catch (e) {
      // ignore: avoid_print
      print('从文件系统加载资源失败: $assetPath - $e');
      return null;
    }
  }

  /// 从 Flutter assets 加载资源（备用方式）
  Future<shelf.Response?> _loadFromAssets(String assetPath) async {
    try {
      // 尝试从 rootBundle 加载
      final byteData = await rootBundle.load('assets/$assetPath');
      final bytes = byteData.buffer.asUint8List();
      final mimeType = _getMimeType(assetPath);

      return shelf.Response.ok(
        bytes,
        headers: {
          'Content-Type': mimeType,
          'Cache-Control': 'public, max-age=86400', // 缓存 24 小时（assets 不变）
        },
      );
    } catch (e) {
      // ignore: avoid_print
      print('从 Flutter assets 加载资源失败: $assetPath - $e');
      return null;
    }
  }

  /// 获取 MIME 类型（对应原项目 getMimeType Line 33-44）
  ///
  /// Flutter 优化：扩展了原项目的 MIME 类型支持，增加更多常见格式
  String _getMimeType(String reqPath) {
    final suffix = reqPath.substring(reqPath.lastIndexOf('.')).toLowerCase();

    switch (suffix) {
      // HTML
      case '.html':
      case '.htm':
        return 'text/html';

      // JavaScript
      case '.js':
        return 'text/javascript';
      case '.mjs':
        return 'text/javascript';

      // CSS
      case '.css':
        return 'text/css';

      // 图片
      case '.ico':
        return 'image/x-icon';
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.gif':
        return 'image/gif';
      case '.svg':
        return 'image/svg+xml';
      case '.webp':
        return 'image/webp';
      case '.bmp':
        return 'image/bmp';

      // 字体
      case '.woff':
        return 'font/woff';
      case '.woff2':
        return 'font/woff2';
      case '.ttf':
        return 'font/ttf';
      case '.otf':
        return 'font/otf';
      case '.eot':
        return 'application/vnd.ms-fontobject';

      // 数据格式
      case '.json':
        return 'application/json';
      case '.xml':
        return 'application/xml';

      // 媒体
      case '.mp4':
        return 'video/mp4';
      case '.webm':
        return 'video/webm';
      case '.mp3':
        return 'audio/mpeg';
      case '.wav':
        return 'audio/wav';

      // 其他
      case '.txt':
        return 'text/plain';
      case '.pdf':
        return 'application/pdf';

      default:
        return 'text/html';
    }
  }
}
