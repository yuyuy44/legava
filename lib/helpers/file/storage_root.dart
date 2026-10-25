/// 文件管理 / 文件选择器的根目录（按平台解析）
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 解析文件浏览的根目录
///
/// **原项目（仅 Android）**：
/// - 文件管理：`context.getExternalFilesDir(null)?.parentFile`
/// - 文件选择：`Environment.getExternalStorageDirectory()`
///
/// **本端现状**：两个页面都用 `getExternalStorageDirectory()?.parent`。
/// 而 `path_provider` 明确说明该 API *「Throws an UnsupportedError if this is
/// not supported on the current platform (for example, on iOS where it is not
/// possible to access outside the app's sandbox)」* —— 即 **只有 Android 有实现**。
///
/// 因此 iOS / Windows / macOS / Linux 上取不到根目录，文件管理会是一个
/// **永远空白**的页面。这里按平台给出可用的根目录：
///
/// | 平台 | 根目录 |
/// |---|---|
/// | Android | `getExternalStorageDirectory()?.parent`（与原项目完全一致） |
/// | iOS / macOS | 应用沙盒 `Documents`（开启 UIFileSharingEnabled 后可在「文件」App 看到） |
/// | Windows / Linux | 「下载」目录，取不到时退回应用文档目录 |
///
/// 注意：iOS 无法访问沙盒之外的文件（系统限制，不是本端实现问题），
/// 所以 iOS 上只列得到 App 自己的 Documents 内容。
Future<Directory?> resolveStorageRoot() async {
  // Android：保持与原项目一致
  if (Platform.isAndroid) {
    try {
      final external = await getExternalStorageDirectory();
      final parent = external?.parent;
      if (parent != null) return Directory(parent.path);
    } catch (_) {
      // 继续走下面的兜底
    }
    return _firstAvailable(<Future<Directory?> Function()>[
      getApplicationDocumentsDirectory,
    ]);
  }

  // iOS / macOS：只有应用沙盒内的 Documents 可用
  if (Platform.isIOS || Platform.isMacOS) {
    return _firstAvailable(<Future<Directory?> Function()>[
      getApplicationDocumentsDirectory,
      getApplicationSupportDirectory,
    ]);
  }

  // Windows / Linux：优先「下载」目录（用户放书籍的地方）
  return _firstAvailable(<Future<Directory?> Function()>[
    getDownloadsDirectory,
    getApplicationDocumentsDirectory,
  ]);
}

/// 依次尝试，返回第一个可用的目录（全部失败返回 null）
Future<Directory?> _firstAvailable(
  List<Future<Directory?> Function()> candidates,
) async {
  for (final candidate in candidates) {
    try {
      final dir = await candidate();
      if (dir != null) return dir;
    } catch (_) {
      // 该平台不支持这个目录，试下一个
    }
  }
  return null;
}
