/// WebDAV 远程书籍管理器 - 对应原 Android 项目的 model/remote/RemoteBookWebDav.kt
///
/// 使用 WebDAV 协议管理远程书籍
library;

import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:webdav_client_plus/webdav_client_plus.dart';
import '../../data/entities/book.dart';
import '../../data/app_database.dart'; // appDb
import 'package:legava/view_models/local_book.dart';
import '../../utils/network_utils.dart';
import '../../helpers/config/app_config.dart'; // 添加 AppConfig
import '../../constants/prefer_key.dart'; // 添加 PreferKey
import 'remote_book.dart';
import 'remote_book_manager.dart';

/// WebDAV 授权信息
class WebDavAuthorization {
  final String username;
  final String password;

  WebDavAuthorization({required this.username, required this.password});
}

/// WebDAV 远程书籍管理器
class RemoteBookWebDav implements RemoteBookManager {
  final String rootBookUrl;
  final WebDavAuthorization authorization;
  final int? serverID;
  late WebdavClient _client;

  /// 默认超时时间（8秒，与原项目一致）
  static const Duration _timeout = Duration(seconds: 8);

  RemoteBookWebDav({
    required this.rootBookUrl,
    required this.authorization,
    this.serverID,
  }) {
    _initClient();
  }

  /// 初始化 WebDAV 客户端（对应原项目 Line 26-30）
  void _initClient() {
    // 使用 basicAuth 创建客户端
    // basicAuth 为 preemptive（预授权）模式：每条请求在发出前即带上
    // Authorization 头，是流式上传（writeFile）的必要条件，因为流只能读一次，
    // 遇 401 无法重放（见 webdav_client_plus src/client/dio.dart req()）
    _client = WebdavClient.basicAuth(
      url: rootBookUrl,
      user: authorization.username,
      pwd: authorization.password,
    );

    // webdav_client_plus 基于 dio，默认支持 HTTP 连接复用（keep-alive 连接池），
    // 无需显式设置 'Connection': 'keep-alive' 头
    // 超时通过 Future.timeout 在每次调用处统一控制（与原项目 8 秒超时一致）
  }

  @override
  Future<List<RemoteBook>> getRemoteBookList(String filePath) async {
    // 检查网络可用性（对应原项目 Line 35）
    if (!await NetworkUtils.isAvailable()) {
      throw Exception('网络不可用');
    }

    final remoteBooks = <RemoteBook>[];

    try {
      // 读取文件列表（对应原项目 Line 38）
      // webdav_client_plus 使用 readDir 进行 PROPFIND depth=1
      // readDir 内部已通过 parseFiles(skipSelf: true) 跳过集合自身
      final resources = await _client.readDir(filePath).timeout(_timeout);

      // 转化远程文件信息到本地对象（对应原项目 Line 40-48）
      for (final resource in resources) {
        // 兜底跳过集合自身（PROPFIND depth=1 可能包含目录本身）
        if (resource.path == filePath || resource.path == '$filePath/') {
          continue;
        }

        final fileName = resource.name; // WebdavFile 无 displayName，用 name
        final isDir = resource.isDir; // 布尔值

        // 扩展名符合阅读的格式则认为是书籍
        if (isDir || _isBookFile(fileName)) {
          final remoteBook = RemoteBook(
            filename: fileName,
            path: '$filePath/$fileName',
            size: resource.size ?? 0,
            lastModify:
                resource.modified?.millisecondsSinceEpoch ?? 0,
            contentType: isDir
                ? 'folder'
                : path.extension(fileName).substring(1),
          );

          // 检查是否已在书架上
          if (!isDir) {
            remoteBook.isOnBookShelf = await LocalBookUtils.isOnBookShelf(
              fileName,
            );
          }

          remoteBooks.add(remoteBook);
        }
      }

      return remoteBooks;
    } catch (e) {
      rethrow;
    }
  }

  /// 检查是否为书籍文件（对应原项目 bookFileRegex 和 archiveFileRegex）
  bool _isBookFile(String fileName) {
    final ext = path.extension(fileName).toLowerCase();
    // 书籍格式
    const bookExts = [
      '.txt',
      '.epub',
      '.pdf',
      '.mobi',
      '.umd',
      '.azw',
      '.azw3',
    ];
    // 压缩格式
    const archiveExts = ['.zip', '.rar', '.7z', '.tar', '.gz'];

    return bookExts.contains(ext) || archiveExts.contains(ext);
  }

  @override
  Future<RemoteBook?> getRemoteBook(String filePath) async {
    // 检查网络可用性（对应原项目 Line 53）
    if (!await NetworkUtils.isAvailable()) {
      throw Exception('网络不可用');
    }

    try {
      // 获取文件信息（对应原项目 Line 54-56）
      // 先检查文件是否存在
      final exists = await _client.exists(filePath).timeout(_timeout);
      if (!exists) {
        return null;
      }

      // 读取文件属性（使用 PROPFIND depth=0 获取资源自身属性）
      final props = await _client.readProps(filePath).timeout(_timeout);
      if (props == null) {
        return null;
      }

      final fileName = path.basename(filePath);
      final isDir = props.isDir;

      final remoteBook = RemoteBook(
        filename: fileName,
        path: filePath,
        size: props.size ?? 0,
        lastModify: props.modified?.millisecondsSinceEpoch ?? 0,
        contentType: isDir ? 'folder' : path.extension(fileName).substring(1),
      );

      // 检查是否已在书架上
      if (!isDir) {
        remoteBook.isOnBookShelf = await LocalBookUtils.isOnBookShelf(fileName);
      }

      return remoteBook;
    } catch (e) {
      return null;
    }
  }

  @override
  Future<String> downloadRemoteBook(RemoteBook remoteBook) async {
    // 检查默认书籍保存位置（对应原项目 Line 60-61）
    final savePath = AppConfig.instance.prefs.getString(
      PreferKey.defaultBookTreeUri,
    );
    if (savePath == null || savePath.isEmpty) {
      throw Exception('没有设置书籍保存位置!');
    }

    // 检查网络可用性（对应原项目 Line 62）
    if (!await NetworkUtils.isAvailable()) {
      throw Exception('网络不可用');
    }

    try {
      // 下载文件到本地（对应原项目 Line 63-66）
      final saveDir = await _getSaveDir();
      final saveFilePath = path.join(saveDir, remoteBook.filename);

      // 使用 readFile 直接下载到磁盘（流式，内存友好）
      // 参数顺序为 (remotePath, localPath)
      await _client
          .readFile(remoteBook.path, saveFilePath)
          .timeout(_timeout);

      return saveFilePath;
    } catch (e) {
      rethrow;
    }
  }

  /// 获取书籍保存目录
  Future<String> _getSaveDir() async {
    // 从配置中获取保存路径（对应原项目 AppConfig.defaultBookTreeUri）
    final configuredPath = AppConfig.instance.prefs.getString(
      PreferKey.defaultBookTreeUri,
    );

    if (configuredPath != null && configuredPath.isNotEmpty) {
      // 使用配置的目录
      final saveDir = Directory(configuredPath);
      if (!await saveDir.exists()) {
        await saveDir.create(recursive: true);
      }
      return saveDir.path;
    }

    // 降级方案：使用应用文档目录
    final appDir = await getApplicationDocumentsDirectory();
    final saveDir = Directory('${appDir.path}/legado_books');
    if (!await saveDir.exists()) {
      await saveDir.create(recursive: true);
    }
    return saveDir.path;
  }

  @override
  Future<void> upload(Book book) async {
    // 检查网络可用性（对应原项目 Line 70）
    if (!await NetworkUtils.isAvailable()) {
      throw Exception('网络不可用');
    }

    try {
      // 上传文件（对应原项目 Line 71-82）
      final putUrl = '$rootBookUrl${book.originName}';

      // 使用 writeFile 流式上传本地文件到远程（内存友好，支持大文件）
      // 参数顺序为 (localPath, remotePath)，会自动创建父目录
      await _client
          .writeFile(book.bookUrl, putUrl)
          .timeout(_timeout);

      // 更新书籍 origin 字段（对应原项目 Line 79-82）
      // 格式：webdav://putUrl?serverID=xxx
      final webDavOrigin = 'webdav://$putUrl?serverID=${serverID ?? ''}';
      book.origin = webDavOrigin;

      // 更新数据库
      await appDb.bookDao.updateBook(book: book);
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<void> delete(String remoteBookUrl) async {
    // 检查网络可用性（对应原项目 Line 86）
    if (!await NetworkUtils.isAvailable()) {
      throw Exception('网络不可用');
    }

    try {
      // 删除文件（对应原项目 Line 87）
      // 如果是文件夹，需要在路径末尾添加 '/'
      final deleteUrl = remoteBookUrl.endsWith('/')
          ? remoteBookUrl
          : '$remoteBookUrl/';
      await _client.remove(deleteUrl).timeout(_timeout);
    } catch (e) {
      rethrow;
    }
  }
}
