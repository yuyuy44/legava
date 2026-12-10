/// 本地书籍导入的共用逻辑
///
/// 从 `import_local_activity.dart` 抽取而来，供「导入页」与「书架页」共用，
/// 使两处的拖放导入行为完全一致（复制 → 入库 → 刷新）。
library;

import 'dart:io';

import 'package:file_drop/file_drop.dart' show FileDropItem;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'package:legava/data/entities/book.dart';
import 'package:legava/view_models/local_book.dart';

/// 支持的书籍扩展名（与原项目 ImportBookActivity 一致）
const List<String> kSupportedBookExtensions = <String>[
  'txt',
  'epub',
  'pdf',
  'umd',
  'mobi',
  'azw3',
  // 以下与 file_association 的 AppPattern.bookFileRegex 对齐：
  // 之前只有 6 种，拖入 fb2/azw/html 等被当未知文件
  'azw',
  'fb2',
  'html',
  'htm',
  'xml',
  'xhtml',
  'mht',
  'mhtml',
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
/// 桌面平台（Windows/macOS）：可执行文件所在目录下的 `book` 子目录
/// 移动平台：应用文档目录下的 `book` 子目录
Future<Directory> getInternalBooksDir() async {
  final Directory booksDir;
  if (Platform.isWindows || Platform.isMacOS) {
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
/// 返回入库后的书籍；失败时抛出异常由调用方处理。
Future<Book> importBookFile(String filePath) async {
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
  return LocalBookUtils.importFile(finalInternalPath);
}

/// 导入拖入的文件项
///
/// 与 [importBookFile] 的区别：来源可能是 content:// URI 或暂存文件，
/// 必须在拖放回调结束前用 saveTo 落盘（回调返回后插件会删除暂存目录）。
/// 文件名取 item.name，避免 URI 路径没有扩展名时判定失败。
Future<String?> importDroppedItem(FileDropItem item) async {
  // iOS 拖入的 name 可能为空或含路径分隔符，直接 path.join 会生成非法路径
  // 并在 saveTo 时崩溃；与 nonBook 拖入路径一致先做安全文件名处理。
  final rawName = item.name.trim();
  final safeName = rawName.replaceAll(RegExp(r'[\\/:*?"<>|\r\n]'), '_');
  final name = safeName.isEmpty ? 'dropped_book.txt' : safeName;
  final extension = path.extension(name).toLowerCase();
  if (!kSupportedBookExtensions.contains(extension.replaceFirst('.', ''))) {
    return null;
  }
  final fileName = path.basenameWithoutExtension(name);

  final internalDir = await getInternalBooksDir();
  var finalInternalPath = path.join(internalDir.path, '$fileName$extension');
  var index = 1;
  while (await File(finalInternalPath).exists()) {
    finalInternalPath = path.join(
      internalDir.path,
      '$fileName($index)$extension',
    );
    index++;
  }

  await item.saveTo(finalInternalPath);
  await LocalBookUtils.importFile(finalInternalPath);
  return finalInternalPath;
}
