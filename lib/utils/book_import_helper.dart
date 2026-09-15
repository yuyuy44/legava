/// 本地书籍导入的共用逻辑
///
/// 从 `import_local_activity.dart` 抽取而来，供「导入页」与「书架页」共用，
/// 使两处的拖放导入行为完全一致（复制 → 入库 → 刷新）。
library;

import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'package:legava_flutter/models/local_book/local_book.dart';

/// 支持的书籍扩展名（与原项目 ImportBookActivity 一致）
const List<String> kSupportedBookExtensions = <String>[
  'txt',
  'epub',
  'pdf',
  'umd',
  'mobi',
  'azw3',
];

/// 判断扩展名是否为受支持的书籍格式
///
/// [filePath] 可为完整路径或纯扩展名；比较时忽略大小写与前置的点。
bool isSupportedBookFile(String filePath) {
  final ext = path
      .extension(filePath)
      .toLowerCase()
      .replaceFirst('.', '')
      .trim();
  return kSupportedBookExtensions.contains(ext);
}

/// 获取内部存储的书籍存放目录
///
/// 桌面平台（Windows/Linux/macOS）：可执行文件所在目录下的 `book` 子目录
/// 移动平台：应用文档目录下的 `book` 子目录
Future<Directory> getInternalBooksDir() async {
  final Directory booksDir;
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    final executablePath = Platform.resolvedExecutable;
    booksDir = Directory(path.join(path.dirname(executablePath), 'book'));
  } else {
    final docsDir = await getApplicationDocumentsDirectory();
    booksDir = Directory(path.join(docsDir.path, 'book'));
  }
  if (!await booksDir.exists()) {
    await booksDir.create(recursive: true);
  }
  return booksDir;
}

/// 导入单个书籍文件
///
/// 1. 复制到应用内部存储（应用只操作内部数据，不依赖外部路径）
/// 2. 委托 [LocalBookUtils.importFile] 完成解析与入库
///
/// 返回导入后的内部路径；失败时抛出异常由调用方处理。
Future<String> importBookFile(String filePath) async {
  final fileName = path.basenameWithoutExtension(filePath);
  final extension = path.extension(filePath).toLowerCase();

  final internalDir = await getInternalBooksDir();
  var finalInternalPath = path.join(internalDir.path, '$fileName$extension');

  // 同名文件自动追加序号，避免覆盖
  var index = 1;
  while (await File(finalInternalPath).exists()) {
    finalInternalPath = path.join(
      internalDir.path,
      '$fileName($index)$extension',
    );
    index++;
  }

  await File(filePath).copy(finalInternalPath);
  await LocalBookUtils.importFile(finalInternalPath);
  return finalInternalPath;
}
