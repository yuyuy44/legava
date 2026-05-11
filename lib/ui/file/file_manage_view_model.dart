/// 文件管理 ViewModel - 对应原 Android 项目的 FileManageViewModel.kt
library;

import 'dart:io';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path_provider/path_provider.dart';

/// 文件管理状态
class FileManageState {
  final Directory? rootDoc;
  final List<FileSystemEntity> files;
  final bool isLoading;
  final String? error;

  const FileManageState({
    this.rootDoc,
    this.files = const [],
    this.isLoading = false,
    this.error,
  });

  FileManageState copyWith({
    Directory? rootDoc,
    List<FileSystemEntity>? files,
    bool? isLoading,
    String? error,
  }) {
    return FileManageState(
      rootDoc: rootDoc ?? this.rootDoc,
      files: files ?? this.files,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 文件管理 ViewModel
class FileManageViewModel extends StateNotifier<FileManageState> {
  FileManageViewModel() : super(const FileManageState()) {
    _initRootDoc();
  }

  /// 初始化根目录
  Future<void> _initRootDoc() async {
    try {
      // 对应原项目: context.getExternalFilesDir(null)?.parentFile
      final externalDir = await getExternalStorageDirectory();
      final rootDoc = externalDir?.parent != null
          ? Directory(externalDir!.parent.path)
          : null;

      state = state.copyWith(rootDoc: rootDoc);

      if (rootDoc != null) {
        upFiles(rootDoc);
      }
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  /// 获取最后访问的目录
  Directory? get lastDir {
    // TODO: 实现 subDocs 跟踪
    return state.rootDoc;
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

  /// 删除文件
  Future<void> delFile(FileSystemEntity file) async {
    try {
      await file.delete(recursive: true);

      // 刷新文件列表
      await upFiles(lastDir);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      // TODO: 显示错误提示
    }
  }
}

/// FileManageViewModel Provider
final fileManageViewModelProvider =
    StateNotifierProvider<FileManageViewModel, FileManageState>(
      (ref) => FileManageViewModel(),
    );
