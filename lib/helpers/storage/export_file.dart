/// 跨平台导出文件助手。
///
/// `file_selector` 只在桌面端实现了保存对话框；Android/iOS 调用
/// `getSaveLocation()` 会回落到未实现的 `getSavePath()`。移动端改为
/// 写到可发现的导出目录，并把路径返回给调用方展示；「分享到其它应用」
/// 仍由 `share_plus` 负责，两者语义不再混用。
library;

import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as p;

import '../../utils/app_paths.dart';

/// 保存导出数据，返回最终文件路径；用户取消桌面保存对话框时返回 null。
Future<String?> saveExportBytes({
  required List<int> bytes,
  required String suggestedName,
  required List<XTypeGroup> acceptedTypeGroups,
}) async {
  if (Platform.isAndroid || Platform.isIOS) {
    final dir = await AppPaths.exportDir;
    var target = p.join(dir, suggestedName);
    if (await File(target).exists()) {
      final now = DateTime.now();
      final stamp = '${now.year}${_two(now.month)}${now.day}'
          '_${_two(now.hour)}${_two(now.minute)}${_two(now.second)}';
      final ext = p.extension(suggestedName);
      final stem = p.basenameWithoutExtension(suggestedName);
      target = p.join(dir, '${stem}_$stamp$ext');
    }
    await File(target).writeAsBytes(bytes);
    return target;
  }

  final location = await getSaveLocation(
    suggestedName: suggestedName,
    acceptedTypeGroups: acceptedTypeGroups,
  );
  if (location == null) return null;
  final file = File.fromUri(Uri.file(location.path));
  await file.writeAsBytes(bytes);
  return file.path;
}

/// 保存 UTF-8 文本导出数据。
Future<String?> saveExportText({
  required String content,
  required String suggestedName,
  required List<XTypeGroup> acceptedTypeGroups,
}) =>
    saveExportBytes(
      bytes: utf8.encode(content),
      suggestedName: suggestedName,
      acceptedTypeGroups: acceptedTypeGroups,
    );

/// 复制已有文件到导出位置。
Future<String?> saveExportFile({
  required String sourcePath,
  required String suggestedName,
  required List<XTypeGroup> acceptedTypeGroups,
}) =>
    saveExportBytes(
      bytes: File(sourcePath).readAsBytesSync(),
      suggestedName: suggestedName,
      acceptedTypeGroups: acceptedTypeGroups,
    );

String _two(int value) => value.toString().padLeft(2, '0');
