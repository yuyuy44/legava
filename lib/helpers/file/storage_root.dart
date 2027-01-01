/// 文件管理 / 文件选择器的根目录
///
/// ================= 与原项目的区别（**故意偏离，不是漏对齐**）=================
///
/// 原项目（legado）是**纯 Android** App，两处根目录分别是：
/// - 文件管理 `FileManageViewModel`：`context.getExternalFilesDir(null)?.parentFile`
///   → `/storage/emulated/0/Android/data/<包名>`（App 私有目录的**上一级**，
///     里面能看到 `files/` 与 `cache/`）
/// - 文件选择 `FilePickerViewModel`：`Environment.getExternalStorageDirectory()`
///   → `/storage/emulated/0`（**公共存储**，用来挑用户下载的书籍）
///
/// 两者都假设「可以读写外部存储」，且原项目只考虑 Android。
///
/// 本端要跑 **Android / iOS / Windows** 三端，情况不同：
/// - `path_provider` 的 `getExternalStorageDirectory()` 只有 Android 有实现
///   （官方文档：其它平台抛 UnsupportedError，iOS 无法访问沙盒之外）；
/// - iOS 系统本身就**不允许** App 浏览沙盒之外的目录 —— 这是平台限制，
///   不是本端实现缺失，任何移植都绕不过去。
///
/// 因此按照需求把「文件管理」的语义改为 **只访问应用内部文件**，
/// 三端各自给出「App 自己的目录」作为根目录：
///
/// | 平台 | 文件管理根目录（仅应用内部） |
/// |---|---|
/// | Android | `getExternalFilesDir(null)`（= path_provider 的 `getExternalStorageDirectory()`） |
/// | iOS | 应用沙盒 `Documents` |
/// | Windows | 应用支持目录（`Application Support`）→ 退回文档目录 |
///
/// ⚠️ 后续做「与原项目对齐」检查时，如果发现
/// **文件管理的根目录与原项目不同 / 只有 Android 能用**，
/// 属于**有意的跨平台适配**，请不要改回 `parentFile` 或公共存储。
/// 文件选择器仍保持可访问用户文件（见 [resolvePickerRoot]）。
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'linked_folder.dart';

/// 文件管理：只浏览**应用内部**目录（三端语义一致）
///
/// 与原项目 `getExternalFilesDir(null)?.parentFile` 的差别：
/// - 不再上浮到 App 私有目录的上一级，只进入 App 自己的 `files/`，
///   避免误删 `cache/` 等目录；
/// - iOS / Windows 给出各自等价的「App 自己的目录」，而不是像原项目那样
///   只在 Android 有实现（否则这两个平台的文件管理永远是空白页）。
Future<Directory?> resolveAppFilesRoot() async {
  if (Platform.isAndroid) {
    // path_provider 在 Android 上把 getExternalStorageDirectory() 映射到
    // Context.getExternalFilesDir(null)，即 App 私有的 files 目录。
    return _firstAvailable(<Future<Directory?> Function()>[
      getExternalStorageDirectory,
      getApplicationSupportDirectory,
    ]);
  }

  if (Platform.isIOS) {
    // 用户已关联「文件」App 中的文件夹时直接以其为根目录，
    // 两边看到的目录内容完全一致；未关联时回退沙盒 Documents。
    final linked = await LinkedFolder.resolve();
    if (linked != null) return linked;
    return _firstAvailable(<Future<Directory?> Function()>[
      getApplicationDocumentsDirectory,
      getApplicationSupportDirectory,
    ]);
  }

  // Windows
  return _firstAvailable(<Future<Directory?> Function()>[
    getApplicationSupportDirectory,
    getApplicationDocumentsDirectory,
  ]);
}

/// 文件选择器：需要能选到**用户自己放的文件**，不只是 App 内部
///
/// 用途与文件管理不同：它被本地导入、缓存目录、备份导出等调用，
/// Android 上必须能进到公共存储（否则用户挑不到下载目录里的书籍）。
/// iOS 依旧只能看到自己的沙盒（系统限制），Windows 用下载目录。
Future<Directory?> resolvePickerRoot() async {
  if (Platform.isAndroid) {
    try {
      final external = await getExternalStorageDirectory();
      final parent = external?.parent;
      if (parent != null) return Directory(parent.path);
    } catch (_) {
      // 继续走兜底
    }
    return _firstAvailable(<Future<Directory?> Function()>[
      getExternalStorageDirectory,
      getApplicationSupportDirectory,
    ]);
  }

  if (Platform.isIOS) {
    return _firstAvailable(<Future<Directory?> Function()>[
      getApplicationDocumentsDirectory,
      getApplicationSupportDirectory,
    ]);
  }

  // Windows：优先下载目录（用户放书的地方）
  return _firstAvailable(<Future<Directory?> Function()>[
    getDownloadsDirectory,
    getApplicationDocumentsDirectory,
  ]);
}

/// 依次尝试，返回第一个可用的目录（全部失败返回 null，不抛异常）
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
