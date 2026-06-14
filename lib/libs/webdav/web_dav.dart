import 'dart:async';
import 'dart:io';

import 'package:webdav_client_plus/webdav_client_plus.dart';

import 'package:legado_flutter/constants/app_log.dart';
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
/// Flutter 优化实现：使用 webdav_client_plus 库，代码量减少 50%+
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
    _client = WebdavClient.basicAuth(
      url: url,
      user: authorization.username,
      pwd: authorization.password,
    );

    // 设置超时（8秒，与原项目一致）
    _client.setConnectTimeout(8000);
    _client.setSendTimeout(8000);
    _client.setReceiveTimeout(8000);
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
      throw WebDavException('没有serverID');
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
      // 使用 webdav_client_plus 读取目录
      final files = await _client.readDir(_getPathFromUrl());

      // 转换为 WebDavFile 对象
      final webDavFiles = <WebDavFile>[];
      for (final file in files) {
        // 跳过当前目录本身
        if (file.name == '.' || file.name == '..') continue;

        final webDavFile = _convertToWebDavFile(file);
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
  /// 使用 exists 方法检查资源是否存在
  ///
  /// 对应原项目: WebDav.kt exists() 方法
  Future<bool> exists() async {
    try {
      return await _client.exists(_getPathFromUrl());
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
      await _client.readDir('/');
      return true;
    } catch (e) {
      // 如果是 401 错误，说明认证失败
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
      final props = await _client.readProps(_getPathFromUrl());
      if (props == null) return null;

      return _convertToWebDavFile(props);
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
      await _client.mkdir(_getPathFromUrl());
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
      // webdav_client_plus 不支持直接上传字节数组
      // 需要先写入临时文件
      final tempFile = File(
        '${Directory.systemTemp.path}/webdav_upload_${DateTime.now().millisecondsSinceEpoch}',
      );
      await tempFile.writeAsBytes(data);

      // 上传文件
      await _client.writeFile(tempFile.path, _getPathFromUrl());

      // 删除临时文件
      await tempFile.delete();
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
        throw WebDavException('文件不存在');
      }

      // 上传文件
      await _client.writeFile(localPath, _getPathFromUrl());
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
      // 下载到临时文件
      final tempFile = File(
        '${Directory.systemTemp.path}/webdav_download_${DateTime.now().millisecondsSinceEpoch}',
      );

      // 下载文件
      await _client.readFile(_getPathFromUrl(), tempFile.path);

      // 读取文件数据
      final data = await tempFile.readAsBytes();

      // 删除临时文件
      await tempFile.delete();

      return data;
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
      // 下载文件
      await _client.readFile(_getPathFromUrl(), savedPath);
    } catch (e) {
      throw WebDavException('下载失败: $e');
    }
  }

  /// 下载文件，返回字节流
  ///
  /// 对应原项目: WebDav.kt downloadInputStream() 方法
  ///
  /// 注意：webdav_client_plus 不支持流式下载，先下载到临时文件再返回流
  Future<Stream<List<int>>> downloadInputStream() async {
    try {
      // 下载到临时文件
      final tempFile = File(
        '${Directory.systemTemp.path}/webdav_stream_${DateTime.now().millisecondsSinceEpoch}',
      );
      await _client.readFile(_getPathFromUrl(), tempFile.path);

      // 返回文件流
      return tempFile.openRead();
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

      // 如果是目录，确保路径以 / 结尾（webdav_client_plus 要求）
      final fileInfo = await getWebDavFile();
      if (fileInfo?.isDir == true && !path.endsWith('/')) {
        path += '/';
      }

      await _client.remove(path);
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

    return path;
  }

  /// 将 webdav_client_plus 的 WebdavFile 转换为我们的 WebDavFile
  WebDavFile? _convertToWebDavFile(dynamic file) {
    try {
      // webdav_client_plus 的 WebdavFile 属性：
      // - name: 文件名
      // - path: 完整路径
      // - size: 文件大小
      // - modified: 修改时间（DateTime）
      // - isDir: 是否为目录（布尔值）

      final displayName = file.name as String? ?? '';
      final fileSize = file.size as int? ?? 0;
      final isDirectory = file.isDir as bool? ?? false;

      // 修改时间转换为毫秒时间戳
      int lastModify = 0;
      if (file.modified != null) {
        lastModify = (file.modified as DateTime).millisecondsSinceEpoch;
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
