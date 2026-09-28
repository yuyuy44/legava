/// 文件选择器 ViewModel - 对应原 Android 项目的 FilePickerViewModel.kt
library;

import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:legava/utils/app_i18n.dart';
import 'handle_file_contract.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'file_picker_view_model.g.dart';

/// 文件选择器状态
class FilePickerState {
  final Directory? rootDoc;
  final List<FileSystemEntity> files;
  final bool isLoading;
  final String? error;

  const FilePickerState({
    this.rootDoc,
    this.files = const [],
    this.isLoading = false,
    this.error,
  });

  FilePickerState copyWith({
    Directory? rootDoc,
    List<FileSystemEntity>? files,
    bool? isLoading,
    String? error,
  }) {
    return FilePickerState(
      rootDoc: rootDoc ?? this.rootDoc,
      files: files ?? this.files,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 文件选择器 ViewModel
@Riverpod()
class FilePickerViewModel extends _$FilePickerViewModel {
  /// family 参数：初始目录
  ///
  /// 每个起始路径一份独立实例与 state，以不同路径打开时不会先显示
  /// 上一次目录的内容。autoDispose 使对话框关闭即释放。
  late final String? _initPath;

  @override
  FilePickerState build(String? initPath) {
    _initPath = initPath;
    return const FilePickerState();
  }

  /// 子目录列表（用于路径导航）
  final List<Directory> _subDocs = [];

  int mode = HandleFileContract.file;
  bool isShowHideDir = false;
  List<String>? allowExtensions;

  /// 是否选择目录
  bool get isSelectDir => mode == HandleFileContract.dir;

  /// 是否选择文件
  bool get isSelectFile => mode == HandleFileContract.file;

  /// 获取最后访问的目录
  Directory? get lastDir => _subDocs.isNotEmpty ? _subDocs.last : state.rootDoc;

  /// 初始化数据
  Future<void> initData({
    int? initMode,
    String? initPath,
    bool? showHideDir,
    List<String>? extensions,
  }) async {
    // initPath 已由 family 提供，其余参数仍由调用方传入
    final initPath = _initPath;
    // 无需手动重置：改为 family 后本实例就是这个路径专属的，
    // build() 返回的已是初始状态。

    mode = initMode ?? HandleFileContract.file;
    isShowHideDir = showHideDir ?? false;
    allowExtensions = extensions;

    // 设置根目录
    if (initPath != null) {
      state = state.copyWith(rootDoc: Directory(initPath));
    } else {
      try {
        final externalDir = await getExternalStorageDirectory();
        final rootDoc = externalDir?.parent != null
            ? Directory(externalDir!.parent.path)
            : null;
        state = state.copyWith(rootDoc: rootDoc);
      } catch (e) {
        state = state.copyWith(error: e.toString());
        return;
      }
    }

    // 加载文件列表
    if (state.rootDoc != null) {
      await upFiles(state.rootDoc);
    }
  }

  /// 更新文件列表
  Future<void> upFiles(Directory? parentFile) async {
    if (parentFile == null) {
      state = state.copyWith(files: []);
      return;
    }

    state = state.copyWith(isLoading: true, files: []);

    try {
      final entities = await parentFile.list().toList();

      // 排序：文件夹在前，文件在后，按名称排序
      entities.sort((a, b) {
        final aIsDir = a is Directory;
        final bIsDir = b is Directory;

        if (aIsDir && !bIsDir) return -1;
        if (!aIsDir && bIsDir) return 1;

        return a.path.compareTo(b.path);
      });

      state = state.copyWith(files: entities, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// 创建文件夹
  Future<void> createFolder(String name) async {
    final dir = lastDir;
    if (dir == null) {
      state = state.copyWith(error: AppI18n.t('parent_folder_not_exist'));
      return;
    }

    try {
      final folder = Directory('${dir.path}/$name');

      // 安全检查：确保路径在父目录内
      if (!folder.path.startsWith(dir.path)) {
        state = state.copyWith(error: AppI18n.t('invalid_folder_name'));
        return;
      }

      await folder.create();

      // 刷新文件列表
      await upFiles(lastDir);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  /// 进入子目录
  void enterDirectory(Directory dir) {
    _subDocs.add(dir);
    unawaited(upFiles(dir));
  }

  /// 返回上一级目录
  void gotoLastDir() {
    if (_subDocs.isNotEmpty) {
      _subDocs.removeLast();
    }
    unawaited(upFiles(lastDir ?? state.rootDoc));
  }

  /// 跳转到指定路径位置
  void jumpToPosition(int position) {
    if (position >= 0 && position < _subDocs.length) {
      _subDocs.removeRange(position, _subDocs.length);
      unawaited(upFiles(_subDocs.lastOrNull ?? state.rootDoc));
    }
  }

  /// 回到根目录
  void goToRoot() {
    _subDocs.clear();
    unawaited(upFiles(state.rootDoc));
  }
}


