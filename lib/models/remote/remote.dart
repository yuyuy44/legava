/// 远程书籍管理 - 对应原 Android 项目的 model/remote/
///
/// 负责WebDAV等远程书籍的同步、下载、上传等功能
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/entities/book.dart';
import '../../data/app_database.dart'; // appDb
import 'remote_book.dart' as rb; // 使用别名避免冲突
import 'remote_book_webdav.dart';

/// 远程书籍信息（已弃用，使用 remote_book.dart 中的 RemoteBook）
@Deprecated('Use rb.RemoteBook from remote_book.dart')
class RemoteBook {
  /// 书籍名称
  final String name;

  /// 远程URL
  final String url;

  /// 文件大小
  final int size;

  /// 最后修改时间
  final DateTime lastModified;

  /// 文件类型
  final String fileType;

  const RemoteBook({
    required this.name,
    required this.url,
    required this.size,
    required this.lastModified,
    required this.fileType,
  });
}

/// 远程管理状态
class RemoteState {
  /// WebDAV服务器地址
  final String? serverUrl;

  /// 用户名
  final String? username;

  /// 是否已连接
  final bool isConnected;

  /// 远程书籍列表
  final List<rb.RemoteBook> remoteBooks;

  /// 是否正在加载
  final bool isLoading;

  /// 同步进度
  final double syncProgress;

  /// 是否正在同步
  final bool isSyncing;

  /// 错误信息
  final String? error;

  const RemoteState({
    this.serverUrl,
    this.username,
    this.isConnected = false,
    this.remoteBooks = const [],
    this.isLoading = false,
    this.syncProgress = 0.0,
    this.isSyncing = false,
    this.error,
  });

  RemoteState copyWith({
    String? serverUrl,
    String? username,
    bool? isConnected,
    List<rb.RemoteBook>? remoteBooks,
    bool? isLoading,
    double? syncProgress,
    bool? isSyncing,
    String? error,
  }) {
    return RemoteState(
      serverUrl: serverUrl ?? this.serverUrl,
      username: username ?? this.username,
      isConnected: isConnected ?? this.isConnected,
      remoteBooks: remoteBooks ?? this.remoteBooks,
      isLoading: isLoading ?? this.isLoading,
      syncProgress: syncProgress ?? this.syncProgress,
      isSyncing: isSyncing ?? this.isSyncing,
      error: error,
    );
  }
}

/// 远程管理Notifier
class RemoteNotifier extends StateNotifier<RemoteState> {
  /// WebDAV管理器实例
  RemoteBookWebDav? _webDavManager;

  /// SharedPreferences实例
  static const String _prefServerUrl = 'webdav_server_url';
  static const String _prefUsername = 'webdav_username';
  static const String _prefPassword = 'webdav_password';

  RemoteNotifier() : super(const RemoteState());

  /// 配置WebDAV（对应原项目 Line 26-30）
  Future<void> configureWebDav(
    String serverUrl,
    String username,
    String password,
  ) async {
    state = state.copyWith(serverUrl: serverUrl, username: username);

    // 保存配置到本地存储
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefServerUrl, serverUrl);
    await prefs.setString(_prefUsername, username);
    await prefs.setString(_prefPassword, password);
  }

  /// 连接到WebDAV（对应原项目 RemoteBookWebDav init）
  Future<void> connect() async {
    if (state.serverUrl == null) {
      state = state.copyWith(error: '未配置WebDAV服务器');
      return;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      // 从本地存储获取密码
      final prefs = await SharedPreferences.getInstance();
      final password = prefs.getString(_prefPassword) ?? '';

      if (password.isEmpty) {
        throw Exception('未配置密码');
      }

      // 创建 WebDAV 授权信息
      final authorization = WebDavAuthorization(
        username: state.username ?? '',
        password: password,
      );

      // 创建 WebDAV 管理器（会自动调用 makeAsDir）
      _webDavManager = RemoteBookWebDav(
        rootBookUrl: state.serverUrl!,
        authorization: authorization,
      );

      // 验证连接（通过获取文件列表来验证）
      try {
        await _webDavManager!.getRemoteBookList('/');

        state = state.copyWith(
          isLoading: false,
          isConnected: true,
          error: null,
        );
      } catch (e) {
        state = state.copyWith(
          isLoading: false,
          isConnected: false,
          error: '认证失败: $e',
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isConnected: false,
        error: '连接失败: $e',
      );
    }
  }

  /// 断开连接
  void disconnect() {
    state = state.copyWith(isConnected: false, remoteBooks: []);
  }

  /// 获取远程书籍列表（对应原项目 getRemoteBookList）
  Future<void> getRemoteBookList({String path = '/'}) async {
    if (!state.isConnected || _webDavManager == null) {
      state = state.copyWith(error: '未连接到服务器');
      return;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      // 使用 RemoteBookWebDav 获取书籍列表
      final remoteBooks = await _webDavManager!.getRemoteBookList(path);

      state = state.copyWith(isLoading: false, remoteBooks: remoteBooks);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '获取书籍列表失败: $e');
    }
  }

  /// 下载远程书籍（对应原项目 downloadRemoteBook）
  Future<String?> downloadBook(rb.RemoteBook remoteBook) async {
    if (_webDavManager == null) {
      state = state.copyWith(error: '未连接到服务器');
      return null;
    }

    state = state.copyWith(isSyncing: true, syncProgress: 0.0, error: null);

    try {
      // 使用 RemoteBookWebDav 下载书籍
      final localPath = await _webDavManager!.downloadRemoteBook(remoteBook);

      state = state.copyWith(isSyncing: false, syncProgress: 0.0);

      return localPath;
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        syncProgress: 0.0,
        error: '下载失败: $e',
      );
      return null;
    }
  }

  /// 上传书籍到远程（对应原项目 upload）
  Future<void> uploadBook(Book book) async {
    if (_webDavManager == null) {
      state = state.copyWith(error: '未连接到服务器');
      return;
    }

    state = state.copyWith(isSyncing: true, syncProgress: 0.0, error: null);

    try {
      // 使用 RemoteBookWebDav 上传书籍
      await _webDavManager!.upload(book);

      state = state.copyWith(isSyncing: false, syncProgress: 0.0);
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        syncProgress: 0.0,
        error: '上传失败: $e',
      );
    }
  }

  /// 删除远程书籍（对应原项目 delete）
  Future<void> deleteBook(String remoteUrl) async {
    if (_webDavManager == null) {
      state = state.copyWith(error: '未连接到服务器');
      return;
    }

    try {
      // 使用 RemoteBookWebDav 删除书籍
      await _webDavManager!.delete(remoteUrl);

      // 从列表中移除
      final books = state.remoteBooks
          .where((b) => b.filename != remoteUrl.split('/').last)
          .toList();
      state = state.copyWith(remoteBooks: books);
    } catch (e) {
      state = state.copyWith(error: '删除失败: $e');
    }
  }

  /// 同步所有书籍（对应原项目 AppWebDav.downloadAllBookProgress）
  Future<void> syncAllBooks() async {
    if (!state.isConnected || _webDavManager == null) {
      state = state.copyWith(error: '未连接到服务器');
      return;
    }

    state = state.copyWith(isSyncing: true, syncProgress: 0.0, error: null);

    try {
      // 1. 获取远程书籍列表
      await getRemoteBookList();

      if (state.remoteBooks.isEmpty) {
        state = state.copyWith(
          isSyncing: false,
          syncProgress: 0.0,
          error: '远程书籍列表为空',
        );
        return;
      }

      // 2. 获取本地书籍列表
      final localBooks = await appDb.bookDao.getAll();

      // 3. 对比本地和远程书籍
      // - 识别远程有但本地没有的书籍（需要下载）
      // - 识别本地有但远程没有的书籍（需要上传）
      // - 识别两边都有但修改时间不同的书籍（需要同步）

      final booksToDownload = <rb.RemoteBook>[];
      final booksToUpload = <Book>[];

      // 创建本地书籍文件名集合（用于快速查找）
      final localFileNames = localBooks.map((b) => b.originName).toSet();

      // 找出需要下载的书籍（远程有但本地没有）
      for (final remoteBook in state.remoteBooks) {
        if (!localFileNames.contains(remoteBook.filename)) {
          booksToDownload.add(remoteBook);
        }
      }

      // 找出需要上传的书籍（本地有但远程没有）
      final remoteFileNames = state.remoteBooks.map((b) => b.filename).toSet();
      for (final localBook in localBooks) {
        if (!remoteFileNames.contains(localBook.originName)) {
          booksToUpload.add(localBook);
        }
      }

      // 4. 下载缺失的书籍
      var completedCount = 0;
      final totalCount = booksToDownload.length;

      for (final remoteBook in booksToDownload) {
        try {
          await downloadBook(remoteBook);
          completedCount++;

          // 更新进度
          final progress = totalCount > 0 ? completedCount / totalCount : 1.0;
          state = state.copyWith(syncProgress: progress);
        } catch (e) {
          print('下载书籍 ${remoteBook.filename} 失败: $e');
        }
      }

      // 5. 上传新增的书籍
      var uploadCompletedCount = 0;
      final uploadTotalCount = booksToUpload.length;

      for (final localBook in booksToUpload) {
        try {
          await uploadBook(localBook);
          uploadCompletedCount++;

          // 更新进度（下载 + 上传的总进度）
          final totalOps = totalCount + uploadTotalCount;
          final completedOps = completedCount + uploadCompletedCount;
          final progress = totalOps > 0 ? completedOps / totalOps : 1.0;
          state = state.copyWith(syncProgress: progress);
        } catch (e) {
          print('上传书籍 ${localBook.name} 失败: $e');
        }
      }

      state = state.copyWith(isSyncing: false, syncProgress: 1.0, error: null);

      print('同步完成: 下载 ${booksToDownload.length} 本书籍');
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        syncProgress: 0.0,
        error: '同步失败: $e',
      );
    }
  }

  /// 清除状态
  void clear() {
    state = const RemoteState();
  }
}

/// Remote Provider
final remoteProvider = StateNotifierProvider<RemoteNotifier, RemoteState>((
  ref,
) {
  return RemoteNotifier();
});
