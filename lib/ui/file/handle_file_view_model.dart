/// 文件处理 ViewModel - 对应原 Android 项目的 HandleFileViewModel.kt
library;

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/utils/json_utils.dart';
import 'package:legado_flutter/helpers/direct_link_upload.dart'; // DirectLinkUpload

/// 文件处理状态
class HandleFileState {
  final String? error;
  final bool isUploading;
  final bool isSaving;

  const HandleFileState({
    this.error,
    this.isUploading = false,
    this.isSaving = false,
  });

  HandleFileState copyWith({String? error, bool? isUploading, bool? isSaving}) {
    return HandleFileState(
      error: error ?? this.error,
      isUploading: isUploading ?? this.isUploading,
      isSaving: isSaving ?? this.isSaving,
    );
  }
}

/// 文件处理 ViewModel
class HandleFileViewModel extends StateNotifier<HandleFileState> {
  HandleFileViewModel() : super(const HandleFileState());

  /// 上传文件到直链（对应原项目 Line 18-33）
  ///
  /// 对应原项目: DirectLinkUpload.upLoad(fileName, file, contentType)
  Future<String?> upload({
    required String fileName,
    required dynamic file,
    required String contentType,
  }) async {
    state = state.copyWith(isUploading: true, error: null);

    try {
      // 调用 DirectLinkUpload.upload()（对应原项目 Line 25）
      final url = await DirectLinkUpload.upload(fileName, file, contentType);

      state = state.copyWith(isUploading: false);
      return url;
    } catch (e) {
      state = state.copyWith(isUploading: false, error: e.toString());
      return null;
    }
  }

  /// 保存文件到本地
  ///
  /// 对应原项目: saveToLocal(uri, fileName, data)
  Future<String?> saveToLocal({
    required String targetPath,
    required String fileName,
    required dynamic data,
  }) async {
    state = state.copyWith(isSaving: true, error: null);

    try {
      Uint8List bytes;

      // 根据数据类型转换为字节数组
      if (data is File) {
        bytes = await data.readAsBytes();
      } else if (data is Uint8List) {
        bytes = data;
      } else if (data is String) {
        bytes = Uint8List.fromList(data.codeUnits);
      } else {
        // 其他类型转换为 JSON
        final jsonStr = JsonUtils.toJson(data);
        bytes = Uint8List.fromList(jsonStr.codeUnits);
      }

      // 创建目标目录
      final targetDir = Directory(targetPath);
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      // 写入文件
      final targetFile = File('${targetDir.path}/$fileName');
      await targetFile.writeAsBytes(bytes);

      state = state.copyWith(isSaving: false);
      return targetFile.path;
    } catch (e) {
      state = state.copyWith(isSaving: false, error: e.toString());
      AppLog().put('上传文件失败', error: e);
      return null;
    }
  }
}

/// HandleFileViewModel Provider
final handleFileViewModelProvider =
    StateNotifierProvider<HandleFileViewModel, HandleFileState>(
      (ref) => HandleFileViewModel(),
    );
