/// 文件关联 ViewModel - 对应原项目 FileAssociationViewModel.kt (66行)
///
/// 功能：
/// - 分发 Intent（根据 URI 类型判断处理方式）
/// - 导入 JSON 文件（书源、规则等）
/// - 导入书籍文件
/// - 在线导入（HTTP URL）
library;

import 'dart:io';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import '../../data/entities/book.dart';
import '../../models/local_book/local_book.dart';
import 'base_association_view_model.dart';

/// 文件关联状态
class FileAssociationState {
  /// 待处理的 URI
  final String? uri;

  /// 错误信息
  final String? error;

  /// 在线导入 URI（对应原项目 onLineImportLive）
  final String? onlineImportUri;

  /// 书籍导入 URI（对应原项目 importBookLiveData）
  final String? bookImportUri;

  /// 打开的书籍（对应原项目 openBookLiveData）
  final Book? openedBook;

  /// 导入类型和 JSON 数据（用于显示导入对话框）
  /// key: 导入类型（bookSource, rssSource, replaceRule, theme, dictRule, txtRule, httpTTS）
  /// value: JSON 字符串
  final Map<String, String>? importData;

  const FileAssociationState({
    this.uri,
    this.error,
    this.onlineImportUri,
    this.bookImportUri,
    this.openedBook,
    this.importData,
  });

  FileAssociationState copyWith({
    String? uri,
    String? error,
    String? onlineImportUri,
    String? bookImportUri,
    Book? openedBook,
    Map<String, String>? importData,
  }) {
    return FileAssociationState(
      uri: uri ?? this.uri,
      error: error ?? this.error,
      onlineImportUri: onlineImportUri ?? this.onlineImportUri,
      bookImportUri: bookImportUri ?? this.bookImportUri,
      openedBook: openedBook ?? this.openedBook,
      importData: importData ?? this.importData,
    );
  }
}

/// 文件关联 ViewModel
class FileAssociationViewModel
    extends BaseAssociationViewModel<FileAssociationState> {
  FileAssociationViewModel() : super(const FileAssociationState());

  /// 导入成功回调（实现父类抽象方法）
  ///
  /// 对应原项目: BaseAssociationViewModel.successLive
  @override
  Future<void> onImportSuccess(String type, String json) async {
    // 设置导入数据状态，由 UI 层监听并显示对应的对话框
    state = state.copyWith(importData: {type: json});
  }

  /// 清空导入数据状态
  void clearImportData() {
    state = state.copyWith(importData: null);
  }

  /// 分发 Intent（根据 URI 类型判断处理方式）
  ///
  /// 对应原项目: FileAssociationViewModel.dispatchIntent() L19-43
  Future<void> dispatchIntent(String uri) async {
    try {
      // 判断 URI 类型
      if (uri.startsWith('content://') || uri.startsWith('file://')) {
        // 本地文件
        await _dispatchLocalFile(uri);
      } else if (uri.startsWith('http://') || uri.startsWith('https://')) {
        // 在线导入 - 设置状态，由 UI 层监听并跳转
        state = state.copyWith(
          uri: uri,
          onlineImportUri: uri, // 触发在线导入流程
        );
      } else {
        throw Exception('不支持的 URI 格式: $uri');
      }
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('cannot_open_file_format', [e]));
      rethrow;
    }
  }

  /// 处理本地文件
  ///
  /// 对应原项目: FileAssociationViewModel.dispatch() L45-60
  Future<void> _dispatchLocalFile(String uri) async {
    try {
      // 尝试作为 JSON 文件导入
      final isJson = await _isJsonFile(uri);
      if (isJson) {
        await importJson(Uri.parse(uri));
        return;
      }
    } catch (e) {
      // 忽略 JSON 解析错误，继续判断是否为书籍文件
    }

    // 判断是否为书籍文件
    final fileName = _getFileName(uri);
    if (_isBookFile(fileName)) {
      // 触发书籍导入流程 - 设置状态，由 UI 层监听并处理
      state = state.copyWith(bookImportUri: uri);
      return;
    }

    // 不支持的文件类型
    throw Exception('不支持的文件类型: $fileName');
  }

  /// 判断文件是否为 JSON
  Future<bool> _isJsonFile(String uri) async {
    try {
      final file = File(Uri.parse(uri).path);
      if (!await file.exists()) return false;

      final content = await file.readAsString();
      return content.trim().startsWith('{') || content.trim().startsWith('[');
    } catch (e) {
      return false;
    }
  }

  /// 获取文件名
  String _getFileName(String uri) {
    return Uri.parse(uri).pathSegments.last;
  }

  /// 判断是否为书籍文件
  ///
  /// 对应原项目: AppPattern.bookFileRegex
  bool _isBookFile(String fileName) {
    // 支持的书籍文件扩展名（对齐原项目）
    final bookExtensions = [
      '.epub',
      '.pdf',
      '.txt',
      '.mobi',
      '.umd',
      '.azw3',
      '.azw',
      '.fb2',
      '.html',
      '.htm',
      '.xml',
      '.xhtml',
      '.mht',
      '.mhtml',
    ];
    return bookExtensions.any((ext) => fileName.toLowerCase().endsWith(ext));
  }

  /// 导入书籍
  ///
  /// 对应原项目: FileAssociationViewModel.importBook() L62-65
  Future<Book?> importBook(String uri) async {
    try {
      // 调用 LocalBookUtils.importFile 导入书籍
      final book = await LocalBookUtils.importFile(uri);

      // 设置打开的书籍状态（对应原项目 openBookLiveData.postValue(book)）
      state = state.copyWith(openedBook: book);

      return book;
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('import_book_failed_format', [e]));
      rethrow;
    }
  }
}

/// Provider
final fileAssociationProvider =
    StateNotifierProvider<FileAssociationViewModel, FileAssociationState>(
      (ref) => FileAssociationViewModel(),
    );
