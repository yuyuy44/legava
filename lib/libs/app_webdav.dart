import 'dart:convert'; // jsonEncode, jsonDecode
import 'package:flutter/widgets.dart'; // Text widget
import 'package:toastification/toastification.dart'; // Toast 提示
import '../data/entities/book.dart';
import '../data/entities/book_progress.dart';
import '../data/app_database.dart'; // appDb
import '../helpers/config/app_config.dart'; // AppConfig
import '../constants/prefer_key.dart'; // PreferKey
import '../utils/network_utils.dart'; // NetworkUtils
import '../constants/app_log.dart'; // AppLog
import 'webdav/web_dav.dart'; // WebDav
import 'webdav/authorization.dart'; // Authorization

/// WebDAV 同步服务（对应原项目 AppWebDav）
///
/// **重要说明**：此功能使用 webdav_client_plus 库实现。
class AppWebDav {
  AppWebDav._();

  /// 默认 WebDAV URL（坚果云）
  static const String _defaultWebDavUrl = 'https://dav.jianguoyun.com/dav/';

  /// 授权信息（对应原项目 Line 46-47）
  static Authorization? _authorization;

  /// 是否启用 WebDAV 同步（对应原项目 Line 51: isOk）
  static bool get isEnabled => _authorization != null;

  /// 获取根 WebDAV URL（对应原项目 Line 61-72）
  static String get _rootWebDavUrl {
    final configUrl = AppConfig.instance.prefs
        .getString(PreferKey.webDavUrl)
        ?.trim();
    var url = (configUrl == null || configUrl.isEmpty)
        ? _defaultWebDavUrl
        : configUrl;
    if (!url.endsWith('/')) {
      url = '$url/';
    }

    // 添加子目录（如果配置了）
    final webDavDir = AppConfig.instance.prefs
        .getString(PreferKey.webDavDir)
        ?.trim();
    if (webDavDir != null && webDavDir.isNotEmpty) {
      url = '$url$webDavDir/';
    }

    return url;
  }

  /// 书籍进度 URL（对应原项目 Line 42）
  static String get _bookProgressUrl => '${_rootWebDavUrl}bookProgress/';

  /// 初始化 WebDAV 配置（对应原项目 Line 74-92: upConfig）
  static Future<void> upConfig() async {
    try {
      _authorization = null;

      final account = AppConfig.instance.prefs.getString(
        PreferKey.webDavAccount,
      );
      final password = AppConfig.instance.prefs.getString(
        PreferKey.webDavPassword,
      );

      if (account != null &&
          account.isNotEmpty &&
          password != null &&
          password.isNotEmpty) {
        final authorization = Authorization(
          username: account,
          password: password,
        );

        // 检查授权（对应原项目 Line 82）
        await _checkAuthorization(authorization);

        // 创建必要的目录（对应原项目 Line 83-86）
        final rootWebDav = WebDav(_rootWebDavUrl, authorization);
        await rootWebDav.makeAsDir();

        final bookProgressWebDav = WebDav(_bookProgressUrl, authorization);
        await bookProgressWebDav.makeAsDir();

        _authorization = authorization;
        AppLog().put('WebDAV 配置已更新');
      }
    } catch (e) {
      AppLog().put('WebDAV 配置更新失败', error: e);
      rethrow;
    }
  }

  /// 检查授权（对应原项目 Line 94-101: checkAuthorization）
  static Future<void> _checkAuthorization(Authorization authorization) async {
    final webDav = WebDav(_rootWebDavUrl, authorization);
    final isValid = await webDav.check();

    if (!isValid) {
      // 清除密码
      AppConfig.instance.prefs.remove(PreferKey.webDavPassword);
      throw Exception('WebDAV 应用授权错误');
    }
  }

  /// 上传书籍进度（对应原项目 Line 242-261: uploadBookProgress(Book)）
  ///
  /// **参数**：
  /// - `book`: 书籍实体
  /// - `toast`: 是否显示提示（Flutter 中暂不实现）
  /// - `onSuccess`: 成功回调
  ///
  /// **返回**：无
  static Future<void> uploadBookProgress(
    Book book, {
    bool toast = false,
    VoidCallback? onSuccess,
  }) async {
    final authorization = _authorization;
    if (authorization == null) {
      return; // WebDAV 未配置，直接返回
    }

    // 检查是否启用同步（对应原项目 Line 248）
    if (!AppConfig.instance.syncBookProgress) {
      return;
    }

    // 检查网络可用性（对应原项目 Line 249）
    if (!await NetworkUtils.isAvailable()) {
      return;
    }

    try {
      // 创建 BookProgress 对象（对应原项目 Line 251）
      final bookProgress = BookProgress.fromBook(book);

      // 序列化为 JSON（对应原项目 Line 252）
      final json = jsonEncode(bookProgress.toJson());

      // 构建 URL（对应原项目 Line 253）
      final url = _getProgressUrl(book.name, book.author);

      // 上传到 WebDAV（对应原项目 Line 254）
      final webDav = WebDav(url, authorization);
      await webDav.uploadFile(
        utf8.encode(json),
        contentType: 'application/json',
      );

      // 更新同步时间（对应原项目 Line 255）
      book.syncTime = DateTime.now().millisecondsSinceEpoch;

      // 调用成功回调（对应原项目 Line 256）
      onSuccess?.call();

      AppLog().put('上传进度成功: ${book.name}');
    } catch (e) {
      AppLog().put('上传进度失败: ${book.name}', error: e, toast: toast);
      if (toast) {
        // 显示 Toast 提示
        toastification.show(
          title: const Text('上传进度失败'),
          description: Text(e.toString()),
          type: ToastificationType.error,
          style: ToastificationStyle.fillColored,
          autoCloseDuration: const Duration(seconds: 3),
        );
      }
    }
  }

  /// 上传阅读进度（对应原项目 Line 263-276: uploadBookProgress(BookProgress)）
  ///
  /// **参数**：
  /// - `bookProgress`: 阅读进度实体
  /// - `onSuccess`: 成功回调
  ///
  /// **返回**：无
  static Future<void> uploadBookProgressWithCallback(
    BookProgress bookProgress, {
    VoidCallback? onSuccess,
  }) async {
    final authorization = _authorization;
    if (authorization == null) {
      return; // WebDAV 未配置，直接返回
    }

    // 检查是否启用同步（对应原项目 Line 266）
    if (!AppConfig.instance.syncBookProgress) {
      return;
    }

    // 检查网络可用性（对应原项目 Line 267）
    if (!await NetworkUtils.isAvailable()) {
      return;
    }

    try {
      // 序列化为 JSON（对应原项目 Line 268）
      final json = jsonEncode(bookProgress.toJson());

      // 构建 URL（对应原项目 Line 269）
      final url = _getProgressUrl(bookProgress.name, bookProgress.author);

      // 上传到 WebDAV（对应原项目 Line 270）
      final webDav = WebDav(url, authorization);
      await webDav.uploadFile(
        utf8.encode(json),
        contentType: 'application/json',
      );

      // 调用成功回调（对应原项目 Line 271）
      onSuccess?.call();

      AppLog().put('上传进度成功: ${bookProgress.name}');
    } catch (e) {
      AppLog().put('上传进度失败: ${bookProgress.name}', error: e);
    }
  }

  /// 下载书籍进度（对应原项目 Line 289-304: getBookProgress）
  ///
  /// **参数**：
  /// - `book`: 书籍实体
  ///
  /// **返回**：书籍进度，如果不存在则返回 null
  static Future<BookProgress?> downloadBookProgress(Book book) async {
    final authorization = _authorization;
    if (authorization == null) {
      return null; // WebDAV 未配置
    }

    try {
      // 构建 URL
      final url = _getProgressUrl(book.name, book.author);

      // 下载文件
      final webDav = WebDav(url, authorization);
      final bytes = await webDav.download();

      // 解析 JSON
      final json = utf8.decode(bytes);
      final data = jsonDecode(json) as Map<String, dynamic>;
      final bookProgress = BookProgress.fromJson(data);

      return bookProgress;
    } catch (e) {
      AppLog().put('下载进度失败: ${book.name}', error: e);
      return null;
    }
  }

  /// 下载所有书籍进度（对应原项目 Line 306-336: downloadAllBookProgress）
  ///
  /// **返回**：无
  static Future<void> downloadAllBookProgress() async {
    final authorization = _authorization;
    if (authorization == null) {
      return; // WebDAV 未配置
    }

    // 检查网络可用性（对应原项目 Line 308）
    if (!await NetworkUtils.isAvailable()) {
      return;
    }

    try {
      // 获取云端所有进度文件（对应原项目 Line 309-313）
      final webDav = WebDav(_bookProgressUrl, authorization);
      final files = await webDav.listFiles();

      final map = <String, dynamic>{};
      for (final file in files) {
        map[file.displayName] = file;
      }

      // 遍历本地所有书籍（对应原项目 Line 314）
      final books = await appDb.bookDao.getAll();
      for (final book in books) {
        final progressFileName = _getProgressFileName(book.name, book.author);
        final webDavFile = map[progressFileName];
        if (webDavFile == null) continue;

        // 检查同步时间（对应原项目 Line 318-321）
        if (webDavFile.lastModify <= book.syncTime) {
          continue; // 本地同步时间大于上传时间，不用同步
        }

        // 获取云端进度（对应原项目 Line 322）
        final bookProgress = await downloadBookProgress(book);
        if (bookProgress == null) continue;

        // 比较进度（对应原项目 Line 323-326）
        if (bookProgress.durChapterIndex > book.durChapterIndex ||
            (bookProgress.durChapterIndex == book.durChapterIndex &&
                bookProgress.durChapterPos > book.durChapterPos)) {
          // 更新本地进度（对应原项目 Line 327-332）
          book.durChapterIndex = bookProgress.durChapterIndex;
          book.durChapterPos = bookProgress.durChapterPos;
          book.durChapterTitle = bookProgress.durChapterTitle;
          book.durChapterTime = bookProgress.durChapterTime;
          book.syncTime = DateTime.now().millisecondsSinceEpoch;
          appDb.bookDao.updateBook(book: book);
        }
      }
    } catch (e) {
      AppLog().put('下载所有进度失败', error: e);
    }
  }

  /// 同步所有书籍（框架）
  ///
  /// **返回**：同步结果（成功/失败）
  static Future<bool> syncBooks() async {
    if (!isEnabled) {
      return false; // WebDAV 未启用，返回失败
    }

    try {
      // 1. 下载所有云端进度
      await downloadAllBookProgress();

      // 2. 上传所有本地进度
      final books = await appDb.bookDao.getAll();
      for (final book in books) {
        await uploadBookProgress(book);
      }
      return true;
    } catch (e) {
      AppLog().put('同步书籍失败', error: e);
      return false;
    }
  }

  /// 获取进度 URL（对应原项目 Line 278-280: getProgressUrl）
  static String _getProgressUrl(String name, String author) {
    return '$_bookProgressUrl${_getProgressFileName(name, author)}';
  }

  /// 获取进度文件名（对应原项目 Line 282-284: getProgressFileName）
  static String _getProgressFileName(String name, String author) {
    // 替换保留字符并规范化文件名
    final fileName = '${name}_$author'.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    return '$fileName.json';
  }
}

/// 回调函数类型定义
typedef VoidCallback = void Function();
