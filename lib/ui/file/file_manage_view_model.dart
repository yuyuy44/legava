/// 文件管理 ViewModel - 对应原 Android 项目的 FileManageViewModel.kt
///
/// **与原项目的区别（有意的平台适配，不是漏对齐）**：
/// 原项目 `rootDoc = context.getExternalFilesDir(null)?.parentFile`，
/// 只存在于 Android，且能看到 App 私有目录下的 `files/`、`cache/`。
/// 本端要同时支持 Android / iOS / Windows，改为「**只访问应用内部文件**」，
/// 根目录由 `resolveAppFilesRoot()` 按平台给出（详见该函数的注释）。
/// iOS 无法访问沙盒之外的文件是**系统限制**，任何移植都绕不过去。
library;

import 'dart:async';
import 'dart:io';

import 'package:legava/helpers/file/storage_root.dart'; // resolveAppFilesRoot（仅应用内部目录）
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/archive_utils.dart';
import 'package:legava/utils/file_utils.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'file_manage_view_model.g.dart';

/// 文件管理状态
class FileManageState {
  final Directory? rootDoc;
  final List<Directory> subDocs; // 目录导航历史（对应原项目 Line 12）
  final List<FileSystemEntity> files;
  final bool isLoading;
  final String? error;

  const FileManageState({
    this.rootDoc,
    this.subDocs = const [],
    this.files = const [],
    this.isLoading = false,
    this.error,
  });

  FileManageState copyWith({
    Directory? rootDoc,
    List<Directory>? subDocs,
    List<FileSystemEntity>? files,
    bool? isLoading,
    String? error,
  }) {
    return FileManageState(
      rootDoc: rootDoc ?? this.rootDoc,
      subDocs: subDocs ?? this.subDocs,
      files: files ?? this.files,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 文件管理 ViewModel
@Riverpod(keepAlive: true)
class FileManageViewModel extends _$FileManageViewModel {
  @override
  FileManageState build() {
    // 初始化逻辑原本在构造函数里；Notifier 在 build() 期间不允许读写 state，
    // 因此延迟到下一个 microtask 执行（时序上仍在首帧之前）
    unawaited(
      Future.microtask(() {
        unawaited(_initRootDoc());
      }),
    );
    return const FileManageState();
  }

  /// 关联/取消关联系统文件夹后重新加载根目录
  Future<void> refreshRoot() {
    state = state.copyWith(subDocs: const [], files: const []);
    return _initRootDoc();
  }

  /// 初始化根目录
  Future<void> _initRootDoc() async {
    try {
      // 原项目: context.getExternalFilesDir(null)?.parentFile（仅 Android）。
      // 本端统一为「只访问应用内部文件」，三端各自给出 App 自己的目录，
      // 详见 [resolveAppFilesRoot] 的注释。
      final rootDoc = await resolveAppFilesRoot();

      state = state.copyWith(rootDoc: rootDoc);

      if (rootDoc != null) {
        unawaited(upFiles(rootDoc));
      }
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  /// 获取最后访问的目录（对应原项目 Line 15）
  Directory? get lastDir {
    // subDocs.lastOrNull() ?: rootDoc
    return state.subDocs.isNotEmpty ? state.subDocs.last : state.rootDoc;
  }

  /// 更新文件列表（对应原项目 Line 17-40）
  ///
  /// [withUpEntry] 是否把当前目录本身作为首项。
  /// 对应上游：非根目录时 `val list = arrayListOf(parentFile)` 再加子项，
  /// 列表里这一项渲染成 ".." 用于返回上级（上游 FileAdapter 判断
  /// `item == viewModel.lastDir` 显示 `..`）。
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

      // 排序：文件夹在前，文件在后，按名称排序（对应原项目 Line 21-28）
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

  /// 添加子目录到导航历史（对应原项目 `subDocs.add(item)`）
  ///
  /// 之后由调用方 `upFiles(item, withUpEntry: true)`。
  void addSubDoc(Directory dir) {
    final newSubDocs = List<Directory>.from(state.subDocs)..add(dir);
    state = state.copyWith(subDocs: newSubDocs);
  }

  /// 移除最后一个子目录（对应原项目 `subDocs.removeLastOrNull()`，见 gotoLastDir）
  void removeLastSubDoc() {
    if (state.subDocs.isEmpty) return;
    final newSubDocs = List<Directory>.from(state.subDocs)..removeLast();
    state = state.copyWith(subDocs: newSubDocs);
  }

  /// 清除子目录导航历史（对应原项目路径栏 root 项 `subDocs.clear()`）
  void clearSubDocs() {
    state = state.copyWith(subDocs: []);
  }

  /// 设置子目录导航历史（对应原项目路径栏点击 `subDocs = subDocs.subList(...)`）
  void setSubDocs(List<Directory> subDocs) {
    state = state.copyWith(subDocs: subDocs);
  }

  /// 加载「当前目录」的文件（对应原项目 `upFiles(viewModel.lastDir)`）
  ///
  /// 上游在 upFiles 内部按 `parentFile != rootDoc` 决定首项是否为 ".."；
  /// 本端由 [withUpEntry] 显式传入，这里按同一规则推导。
  Future<void> upLastDir() async {
    final lastDir = this.lastDir;
    await upFiles(
      lastDir,
      withUpEntry: lastDir != null && lastDir.path != state.rootDoc?.path,
    );
  }

  /// 删除文件（对应原项目 Line 42-50）
  Future<void> delFile(FileSystemEntity file) async {
    try {
      await file.delete(recursive: true);

      // 刷新文件列表（对应原项目 Line 46: upFiles(lastDir)）
      await upLastDir();
    } catch (e) {
      // 错误信息通过 state.error 传递给 UI 层显示
      state = state.copyWith(error: e.toString());
    }
  }

  /// 批量删除（多选模式）
  ///
  /// 上游只有单文件删除；多选是本端的增强。这里逐项删除、单项失败不影响
  /// 其余项，最后**只刷新一次**列表（每项都刷会重复 N 次 IO）。
  /// 返回第一个错误文本，null 表示全部成功。
  Future<String?> delFiles(List<FileSystemEntity> files) async {
    String? firstError;
    for (final file in files) {
      try {
        await file.delete(recursive: true);
      } catch (e) {
        firstError ??= e.toString();
      }
    }
    await upLastDir();
    return firstError;
  }

  /// 在当前目录新建文件夹，返回错误文本（null 表示成功）
  ///
  /// 名称校验对齐常见文件管理器：去空白、拒绝 `.` / `..` / 路径分隔符，
  /// 且不允许覆盖同名项（目录和文件都不行，避免把已有文件挤掉）。
  Future<String?> createFolder(String name) async {
    final trimmed = name.trim();
    final parent = lastDir;
    if (parent == null ||
        trimmed.isEmpty ||
        trimmed == '.' ||
        trimmed == '..' ||
        trimmed.contains('/') ||
        trimmed.contains('\\') ||
        trimmed.contains(Platform.pathSeparator)) {
      return AppI18n.t('invalid_folder_name');
    }

    final target = Directory(p.join(parent.path, trimmed));
    try {
      if (await target.exists() || await File(target.path).exists()) {
        return AppI18n.t('invalid_folder_name');
      }
      await target.create();
      await upLastDir();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// 在当前目录新建空文件（对齐主流文件管理器）
  Future<String?> createFile(String name) async {
    final trimmed = name.trim();
    final parent = lastDir;
    if (parent == null ||
        trimmed.isEmpty ||
        trimmed == '.' ||
        trimmed == '..' ||
        trimmed.contains('/') ||
        trimmed.contains('\\') ||
        trimmed.contains(Platform.pathSeparator)) {
      return AppI18n.t('invalid_folder_name');
    }
    final target = File(p.join(parent.path, trimmed));
    try {
      if (await target.exists() || await Directory(target.path).exists()) {
        return AppI18n.t('invalid_folder_name');
      }
      await target.create(recursive: false);
      await upLastDir();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// 重命名（目录与文件共用）
  Future<String?> rename(FileSystemEntity entity, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty ||
        trimmed == '.' ||
        trimmed == '..' ||
        trimmed.contains('/') ||
        trimmed.contains('\\') ||
        trimmed.contains(Platform.pathSeparator)) {
      return AppI18n.t('invalid_folder_name');
    }
    final target = p.join(p.dirname(entity.path), trimmed);
    try {
      if (target == entity.path) return null;
      if (await FileSystemEntity.type(target) !=
          FileSystemEntityType.notFound) {
        return AppI18n.t('invalid_folder_name');
      }
      if (!await FileUtils.rename(
        entity,
        FileSystemEntity.isDirectorySync(entity.path)
            ? Directory(target)
            : File(target),
      )) {
        return AppI18n.t('error_read_file');
      }
      await upLastDir();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// 复制/剪切若干项到当前目录；返回第一个错误文本。
  /// [cut] 为 true 时先复制再删源（跨目录安全）。
  Future<String?> pasteItems(
    List<String> sourcePaths, {
    required bool cut,
  }) async {
    final parent = lastDir;
    if (parent == null) return AppI18n.t('error_read_file');
    String? firstError;
    for (final src in sourcePaths) {
      try {
        final name = p.basename(src);
        var target = p.join(parent.path, name);
        // 同名时生成一个唯一名，避免覆盖
        if (await FileSystemEntity.type(target) !=
            FileSystemEntityType.notFound) {
          final dot = name.lastIndexOf('.');
          final base = dot > 0 ? name.substring(0, dot) : name;
          final ext = dot > 0 ? name.substring(dot) : '';
          var i = 1;
          while (await FileSystemEntity.type(target) !=
              FileSystemEntityType.notFound) {
            target = p.join(parent.path, '$base ($i)$ext');
            i++;
          }
        }
        final isDir = await FileSystemEntity.isDirectory(src);
        final ok = isDir
            ? await FileUtils.copyDirectory(Directory(src), Directory(target))
            : await FileUtils.copyFile(src, target);
        if (!ok) {
          firstError ??= AppI18n.t('error_read_file');
          continue;
        }
        if (cut) {
          await (isDir ? Directory(src) : File(src)).delete(recursive: true);
        }
      } catch (e) {
        firstError ??= e.toString();
      }
    }
    await upLastDir();
    return firstError;
  }

  /// 压缩若干项到当前目录（zip）
  Future<String?> zipItems(List<String> sourcePaths, String zipName) async {
    final parent = lastDir;
    if (parent == null) return AppI18n.t('error_read_file');
    final name = zipName.trim().isEmpty ? 'archive' : zipName.trim();
    final target = p.join(
      parent.path,
      name.endsWith('.zip') ? name : '$name.zip',
    );
    try {
      if (sourcePaths.length == 1) {
        await ArchiveUtils.zip(sourcePaths.first, target);
      } else {
        await ArchiveUtils.zipFiles(sourcePaths, target);
      }
      await upLastDir();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// 解压 zip 到当前目录
  Future<String?> unzipFile(File file) async {
    final parent = lastDir;
    if (parent == null) return AppI18n.t('error_read_file');
    try {
      final dest = p.join(parent.path, p.basenameWithoutExtension(file.path));
      await ArchiveUtils.unzip(file.path, dest);
      await upLastDir();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// 导入系统文件到当前目录（返回错误文本）
  Future<String?> importFiles(List<String> sourcePaths) =>
      pasteItems(sourcePaths, cut: false);
}
