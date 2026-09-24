/// 远程书籍数据类 - 对应原 Android 项目的 model/remote/RemoteBook.kt
///
/// 用于表示 WebDAV 或其他远程存储中的书籍信息
library;

import 'package:legava/view_models/local_book.dart' show LocalBookUtils;
import '../../libs/webdav/web_dav_file.dart';

/// 远程书籍数据类
class RemoteBook {
  final String filename;
  final String path;
  final int size; // Dart 中没有 Long，使用 int
  final int lastModify; // Dart 中没有 Long，使用 int
  String contentType;
  bool isOnBookShelf;

  RemoteBook({
    required this.filename,
    required this.path,
    required this.size,
    required this.lastModify,
    this.contentType = 'folder',
    this.isOnBookShelf = false,
  });

  /// 是否为目录（对应原项目 Line 17）
  bool get isDir => contentType == 'folder';

  /// 从 WebDAV 文件信息构造（对应原项目 Line 19-29）
  ///
  /// [webDavFile] WebDAV 文件信息（来自 lib/libs/webdav/web_dav_file.dart）
  static Future<RemoteBook> fromWebDavFile(WebDavFile webDavFile) async {
    final displayName = webDavFile.displayName;
    final filePath = webDavFile.path;
    final fileSize = webDavFile.size;
    final fileLastModify = webDavFile.lastModify;
    final isDirectory = webDavFile.isDir;

    final remoteBook = RemoteBook(
      filename: displayName,
      path: filePath,
      size: fileSize,
      lastModify: fileLastModify,
    );

    if (!isDirectory) {
      // 提取文件扩展名作为 contentType
      final parts = displayName.split('.');
      remoteBook.contentType = parts.length > 1 ? parts.last : '';

      // 检查是否已在书架上
      remoteBook.isOnBookShelf = await LocalBookUtils.isOnBookShelf(
        displayName,
      );
    }

    return remoteBook;
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'filename': filename,
      'path': path,
      'size': size,
      'lastModify': lastModify,
      'contentType': contentType,
      'isOnBookShelf': isOnBookShelf,
    };
  }

  /// 从 JSON 构造
  factory RemoteBook.fromJson(Map<String, dynamic> json) {
    return RemoteBook(
      filename: json['filename'] as String,
      path: json['path'] as String,
      size: json['size'] as int,
      lastModify: json['lastModify'] as int,
      contentType: json['contentType'] as String? ?? 'folder',
      isOnBookShelf: json['isOnBookShelf'] as bool? ?? false,
    );
  }

  @override
  String toString() {
    return 'RemoteBook(filename: $filename, path: $path, size: $size, '
        'lastModify: $lastModify, contentType: $contentType, '
        'isOnBookShelf: $isOnBookShelf)';
  }
}
