import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:webdav_client_plus/webdav_client_plus.dart';

import 'package:legava_flutter/constants/app_log.dart';
import '../../models/analyze_rule/analyze_url.dart';
import 'authorization.dart';
import 'web_dav_exception.dart';
import 'web_dav_file.dart';

/// WebDAV客户端（基于 webdav_client_plus）
///
/// 对应原项目: lib/webdav/WebDav.kt
///
/// 提供完整的WebDAV协议实现，包括：
/// - PROPFIND（查询文件属性）
/// - MKCOL（创建目录）
/// - PUT（上传文件）
/// - DELETE（删除文件/目录）
/// - GET（下载文件）
///
/// Flutter 优化实现：使用 webdav_client_plus 库
/// - 原生流式上传/下载（writeFile/readStream/readFile），无需临时文件中转
/// - 内置进度回调支持
/// - 完整 RFC 4918 协议支持（Locking/ACL/Sync/Quota）
class WebDav {
  /// WebDAV路径
  final String path;

  /// 授权信息
  final Authorization authorization;

  /// webdav_client_plus 客户端
  late final WebdavClient _client;

  /// URL（处理davs://和dav://协议）
  late final String url;

  /// 主机名
  late final String host;

  /// 默认内容类型
  static const String defaultContentType = 'application/octet-stream';

  /// 默认超时时间（8秒，与原项目一致）
  static const Duration _timeout = Duration(seconds: 8);

  /// 构造函数
  WebDav(this.path, this.authorization) {
    // 处理协议转换
    url = path
        .replaceFirst('davs://', 'https://')
        .replaceFirst('dav://', 'http://');

    // 提取主机名
    final uri = Uri.parse(url);
    host = uri.host;

    // 初始化 webdav_client_plus 客户端
    // basicAuth 为 preemptive（预授权）模式：每条请求在发出前即带上
    // Authorization 头（见 webdav_client_plus src/client/dio.dart req()），
    // 这是流式上传（writeFile）的必要条件，因为流只能读取一次，遇 401 无法重放
    _client = WebdavClient.basicAuth(
      url: url,
      user: authorization.username,
      pwd: authorization.password,
    );
  }

  /// 从路径构造（需要解析serverID）
  ///
  /// 对应原项目: WebDav.kt fromPath() 方法 L47-51
  ///
  /// [path] WebDAV 路径
  ///
  /// 返回: WebDav 实例
  ///
  /// 示例:
  /// ```dart
  /// final webDav = await WebDav.fromPath('webdav://server/path');
  /// ```
  static Future<WebDav> fromPath(String path) async {
    // 解析 URL 获取 serverID（对应原项目 AnalyzeUrl(path).serverID）
    final analyzeUrl = AnalyzeUrl(mUrl: path);
    final serverId = analyzeUrl.serverID;

    if (serverId == null) {
      throw const WebDavException('没有serverID');
    }

    // 获取 Authorization（对应原项目 Authorization(id)）
    final auth = await Authorization.fromConfig(serverId);

    // 创建 WebDav 实例
    return WebDav(path, auth);
  }

  // ==================== 核心WebDAV操作 ====================

  /// 获取文件列表（PROPFIND）
  ///
  /// 返回指定路径下的文件和目录列表
  ///
  /// 对应原项目: WebDav.kt listFiles() 方法
  Future<List<WebDavFile>> listFiles() async {
    try {
      // 使用 webdav_client_plus 列出目录内容（PROPFIND depth=1）
      // readDir 内部已通过 parseFiles(skipSelf: true) 跳过集合自身
      final resources = await _client.readDir(_getPathFromUrl()).timeout(_timeout);

      // 转换为 WebDavFile 对象
      final webDavFiles = <WebDavFile>[];
      for (final resource in resources) {
        // 额外兜底跳过当前目录自身（PROPFIND depth=1 可能包含集合自身）
        if (resource.path == _getPathFromUrl() ||
            resource.path == '${_getPathFromUrl()}/') {
          continue;
        }

        final webDavFile = _convertToWebDavFile(resource);
        if (webDavFile != null) {
          webDavFiles.add(webDavFile);
        }
      }

      return webDavFiles;
    } catch (e) {
      throw WebDavException('获取文件列表失败: $e');
    }
  }

  /// 检查文件/目录是否存在
  ///
  /// 使用 HEAD 方法检查资源是否存在
  ///
  /// 对应原项目: WebDav.kt exists() 方法
  Future<bool> exists() async {
    try {
      return await _client.exists(_getPathFromUrl()).timeout(_timeout);
    } catch (e) {
      return false;
    }
  }

  /// 检查用户名密码是否有效
  ///
  /// 对应原项目: WebDav.kt check() 方法
  Future<bool> check() async {
    try {
      // 尝试读取根目录，如果成功则认证有效
      await _client.readDir('/').timeout(_timeout);
      return true;
    } catch (e) {
      // 如果是 401 错误，说明认证失败
      // webdav_client_plus 抛出 WebdavException，其 toString() 形如
      // "WebdavException: ... (Status: 401 ...)"，含状态码
      if (e.toString().contains('401')) {
        return false;
      }
      // 其他错误不视为认证失败
      return true;
    }
  }

  /// 获取当前URL文件信息
  ///
  /// 对应原项目: WebDav.kt getWebDavFile() 方法
  Future<WebDavFile?> getWebDavFile() async {
    try {
      // 使用 PROPFIND depth=0 获取资源自身属性
      final resource = await _client.readProps(_getPathFromUrl()).timeout(_timeout);
      if (resource == null) return null;

      return _convertToWebDavFile(resource);
    } catch (e) {
      return null;
    }
  }

  /// 根据自己的URL，在远程处创建对应的文件夹
  ///
  /// 对应原项目: WebDav.kt makeAsDir() 方法
  Future<bool> makeAsDir() async {
    try {
      // 如果已存在，直接返回成功
      if (await exists()) {
        return true;
      }

      // 创建目录（webdav_client_plus 使用 mkdir）
      var dirPath = _getPathFromUrl();
      // mkdir 要求目录路径以 / 结尾
      if (!dirPath.endsWith('/')) {
        dirPath = '$dirPath/';
      }
      await _client.mkdir(dirPath).timeout(_timeout);
      return true;
    } catch (e) {
      // 创建失败
      AppLog().put('创建目录失败', error: e);
      return false;
    }
  }

  /// 上传文件（PUT）
  ///
  /// [data] 文件数据
  /// [contentType] 内容类型（可选）
  ///
  /// 对应原项目: WebDav.kt upload(byteArray) 方法
  Future<void> uploadFile(List<int> data, {String? contentType}) async {
    try {
      // webdav_client_plus 原生支持字节上传（write），无需临时文件中转
      final bytes = data is Uint8List ? data : Uint8List.fromList(data);
      if (contentType != null && contentType.isNotEmpty) {
        await _client
            .write(_getPathFromUrl(), bytes,
                headers: {'Content-Type': contentType})
            .timeout(_timeout);
      } else {
        await _client.write(_getPathFromUrl(), bytes).timeout(_timeout);
      }
    } catch (e) {
      throw WebDavException('上传失败: $e');
    }
  }

  /// 上传本地文件
  ///
  /// [localPath] 本地文件的完整路径
  /// [contentType] 内容类型（可选）
  ///
  /// 对应原项目: WebDav.kt upload(localPath) 方法
  Future<void> uploadLocalFile(String localPath, {String? contentType}) async {
    try {
      final file = File(localPath);
      if (!await file.exists()) {
        throw const WebDavException('文件不存在');
      }

      // 使用流式上传（writeFile），适合大文件且内存友好
      // writeFile 参数顺序为 (localPath, remotePath)，会自动创建父目录
      // 未指定 Content-Type 时，库内部默认 application/octet-stream
      await _client
          .writeFile(
            localPath,
            _getPathFromUrl(),
            headers: (contentType != null && contentType.isNotEmpty)
                ? {'Content-Type': contentType}
                : null,
          )
          .timeout(_timeout);
    } catch (e) {
      throw WebDavException('上传失败: $e');
    }
  }

  /// 下载文件（GET）
  ///
  /// 返回文件的字节数据
  ///
  /// 对应原项目: WebDav.kt download() 方法
  Future<List<int>> download() async {
    try {
      // webdav_client_plus 原生支持字节下载（read），无需临时文件中转
      return await _client.read(_getPathFromUrl()).timeout(_timeout);
    } catch (e) {
      throw WebDavException('下载失败: $e');
    }
  }

  /// 下载到本地文件
  ///
  /// [savedPath] 本地的完整路径，包括最后的文件名
  /// [replaceExisting] 是否替换本地的同名文件
  ///
  /// 对应原项目: WebDav.kt downloadTo() 方法
  Future<void> downloadTo(
    String savedPath, {
    bool replaceExisting = false,
  }) async {
    final file = File(savedPath);
    if (await file.exists() && !replaceExisting) {
      return; // 文件已存在且不替换
    }

    try {
      // 使用 readFile 直接下载到磁盘（带进度回调支持）
      await _client
          .readFile(_getPathFromUrl(), savedPath)
          .timeout(_timeout);
    } catch (e) {
      throw WebDavException('下载失败: $e');
    }
  }

  /// 下载文件，返回字节流
  ///
  /// 对应原项目: WebDav.kt downloadInputStream() 方法
  ///
  /// webdav_client_plus 原生支持流式下载（readStream），无需临时文件中转
  Future<Stream<List<int>>> downloadInputStream() async {
    try {
      // readStream 返回 dio Response<ResponseBody>，取其 data.stream 即字节流
      final response = await _client.readStream(_getPathFromUrl());
      return response.data!.stream;
    } catch (e) {
      throw WebDavException('WebDav下载出错\n$e');
    }
  }

  /// 删除文件/目录（DELETE）
  ///
  /// 删除服务器上的资源
  ///
  /// 对应原项目: WebDav.kt delete() 方法
  Future<bool> delete() async {
    try {
      var path = _getPathFromUrl();

      // 如果是目录，确保路径以 / 结尾（WebDAV 规范要求）
      final fileInfo = await getWebDavFile();
      if (fileInfo?.isDir == true && !path.endsWith('/')) {
        path = '$path/';
      }

      await _client.remove(path).timeout(_timeout);
      return true;
    } catch (e) {
      // 删除失败
      AppLog().put('删除失败', error: e);
      return false;
    }
  }

  // ==================== 内部方法 ====================

  /// 从 URL 中提取路径
  String _getPathFromUrl() {
    final uri = Uri.parse(url);
    var path = uri.path;

    // 确保路径以 / 开头
    if (!path.startsWith('/')) {
      path = '/$path';
    }

    // 空路径返回根目录
    if (path.isEmpty) {
      return '/';
    }

    return path;
  }

  /// 将 webdav_client_plus 的 WebdavFile 转换为我们的 WebDavFile
  WebDavFile? _convertToWebDavFile(WebdavFile resource) {
    try {
      // WebdavFile 关键字段：
      // - name: 资源名（路径最后一段）
      // - size: 文件大小（字节，int?）
      // - isDir: 是否为目录（基于 resourcetype 集合判断）
      // - modified: 修改时间（DateTime?）
      // 注意：webdav_client_plus 的 WebdavFile 无 displayName 字段，直接用 name
      final displayName = resource.name;
      final fileSize = resource.size ?? 0;
      final isDirectory = resource.isDir;

      // 修改时间转换为毫秒时间戳
      int lastModify = 0;
      if (resource.modified != null) {
        lastModify = resource.modified!.millisecondsSinceEpoch;
      }

      // 构建完整 URL
      final fullUrl = url.endsWith('/')
          ? '$url$displayName'
          : '$url/$displayName';

      // 确定内容类型和资源类型
      final contentType = isDirectory ? 'httpd/unix-directory' : '';
      final resourceType = isDirectory ? '<D:collection/>' : '';

      return WebDavFile(
        urlStr: fullUrl,
        authorization: authorization,
        displayName: displayName,
        urlName: displayName,
        size: fileSize,
        contentType: contentType,
        resourceType: resourceType,
        lastModify: lastModify,
      );
    } catch (e) {
      // 转换失败
      return null;
    }
  }
}
