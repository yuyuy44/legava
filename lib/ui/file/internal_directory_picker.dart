/// 目录选择器：系统选择器优先，失败时回落到应用内文件管理器
///
/// iOS 系统目录选择器在部分场景下抛 UnimplementedError，或返回
/// security-scoped 路径（重启后失效）；此时回落到应用内目录选择，
/// 让用户选 App 自己管理的文件夹。
library;

import 'package:material_ui/material_ui.dart';
import 'package:file_drop/file_selector.dart';

import 'file_picker_dialog.dart';
import 'handle_file_contract.dart';

/// 选择目录：先试系统选择器，失败/不支持时回落应用内选择器
///
/// 返回 null 表示用户取消。调用方需传入 [context] 供回落弹窗使用。
Future<String?> pickDirectory(
  BuildContext context, {
  String? title,
  String? initPath,
}) async {
  try {
    final path = await getDirectoryPath();
    if (path != null) return path;
    // 系统选择器返回 null 通常是用户取消，不回落（尊重用户意图）。
    return null;
  } catch (_) {
    // 系统选择器不可用（iOS UnimplementedError 等）→ 应用内目录选择
    if (!context.mounted) return null;
    return pickInternalDirectory(context, title: title, initPath: initPath);
  }
}

/// 直接打开应用内目录选择器（跳过系统选择器）
Future<String?> pickInternalDirectory(
  BuildContext context, {
  String? title,
  String? initPath,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => FilePickerDialog(
      mode: HandleFileContract.dir,
      title: title,
      initPath: initPath,
      callback: _DirectoryResultCallback((path) {
        Navigator.pop(context, path);
      }),
    ),
  );
}

class _DirectoryResultCallback implements FilePickerCallback {
  _DirectoryResultCallback(this._onResult);

  final void Function(String?) _onResult;

  @override
  void onResult(String? path) => _onResult(path);
}
