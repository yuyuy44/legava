/// 文件处理 ViewModel - 对应原 Android 项目的 HandleFileViewModel.kt
library;

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/utils/json_utils.dart';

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

  /// 上传文件到直链
  ///
  /// 对应原项目: DirectLinkUpload.upLoad(fileName, file, contentType)
  Future<String?> upload({
    required String fileName,
    required dynamic file,
    required String contentType,
  }) async {
    state = state.copyWith(isUploading: true, error: null);

    try {
      // TODO: 实现 DirectLinkUpload 上传功能
      // 原项目使用 DirectLinkUpload 服务上传文件
      print('TODO: 实现文件上传功能');
      print('文件名: $fileName, 类型: $contentType');

      // 模拟上传成功，返回示例 URL
      await Future.delayed(const Duration(seconds: 1));
      final url = 'https://example.com/$fileName';

      state = state.copyWith(isUploading: false);
      return url;
    } catch (e) {
      state = state.copyWith(isUploading: false, error: e.toString());
      print('上传文件失败: $e');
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
      print('保存文件失败: $e');
      return null;
    }
  }
}

/// HandleFileViewModel Provider
final handleFileViewModelProvider =
    StateNotifierProvider<HandleFileViewModel, HandleFileState>(
      (ref) => HandleFileViewModel(),
    );
