/// 目录选择器：iOS 用应用内文件管理器，其它平台用系统目录选择器
///
/// iOS 系统选择器不支持选文件夹（或返回重启后失效的 security-scoped 路径），
/// 故选文件夹统一走应用内文件管理器。
library;

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:file_drop/file_selector.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'file_picker_dialog.dart';
import 'handle_file_contract.dart';

/// 选择目录：弹出来源窗口（系统文件管理器 / 内部文件管理器）
///
/// 对齐原项目 HandleFileContract.dir 的行为。iOS 系统选择器不支持选目录，
/// 该选项禁用。返回 null 表示用户取消。
Future<String?> pickDirectory(
  BuildContext context, {
  String? title,
  String? initPath,
}) async {
  if (!context.mounted) return null;
  final ios = Platform.isIOS;
  final choice = await showDialog<int>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title ?? 'select_folder'.getString(context)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.folder_open),
            title: Text('sys_file_picker'.getString(context)),
            enabled: !ios,
            onTap: () => Navigator.pop(context, 0),
          ),
          ListTile(
            leading: const Icon(Icons.storage),
            title: Text('app_file_picker'.getString(context)),
            onTap: () => Navigator.pop(context, 1),
          ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return null;
  if (choice == 1) {
    return pickInternalDirectory(context, title: title, initPath: initPath);
  }
  try {
    return await getDirectoryPath();
  } catch (_) {
    // 系统选择器不可用 → 应用内目录选择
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
