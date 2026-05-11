/// 文件处理活动页面 - 对应原 Android 项目的 HandleFileActivity.kt
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/res/values/app_strings.dart';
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
        return [SelectItem(AppStrings.uploadUrl, 111), ..._getDirActions()];
      case HandleFileContract.image:
        return [
          SelectItem(AppStrings.sysImagePicker, HandleFileContract.image),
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
        return AppStrings.export;
      case HandleFileContract.dir:
        return AppStrings.selectFolder;
      case HandleFileContract.image:
        return AppStrings.selectImage;
      default:
        return AppStrings.selectFile;
    }
  }

  /// 获取目录操作选项
  List<SelectItem> _getDirActions({bool onlySys = false}) {
    if (onlySys) {
      return [
        SelectItem(AppStrings.sysFolderPicker, HandleFileContract.dir),
        SelectItem(AppStrings.manualInput, 112),
      ];
    }

    return [
      SelectItem(AppStrings.sysFolderPicker, HandleFileContract.dir),
      SelectItem(AppStrings.appFolderPicker, 10),
      SelectItem(AppStrings.manualInput, 112),
    ];
  }

  /// 获取文件操作选项
  List<SelectItem> _getFileActions() {
    return [
      SelectItem(AppStrings.sysFilePicker, HandleFileContract.file),
      SelectItem(AppStrings.appFilePicker, 11),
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
            child: Text(AppStrings.cancel),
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
        // 系统目录选择器
        // TODO: 实现系统目录选择器
        print('TODO: 实现系统目录选择器');
        break;

      case HandleFileContract.file:
        // 系统文件选择器
        // TODO: 实现系统文件选择器
        print('TODO: 实现系统文件选择器');
        break;

      case HandleFileContract.image:
        // 系统图片选择器
        // TODO: 实现系统图片选择器
        print('TODO: 实现系统图片选择器');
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
    showDialog(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.dir,
        callback: FilePickerCallbackImpl((path) => _returnResult(path ?? '')),
      ),
    );
  }

  /// 显示 App 文件选择器
  void _showAppFilePicker() {
    showDialog(
      context: context,
      builder: (context) => FilePickerDialog(
        mode: HandleFileContract.file,
        allowExtensions: widget.allowExtensions,
        callback: FilePickerCallbackImpl((path) => _returnResult(path ?? '')),
      ),
    );
  }

  /// 上传文件
  Future<void> _uploadFile() async {
    if (widget.fileData == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('没有文件数据')));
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

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppStrings.manualInput),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: AppStrings.enterDirectoryPath),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(AppStrings.confirm),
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
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppStrings.invalidDirectory)));
        }
      }
    }
  }

  /// 返回结果
  void _returnResult(String path) {
    Navigator.pop(context, path);
  }

  @override
  Widget build(BuildContext context) {
    // 显示选择菜单
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        _showSelectMenu();
      }
    });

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
