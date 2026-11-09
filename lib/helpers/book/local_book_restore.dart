/// 本地书 WebDAV 自动恢复策略（可单测的纯函数）
///
/// 对应原项目 LocalBook.kt:646-690 `downloadRemoteBook` 与 :86-89
/// `findExactRemoteBook`。本端已有 WebDAV 列目录/下载/路径绑定，缺的只是
/// 「没有明确远程地址时，按文件名去默认书库精确匹配」这一步与用户开关。
library;

import '../../models/remote/remote_book.dart';

/// 是否尝试从 WebDAV 恢复缺失的本地书文件。
///
/// - 书籍带 `webDav::` 远程地址时：无论开关都尝试（上游原有行为，属于
///   明确指定的数据源，不是自动扫描）。
/// - 没有远程地址时：只有开启「恢复缺失的本地书」才去默认 books 目录
///   按文件名找同名文件。
/// - 本地文件还在时不触发。
bool shouldRestoreFromWebDav({
  required bool autoRestoreEnabled,
  required bool hasRemoteUrl,
  required bool localFileMissing,
}) {
  if (!localFileMissing) return false;
  return hasRemoteUrl || autoRestoreEnabled;
}

/// 与上游 findExactRemoteBook 一致：精确文件名匹配、排除目录。
/// 不做模糊匹配，避免同名前缀的不同书籍被误恢复。
RemoteBook? findExactRemoteBook(
  List<RemoteBook> remoteBooks,
  String fileName,
) {
  if (fileName.isEmpty) return null;
  for (final book in remoteBooks) {
    if (!book.isDir && book.filename == fileName) return book;
  }
  return null;
}

/// 拼接默认书库里的文件 URL。
///
/// `rootBookUrl` 末位是 `/`，而 getRemoteBookList 也会拼出 `//`，
/// 这里统一去掉尾部斜杠，避免请求路径出现双斜杠。
String webDavBookFileUrl(String rootBookUrl, String fileName) {
  final base = rootBookUrl.endsWith('/')
      ? rootBookUrl.substring(0, rootBookUrl.length - 1)
      : rootBookUrl;
  return '$base/$fileName';
}
