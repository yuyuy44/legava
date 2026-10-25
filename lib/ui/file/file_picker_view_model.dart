/// 文件选择器 ViewModel - 对应原 Android 项目的 FilePickerViewModel.kt
library;

import 'dart:async';
import 'dart:io';
import 'package:legava/helpers/file/storage_root.dart'; // resolvePickerRoot（可访问用户文件）
import 'package:legava/utils/app_i18n.dart';
import 'handle_file_contract.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'file_picker_view_model.g.dart';

/// 文件选择器状态
///
/// [subDocs] 目录导航历史，对应原项目 `FilePickerViewModel.subDocs`——
/// 是**唯一来源**（页面不再另存一份，避免两处状态不同步）。
class FilePickerState {
  final Directory? rootDoc;
  final List<Directory> subDocs;
  final List<FileSystemEntity> files;
  final bool isLoading;
  final String? error;

  const FilePickerState({
    this.rootDoc,
    this.subDocs = const [],
    this.files = const [],
    this.isLoading = false,
    this.error,
  });

  FilePickerState copyWith({
    Directory? rootDoc,
    List<Directory>? subDocs,
    List<FileSystemEntity>? files,
    bool? isLoading,
    String? error,
  }) {
    return FilePickerState(
      rootDoc: rootDoc ?? this.rootDoc,
      subDocs: subDocs ?? this.subDocs,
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

  int mode = HandleFileContract.file;
  bool isShowHideDir = false;
  List<String>? allowExtensions;

  /// 是否选择目录
  bool get isSelectDir => mode == HandleFileContract.dir;

  /// 是否选择文件
  bool get isSelectFile => mode == HandleFileContract.file;

  /// 获取最后访问的目录（对应原项目 `subDocs.lastOrNull() ?: rootDoc`）
  Directory? get lastDir =>
      state.subDocs.isNotEmpty ? state.subDocs.last : state.rootDoc;

  /// 目录导航历史（供路径栏显示）
  List<Directory> get subDocs => state.subDocs;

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
        // 文件选择器要能选到用户自己放的文件（本地导入/缓存目录/备份导出
        // 都用它），所以与「文件管理（仅应用内部）」不同，见 [resolvePickerRoot]
        final rootDoc = await resolvePickerRoot();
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

  /// 更新文件列表（对应原项目 Line 37-60）
  ///
  /// [withUpEntry] 为 true 时把当前目录本身作为首项（界面渲染为 ".."）。
  /// 对应上游：`parentFile != rootDoc` 时 `list = arrayListOf(parentFile)` + 子项。
  Future<void> upFiles(
    Directory? parentFile, {
    bool withUpEntry = false,
  }) async {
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

      if (withUpEntry) {
        entities.insert(0, parentFile);
      }

      state = state.copyWith(files: entities, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// 是否需要显示 ".." 首项（对应上游 `parentFile != rootDoc`）
  bool _withUpFor(Directory? dir) =>
      dir != null && dir.path != state.rootDoc?.path;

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

      // 刷新文件列表（对应原项目 Line 71: upFiles(lastDir)）
      await upFiles(lastDir, withUpEntry: _withUpFor(lastDir));
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  /// 进入子目录（对应原项目 `subDocs.add(item); upFiles(item)`）
  void enterDirectory(Directory dir) {
    state = state.copyWith(
      subDocs: List<Directory>.from(state.subDocs)..add(dir),
    );
    unawaited(upFiles(dir, withUpEntry: _withUpFor(dir)));
  }

  /// 返回上一级目录
  ///
  /// 对应原项目 FileAdapter 点击 ".."：
  /// `subDocs.removeLastOrNull(); upFiles(subDocs.lastOrNull() ?: rootDoc)`
  void gotoLastDir() {
    if (state.subDocs.isNotEmpty) {
      state = state.copyWith(
        subDocs: List<Directory>.from(state.subDocs)..removeLast(),
      );
    }
    unawaited(upFiles(lastDir, withUpEntry: _withUpFor(lastDir)));
  }

  /// 跳转到路径栏第 [position] 层（0 基，保留 [0..position]）
  ///
  /// 对应原项目 PathAdapter：`subDocs = subDocs.subList(0, layoutPosition)`，
  /// 点击的那一层会变成新的最后一层并加载它（此前本端多砍了一层，
  /// 结果加载的是点击目录的**父目录**，且页面另存的 subDocs 与 ViewModel 不一致）。
  void jumpToPosition(int position) {
    if (position < 0 || position >= state.subDocs.length) return;
    state = state.copyWith(
      subDocs: state.subDocs.take(position + 1).toList(),
    );
    unawaited(upFiles(lastDir, withUpEntry: _withUpFor(lastDir)));
  }

  /// 回到根目录（对应原项目 `subDocs.clear(); upFiles(rootDoc)`）
  void goToRoot() {
    state = state.copyWith(subDocs: []);
    unawaited(upFiles(state.rootDoc));
  }
}


