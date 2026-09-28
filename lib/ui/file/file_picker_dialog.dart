/// 文件选择对话框 - 对应原 Android 项目的 FilePickerDialog.kt
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/helpers/config/theme_config.dart';

import 'file_picker_view_model.dart';
import 'handle_file_contract.dart';
import 'utils/file_picker_icon.dart';

import 'dart:async';
/// 文件选择对话框回调接口
abstract class FilePickerCallback {
  void onResult(String? path);
}

/// 文件选择对话框
class FilePickerDialog extends ConsumerStatefulWidget {
  final int mode;
  final String? title;
  final String? initPath;
  final bool isShowHideDir;
  final List<String>? allowExtensions;
  final FilePickerCallback? callback;

  const FilePickerDialog({
    super.key,
    this.mode = HandleFileContract.file,
    this.title,
    this.initPath,
    this.isShowHideDir = false,
    this.allowExtensions,
    this.callback,
  });

  @override
  ConsumerState<FilePickerDialog> createState() => _FilePickerDialogState();
}

class _FilePickerDialogState extends ConsumerState<FilePickerDialog> {
  final List<Directory> _subDocs = [];
  FileSystemEntity? _selectFile;

  @override
  void initState() {
    super.initState();

    // 初始化数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref
          .read(filePickerViewModelProvider(widget.initPath).notifier)
          .initData(
            initMode: widget.mode,
            showHideDir: widget.isShowHideDir,
            extensions: widget.allowExtensions,
          ));
    });
  }

  /// 获取对话框标题
  String get _dialogTitle {
    if (widget.title != null) return widget.title!;

    return widget.mode == HandleFileContract.dir
        ? 'folder_chooser'.getString(context)
        : 'file_chooser'.getString(context);
  }

  /// 确认选择
  void _onConfirm() {
    if (widget.mode == HandleFileContract.dir) {
      // 选择目录模式
      final lastDir = ref.read(filePickerViewModelProvider(widget.initPath).notifier).lastDir;
      if (lastDir != null) {
        _returnResult(lastDir.path);
      }
    } else {
      // 选择文件模式
      if (_selectFile == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('select_file_prompt'))));
        return;
      }
      _returnResult(_selectFile!.path);
    }
  }

  /// 返回结果
  void _returnResult(String path) {
    widget.callback?.onResult(path);
    Navigator.pop(context, path);
  }

  /// 创建文件夹
  Future<void> _createFolder() async {
    final controller = TextEditingController();

    try {
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('create_folder'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(hintText: 'folder_name_hint'.getString(context)),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );

      if (result != null && result.trim().isNotEmpty) {
        await ref
            .read(filePickerViewModelProvider(widget.initPath).notifier)
            .createFolder(result.trim());

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('create_success'))));
        }
      }
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.watch(filePickerViewModelProvider(widget.initPath));
    final notifier = ref.read(filePickerViewModelProvider(widget.initPath).notifier);

    return Dialog(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            // 标题栏
            AppBar(
              title: Text(_dialogTitle),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.create_new_folder),
                  onPressed: _createFolder,
                  tooltip: 'create_folder'.getString(context),
                ),
              ],
            ),

            // 路径导航栏
            _buildPathBar(notifier),

            // 文件列表
            Expanded(
              child: viewModel.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: viewModel.files.length,
                      itemBuilder: (context, index) {
                        final file = viewModel.files[index];
                        return _buildFileItem(file, notifier);
                      },
                    ),
            ),

            // 底部按钮
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('cancel'.getString(context)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _onConfirm,
                    child: Text('confirm'.getString(context)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建路径导航栏
  Widget _buildPathBar(FilePickerViewModel notifier) {
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _subDocs.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return InkWell(
              onTap: () {
                notifier.goToRoot();
                setState(() {
                  _subDocs.clear();
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(FilePickerIcon.getHome(), size: 20),
                    Text(' ${AppI18n.t('root_dir')}'),
                    const Icon(Icons.chevron_right, size: 16),
                  ],
                ),
              ),
            );
          }

          final dir = _subDocs[index - 1];
          final isLast = index == _subDocs.length;

          return InkWell(
            onTap: () {
              notifier.jumpToPosition(index - 1);
              setState(() {
                _subDocs.removeRange(index, _subDocs.length);
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_getFileName(dir)),
                  if (!isLast) const Icon(Icons.chevron_right, size: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// 构建文件项
  Widget _buildFileItem(FileSystemEntity file, FilePickerViewModel notifier) {
    final isLastDir =
        notifier.lastDir != null && notifier.lastDir!.path == file.path;
    final isDirectory = file is Directory;
    final fileName = _getFileName(file);

    IconData icon;
    if (isLastDir) {
      icon = FilePickerIcon.getUpDir();
    } else if (isDirectory) {
      icon = FilePickerIcon.getFolder();
    } else {
      icon = FilePickerIcon.getFile();
    }

    final isSelected = file == _selectFile;

    return ListTile(
      leading: Icon(icon),
      title: Text(
        isLastDir ? '..' : fileName,
        style: TextStyle(color: _getTextColor(isDirectory, file, notifier)),
      ),
      tileColor: isSelected
          ? Color(ThemeConfig.getAccentColor()).withValues(alpha: 0.1)
          : null,
      onTap: () {
        if (isLastDir) {
          notifier.gotoLastDir();
          setState(() {
            if (_subDocs.isNotEmpty) {
              _subDocs.removeLast();
            }
          });
        } else if (isDirectory) {
          notifier.enterDirectory(file);
          setState(() {
            _subDocs.add(file);
            _selectFile = null;
          });
        } else if (notifier.isSelectFile) {
          // 检查文件扩展名
          final canSelect =
              notifier.allowExtensions == null ||
              notifier.allowExtensions!.isEmpty ||
              _checkExtension(fileName, notifier.allowExtensions!);

          if (canSelect) {
            setState(() {
              _selectFile = file;
            });
          }
        }
      },
    );
  }

  /// 获取文本颜色
  Color _getTextColor(
    bool isDirectory,
    FileSystemEntity file,
    FilePickerViewModel notifier,
  ) {
    if (isDirectory) {
      return Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    }

    if (notifier.isSelectDir) {
      return Colors.grey;
    }

    // 检查文件扩展名
    final fileName = _getFileName(file);

    if (notifier.allowExtensions != null &&
        notifier.allowExtensions!.isNotEmpty) {
      final canSelect = _checkExtension(fileName, notifier.allowExtensions!);
      return canSelect
          ? Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black
          : Colors.grey;
    }

    return Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
  }

  /// 检查文件扩展名
  bool _checkExtension(String fileName, List<String> extensions) {
    final ext = fileName.split('.').last.toLowerCase();
    return extensions.contains(ext) || extensions.contains('*');
  }

  String _getFileName(FileSystemEntity entity) {
    return entity.path.split(Platform.pathSeparator).last;
  }
}
