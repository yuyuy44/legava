/// WebDAV文件模型
///
/// 对应原项目: lib/webdav/WebDavFile.kt
///
/// 表示WebDAV服务器上的文件或目录
library;

import 'authorization.dart';
import 'web_dav.dart';

class WebDavFile extends WebDav {
  /// 显示名称
  final String displayName;

  /// URL名称
  final String urlName;

  /// 文件大小（字节）
  final int size;

  /// 内容类型
  final String contentType;

  /// 资源类型
  final String resourceType;

  /// 最后修改时间（Unix时间戳，毫秒）
  final int lastModify;

  /// 是否为目录
  late final bool isDir;

  /// 构造函数
  WebDavFile({
    required String urlStr,
    required Authorization authorization,
    required this.displayName,
    required this.urlName,
    required this.size,
    required this.contentType,
    required this.resourceType,
    required this.lastModify,
  }) : super(urlStr, authorization) {
    isDir = _isDir(contentType, resourceType);
  }

  /// 判断是否为目录（公共静态方法）
  static bool isDirectory(String contentType, String resourceType) {
    return contentType == 'httpd/unix-directory' ||
        resourceType.toLowerCase().contains('collection');
  }

  /// 判断是否为目录（私有辅助方法）
  static bool _isDir(String contentType, String resourceType) {
    return isDirectory(contentType, resourceType);
  }
}
