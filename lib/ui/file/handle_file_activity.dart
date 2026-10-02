/// 文件处理活动页面 - 对应原 Android 项目的 HandleFileActivity.kt
library;

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:image_picker/image_picker.dart';
// AppStrings
import 'handle_file_contract.dart';
import 'file_picker_dialog.dart';
import 'handle_file_view_model.dart';

/// 文件处理活动页面
class HandleFileActivity extends ConsumerStatefulWidget {
  final int mode;
  final String? title;
  final List<String>? allowExtensions;
  final List<SelectItem>? otherActions;
  final FileData? fileData;
  final String? value;

  const HandleFileActivity({
    super.key,
    this.mode = HandleFileContract.dir,
    this.title,
    this.allowExtensions,
    this.otherActions,
    this.fileData,
    this.value,
  });

  @override
  ConsumerState<HandleFileActivity> createState() => _HandleFileActivityState();
}

class _HandleFileActivityState extends ConsumerState<HandleFileActivity> {
  @override
  void initState() {
    super.initState();

    // 监听错误
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ref.watch(handleFileViewModelProvider);
      if (state.error != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.error!)));
        Navigator.pop(context);
      }
    });

    // 显示选择菜单（对应原项目 onPostCreate 中的 showSelectMenu）
    // 移到 initState 避免在 build() 中使用 addPostFrameCallback（项目规范）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        unawaited(_showSelectMenu());
      }
    });
  }

  /// 获取操作选项列表
  List<SelectItem> get _selectList {
    switch (widget.mode) {
      case HandleFileContract.dirSys:
        return _getDirActions(onlySys: true);
      case HandleFileContract.dir:
        return _getDirActions();
      case HandleFileContract.file:
        return _getFileActions();
      case HandleFileContract.export:
        return [
          SelectItem('upload_url'.getString(context), 111),
          ..._getDirActions(),
        ];
      case HandleFileContract.image:
        return [
          SelectItem(
            'sys_image_picker'.getString(context),
            HandleFileContract.image,
          ),
          ..._getFileActions(),
        ];
      default:
        return [];
    }
  }

  /// 获取对话框标题
  String get _dialogTitle {
    if (widget.title != null) return widget.title!;

    switch (widget.mode) {
      case HandleFileContract.export:
        return 'export'.getString(context);
      case HandleFileContract.dir:
        return 'select_folder'.getString(context);
      case HandleFileContract.image:
        return 'select_image'.getString(context);
      default:
        return 'select_file'.getString(context);
    }
  }

  /// 获取目录操作选项
  List<SelectItem> _getDirActions({bool onlySys = false}) {
    if (onlySys) {
      return [
        SelectItem(
          'sys_folder_picker'.getString(context),
          HandleFileContract.dir,
        ),
        SelectItem('manual_input'.getString(context), 112),
      ];
    }

    return [
      SelectItem(
        'sys_folder_picker'.getString(context),
        HandleFileContract.dir,
      ),
      SelectItem('app_folder_picker'.getString(context), 10),
      SelectItem('manual_input'.getString(context), 112),
    ];
  }

  /// 获取文件操作选项
  List<SelectItem> _getFileActions() {
    return [
      SelectItem('sys_file_picker'.getString(context), HandleFileContract.file),
      SelectItem('app_file_picker'.getString(context), 11),
    ];
  }

  /// 显示选择菜单
  Future<void> _showSelectMenu() async {
    final selected = await showDialog<SelectItem>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_dialogTitle),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _selectList.length,
            itemBuilder: (context, index) {
              final item = _selectList[index];
              return ListTile(
                title: Text(item.title),
                onTap: () => Navigator.pop(context, item),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
        ],
      ),
    );

    if (selected != null && mounted) {
      await _handleSelection(selected);
    } else if (mounted) {
      Navigator.pop(context);
    }
  }

  /// 处理选择结果
  Future<void> _handleSelection(SelectItem item) async {
    switch (item.value) {
      case HandleFileContract.dir:
        // 系统目录选择器（对应原项目 Line 104-114）
        await _showSystemDirectoryPicker();
        break;

      case HandleFileContract.file:
        // 系统文件选择器（对应原项目 Line 116-127）
        await _showSystemFilePicker();
        break;

      case HandleFileContract.image:
        // 系统图片选择器（对应原项目 Line 129-131）
        await _showSystemImagePicker();
        break;

      case 10:
        // App 目录选择器
        _showAppDirectoryPicker();
        break;

      case 11:
        // App 文件选择器
        _showAppFilePicker();
        break;

      case 111:
        // 上传文件
        await _uploadFile();
        break;

      case 112:
        // 手动输入目录路径
        await _showInputDirectoryDialog();
        break;

      default:
        // 其他自定义操作
        _returnResult(item.title);
        break;
    }
  }

  /// 显示 App 目录选择器
  void _showAppDirectoryPicker() {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => FilePickerDialog(
          mode: HandleFileContract.dir,
          callback: FilePickerCallbackImpl((path) => _returnResult(path ?? '')),
        ),
      ),
    );
  }

  /// 显示 App 文件选择器
  void _showAppFilePicker() {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => FilePickerDialog(
          allowExtensions: widget.allowExtensions,
          callback: FilePickerCallbackImpl((path) => _returnResult(path ?? '')),
        ),
      ),
    );
  }

  /// 显示系统目录选择器（对应原项目 Line 104-114）
  Future<void> _showSystemDirectoryPicker() async {
    try {
      // 使用 file_selector 的 getDirectoryPath（跨平台）
      final String? path = await getDirectoryPath();

      if (!mounted) return;

      if (path != null) {
        _returnResult(path);
      } else {
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('open_dir_picker_failed_format', [e])),
        ),
      );
      Navigator.pop(context);
    }
  }

  /// 显示系统文件选择器（对应原项目 Line 116-127）
  Future<void> _showSystemFilePicker() async {
    try {
      // 构建允许的文件类型（对应原项目 typesOfExtensions）
      final List<XTypeGroup> typeGroups = _buildTypeGroups();

      // 使用 file_selector 的 openFile（跨平台）
      final XFile? file = await openFile(acceptedTypeGroups: typeGroups);

      if (!mounted) return;

      if (file != null) {
        _returnResult(file.path);
      } else {
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('open_file_picker_failed_format', [e])),
        ),
      );
      Navigator.pop(context);
    }
  }

  /// 显示系统图片选择器（对应原项目 Line 129-131）
  Future<void> _showSystemImagePicker() async {
    try {
      // 使用 image_picker 从图库选择图片
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);

      if (!mounted) return;

      if (image != null) {
        _returnResult(image.path);
      } else {
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.tFormat('open_image_picker_failed_format', [e]),
          ),
        ),
      );
      Navigator.pop(context);
    }
  }

  /// 构建文件类型组（对应原项目 Line 291-310）
  List<XTypeGroup> _buildTypeGroups() {
    final extensions = widget.allowExtensions;

    if (extensions == null || extensions.isEmpty) {
      // 允许所有文件类型
      return [const XTypeGroup(label: 'all files', extensions: <String>[])];
    }

    // 根据扩展名构建 MIME 类型组
    final typeGroups = <XTypeGroup>[];

    for (final ext in extensions) {
      if (ext == '*') {
        // 通配符：允许所有类型
        typeGroups.add(
          const XTypeGroup(label: 'all files', extensions: <String>[]),
        );
      } else if (ext == 'txt' || ext == 'xml') {
        // 文本类型（使用具体扩展名）
        typeGroups.add(XTypeGroup(label: ext, extensions: [ext]));
      } else {
        // 其他类型，使用具体扩展名
        typeGroups.add(XTypeGroup(label: ext, extensions: [ext]));
      }
    }

    return typeGroups;
  }

  /// 上传文件
  Future<void> _uploadFile() async {
    if (widget.fileData == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('no_file_data'))));
      return;
    }

    final url = await ref
        .read(handleFileViewModelProvider.notifier)
        .upload(
          fileName: widget.fileData!.name,
          file: widget.fileData!.data,
          contentType: widget.fileData!.type,
        );

    if (url != null && mounted) {
      _returnResult(url);
    }
  }

  /// 显示手动输入目录对话框
  Future<void> _showInputDirectoryDialog() async {
    final controller = TextEditingController();

    try {
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('manual_input'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'enter_directory_path'.getString(context),
            ),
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
        final file = Directory(result.trim());

        if (await file.exists() &&
            await file.stat().then(
              (stat) => stat.type == FileSystemEntityType.directory,
            )) {
          _returnResult(file.path);
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('invalid_directory'.getString(context))),
            );
          }
        }
      }
    } finally {
      controller.dispose();
    }
  }

  /// 返回结果
  void _returnResult(String path) {
    Navigator.pop(context, path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_dialogTitle)),
      body: const Center(child: CircularProgressIndicator()),
    );
  }
}

/// 文件选择器回调实现
class FilePickerCallbackImpl implements FilePickerCallback {
  final void Function(String?) _callback;

  FilePickerCallbackImpl(this._callback);

  @override
  void onResult(String? path) {
    _callback(path);
  }
}
