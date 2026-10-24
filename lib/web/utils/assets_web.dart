/// 静态资源服务 - 对应原项目 web/utils/AssetsWeb.kt
///
/// 上游逻辑（`AssetsWeb.kt`）：
/// ```kotlin
/// class AssetsWeb(rootPath: String) {
///   private val assetManager: AssetManager = appCtx.assets
///   fun getResponse(path: String): NanoHTTPD.Response {
///     val path1 = (rootPath + path).replace("/+".toRegex(), File.separator)
///     val inputStream = assetManager.open(path1)     // ← 只读 assets
///     return NanoHTTPD.newChunkedResponse(OK, getMimeType(path1), inputStream)
///   }
/// }
/// ```
///
/// 即：**只从打包进 App 的 assets 读取**，不做任何文件系统查找。
/// 本端曾在此基础上加过「优先读应用文档目录」的方案，上游没有该逻辑，
/// 且会带来两个问题：
/// 1. 文档目录里的旧副本会盖过 assets 里的新版本（比如修好了 WiFi 传书页，
///    浏览器拿到的还是旧文件）；
/// 2. 桌面端热更新 Web 界面这条路本项目从未使用，属于死路。
/// 故按上游收回为「仅 assets」。
library;

import 'package:flutter/services.dart' show rootBundle; // Flutter assets
import 'package:shelf/shelf.dart' as shelf;

import '../../utils/app_i18n.dart';

/// AssetsWeb 静态资源服务（对应原项目 AssetsWeb）
class AssetsWeb {
  final String rootPath;

  AssetsWeb([this.rootPath = 'web']);

  /// 获取静态资源响应（对应原项目 getResponse Line 21-30）
  Future<shelf.Response> getResponse(String reqPath) async {
    var path1 = reqPath;

    // 构建完整路径（对应原项目 Line 24）
    // 原项目：path1 = (rootPath + path1).replace("/+".toRegex(), File.separator)
    path1 = '$rootPath$path1'.replaceAll(RegExp(r'/+'), '/');

    try {
      // 仅从 Flutter assets 读取（对应原项目 assetManager.open(path1)）
      final bytes = await _loadFromAssets(path1);
      if (bytes == null) {
        return shelf.Response.notFound(
          'Static resource not found: $path1\n${AppI18n.t('web_resource_not_found_hint')}',
        );
      }

      return shelf.Response.ok(
        bytes,
        headers: {
          'Content-Type': _getMimeType(path1),
          // 上游不带头缓存；这里显式禁缓存，避免浏览器拿旧页面
          // （修 Web UI / 传书页后不需要用户手动清缓存）。
          'Cache-Control': 'no-cache, no-store, must-revalidate',
        },
      );
    } catch (e) {
      return shelf.Response.internalServerError(
        body: 'Error loading static resource: $e',
      );
    }
  }

  /// 从 Flutter assets 读取（对应原项目 assetManager.open）
  ///
  /// assets 根下的实际路径是 `assets/<rootPath>/...`
  /// （pubspec.yaml 声明了 `assets/web/` 整目录）。
  Future<List<int>?> _loadFromAssets(String assetPath) async {
    try {
      final byteData = await rootBundle.load('assets/$assetPath');
      return byteData.buffer.asUint8List();
    } catch (e) {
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
      case '.txt':
      case '.md':
        return 'text/plain';

      default:
        // 对应原项目：未知后缀一律按 text/html
        return 'text/html';
    }
  }
}
